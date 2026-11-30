extends Node2D

@export var item_id: String = 'mushrooms' 

func _on_area_2d_body_entered(body: Node2D) -> void: 
	if not multiplayer.is_server():
		return
	if body.name.is_valid_int():
		Global.item_collected.emit(item_id) 
		queue_free()

func _on_body_entered(body: Node2D) -> void:
	pass
