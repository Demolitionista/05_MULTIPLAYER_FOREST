extends CanvasLayer

var peer = ENetMultiplayerPeer.new()

@export var player_scene: PackedScene
@export var ip_input: LineEdit
@export var name_input: LineEdit

@onready var tab_panel: PanelContainer = $TabPanel
@onready var player_list: VBoxContainer = $TabPanel/PlayerList
@onready var chat_box: VBoxContainer = $ChatBox
@onready var chat_log: RichTextLabel = $ChatBox/ChatLog
@onready var chat_input: LineEdit = $ChatBox/ChatInput

var in_game: bool = false

func _ready() -> void:
	multiplayer.peer_connected.connect(add_player)
	multiplayer.peer_disconnected.connect(remove_player)
	
	# Скрываем чат и таб, пока не зашли в игру
	tab_panel.hide()
	chat_box.hide()
	chat_input.text_submitted.connect(_on_chat_submitted)

func _save_name() -> void:
	if name_input and name_input.text.strip_edges() != "":
		Global.player_name = name_input.text.strip_edges()

func _start_game_ui() -> void:
	$Menu.hide()
	if has_node("ColorRect"):
		$ColorRect.hide()
	in_game = true
	chat_box.hide()

func _on_host_btn_pressed() -> void:
	_save_name()
	peer.create_server(7000)
	multiplayer.multiplayer_peer = peer
	add_player(1)
	_start_game_ui()

func _on_join_btn_pressed() -> void:
	_save_name()
	var ip = ip_input.text.strip_edges()
	if ip == "":
		ip = "127.0.0.1"
	peer.create_client(ip, 7000)
	multiplayer.multiplayer_peer = peer
	_start_game_ui()

func add_player(id: int) -> void:
	if not multiplayer.is_server():
		return
	var p = player_scene.instantiate()
	p.name = str(id)
	var spawn = get_parent().find_child("SpawnPoint", true, false)
	if spawn:
		p.global_position = spawn.global_position
	get_parent().add_child(p, true)

func remove_player(id: int) -> void:
	if not multiplayer.is_server():
		return
	var p = get_parent().get_node_or_null(str(id))
	if p:
		p.queue_free()

# --- ЛОГИКА ТАБА (СПИСОК ИГРОКОВ) ---
func _process(_delta: float) -> void:
	if not in_game:
		return
		
	if Input.is_key_pressed(KEY_TAB):
		if not tab_panel.visible:
			update_player_list()
			tab_panel.show()
	else:
		if tab_panel.visible:
			tab_panel.hide()

func update_player_list() -> void:
	for child in player_list.get_children():
		child.queue_free()
		
	for node in get_parent().get_children():
		if node.name.is_valid_int():
			var lbl = Label.new()
			var nick_node = node.get_node_or_null("NameLabel")
			lbl.text = nick_node.text if nick_node else "Player " + node.name
			player_list.add_child(lbl)

# --- ЛОГИКА ЧАТА (ОТКРЫТИЕ И ЗАКРЫТИЕ НА КЛАВИШУ T) ---
func _input(event: InputEvent) -> void:
	if not in_game:
		return
		
	if event is InputEventKey and event.pressed and not event.echo:
		# Открыть/закрыть чат на T (если курсор не в строке ввода)
		if event.keycode == KEY_T and not chat_input.has_focus():
			if chat_box.visible:
				chat_box.hide()
			else:
				chat_box.show()
				chat_input.grab_focus()
			get_viewport().set_input_as_handled()
			
		# Закрыть чат на Esc, даже если печатаешь
		elif event.keycode == KEY_ESCAPE and chat_box.visible:
			chat_input.release_focus()
			chat_box.hide()
			get_viewport().set_input_as_handled()
			
		# Если чат открыт, но фокус снят — Enter вернёт курсор в поле ввода
		elif (event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER) and chat_box.visible:
			if not chat_input.has_focus():
				chat_input.grab_focus()
				get_viewport().set_input_as_handled()

func _on_chat_submitted(new_text: String) -> void:
	var msg = new_text.strip_edges()
	if msg != "":
		send_chat_message.rpc(Global.player_name, msg)
	chat_input.clear()
	chat_input.release_focus()

@rpc("any_peer", "call_local", "reliable")
func send_chat_message(sender: String, msg: String) -> void:
	chat_log.append_text("[b]" + sender + ":[/b] " + msg + "\n")
	chat_box.show()
