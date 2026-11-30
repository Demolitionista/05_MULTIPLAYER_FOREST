extends CharacterBody2D

var speed = 40
@export var anim: AnimatedSprite2D
@export var item_world_scene: PackedScene

# --- Переменные для инвентаря и рук ---
@export var hand: Sprite2D
@export var default_axe: ItemData
var equipped_tool: ItemData

# Флаг для sit
var is_sitting = false

func _enter_tree() -> void:
	set_multiplayer_authority(name.to_int())

func _ready() -> void:
	var cam = find_child("Camera2D", true, false)
	
	if is_multiplayer_authority():
		var spawn = get_parent().find_child("SpawnPoint", true, false)
		if spawn:
			global_position = spawn.global_position
			
		if cam:
			cam.enabled = true
		setup_nickname.rpc(Global.player_name)
		if default_axe:
			Global.add_item(default_axe)
		update_hand_visual()
	else:
		if cam:
			cam.enabled = false

@rpc("any_peer", "call_local", "reliable")
func setup_nickname(nick: String) -> void:
	var label = get_node_or_null("NameLabel")
	if label:
		label.text = nick

func _physics_process(_delta: float) -> void:
	if not is_multiplayer_authority():
		return
		
	# Не двигаем персонажа, пока открыт ввод текста в чате
	if get_viewport().gui_get_focus_owner() is LineEdit:
		velocity = Vector2.ZERO
		anim.play('idle')
		move_and_slide()
		return
		
	var input = Vector2(
		Input.get_action_strength('ui_right') - Input.get_action_strength('ui_left'),
		Input.get_action_strength('ui_down') - Input.get_action_strength('ui_up')
	)
	velocity = input.normalized() * speed
	
	if is_sitting:
		velocity = Vector2.ZERO
		move_and_slide()
		return
		
	# Поворот спрайта в зависимости от направления персонажа
	if input.x > 0:
		anim.flip_h = true
		if hand: hand.position.x = abs(hand.position.x)
	elif input.x < 0:
		anim.flip_h = false
		if hand: hand.position.x = -abs(hand.position.x)
		
	# Переключение состояний анимации
	if input != Vector2.ZERO:
		anim.play('walk')
	else:
		anim.play('idle')
	move_and_slide()

func _unhandled_input(event: InputEvent) -> void:
	if not is_multiplayer_authority():
		return
		
	# Не реагируем на горячие клавиши, пока печатаем в чат
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return
		
	if event.is_action_pressed('interact'):
		if is_sitting:
			is_sitting = false
			anim.play('idle')
		else:
			is_sitting = true
			anim.play('sit')
			
	if event.is_action_pressed('next_item'):
		change_selection(1)
	if event.is_action_pressed('prev_item'):
		change_selection(-1)
	if event.is_action_pressed("drop_item"):
		drop_item()

func change_selection(direction: int) -> void:
	if Global.inventory.size() == 0: return
	Global.active_slot_index = (Global.active_slot_index + direction) % Global.inventory.size()
	if Global.active_slot_index < 0: 
		Global.active_slot_index = Global.inventory.size() - 1
	update_hand_visual()
	Global.inventory_updated.emit()

func update_hand_visual() -> void:
	if Global.inventory.size() > 0 and Global.active_slot_index < Global.inventory.size():
		var item = Global.inventory[Global.active_slot_index]
		if item:
			hand.texture = item.icon
			equipped_tool = item if item.is_tool else null
	else:
		hand.texture = null
		equipped_tool = null

func drop_item() -> void:
	if Global.inventory.size() > 0:
		var item_to_drop = Global.inventory[Global.active_slot_index]
		Global.inventory.remove_at(Global.active_slot_index)
		if item_world_scene:
			spawn_dropped_item(item_to_drop)
		Global.active_slot_index = clamp(Global.active_slot_index, 0, Global.inventory.size() - 1)
		Global.inventory_updated.emit()
		update_hand_visual()

func spawn_dropped_item(item_to_drop: ItemData) -> void:
	var new_item = item_world_scene.instantiate()
	new_item.item_resources = item_to_drop
	var random_offset = Vector2(randf_range(-15, 15), randf_range(-15, 15))
	new_item.position = self.position + random_offset
	get_tree().current_scene.add_child(new_item)
