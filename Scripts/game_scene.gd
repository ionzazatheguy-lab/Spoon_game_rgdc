extends Node2D

@onready var pond: Pond = $pond


func _ready() -> void:
	await get_tree().process_frame
	pond.talk()
