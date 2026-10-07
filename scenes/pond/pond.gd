extends Area2D
@onready var animated_sprite_2d: AnimatedSprite2D = $AnimatedSprite2D



func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		animated_sprite_2d.play("pond_animation")
		print("entered")
 


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		animated_sprite_2d.play("pond_animation", -1.0, true) # custom_speed=-1.0, from_end=true
		print("exited")
