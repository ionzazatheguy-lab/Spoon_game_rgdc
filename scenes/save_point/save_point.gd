extends Node2D
## Stand in the area and press E to save.
## These are set from game_scene's Inspector (Saving group).

@export var interact_radius := 450.0
@export var art: Texture2D              # your drawing; leave empty to use the plain circle
@export var art_scale := 1.0
@export var show_circle := true         # the blue circle + ring
@export var show_label := true          # the "SAVE [E]" text
@export var label_font_size := 150
@export var saved_message_time := 1.6

var _label: Label
var _sprite: Sprite2D
var _player: Node2D = null
var _near := false
var _msg_token := 0


func _ready() -> void:
	add_to_group("save_point")

	if art != null:
		_sprite = Sprite2D.new()
		_sprite.texture = art
		_sprite.scale = Vector2.ONE * art_scale
		add_child(_sprite)

	_label = Label.new()
	_label.size = Vector2(1000, 500)
	_label.position = Vector2(-500, -250)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", label_font_size)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 24)
	_label.visible = show_label
	add_child(_label)
	_set_label_default()


func _input(event: InputEvent) -> void:
	# Allow saving by clicking the save circle on screen, even if the player
	# cannot physically walk close enough to it.
	if not (event is InputEventMouseButton):
		return
	if not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return

	# Don't save through an open dialogue.
	var dialog := get_tree().get_first_node_in_group("dialog")
	if dialog != null and dialog.visible:
		return

	var mouse_world := get_global_mouse_position()
	if mouse_world.distance_to(global_position) > interact_radius:
		return

	var ok: bool = UpgradeManager.save_game()
	_show_message("Saved!" if ok else "Save failed!")
	get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
		return
	var near := _player.global_position.distance_to(global_position) <= interact_radius
	if near != _near:
		_near = near
		if _sprite != null:   # your drawing gets a little brighter when you can save
			_sprite.modulate = Color(1.25, 1.25, 1.25) if near else Color.WHITE
		queue_redraw()


func _draw() -> void:
	if not show_circle:
		return
	var a := 0.45 if _near else 0.2
	draw_circle(Vector2.ZERO, interact_radius, Color(0.3, 0.7, 1.0, a))
	draw_arc(Vector2.ZERO, interact_radius, 0.0, TAU, 96, Color(0.6, 0.9, 1.0), 14.0)


## Called by the player when E is pressed. Returns true if the press was used.
func try_save(player: Node2D) -> bool:
	if player.global_position.distance_to(global_position) > interact_radius:
		return false
	var ok: bool = UpgradeManager.save_game()
	_show_message("Saved!" if ok else "Save failed!")
	return true


func _set_label_default() -> void:
	_label.text = "SAVE\n[Mouse left click]"


## Shows "Saved!" briefly. If the label is hidden, the drawing does a little pop instead.
func _show_message(text: String) -> void:
	_msg_token += 1
	var token := _msg_token
	_label.text = text
	if _sprite != null and not show_label:
		var t := create_tween()
		t.tween_property(_sprite, "scale", Vector2.ONE * art_scale * 1.12, 0.1)
		t.tween_property(_sprite, "scale", Vector2.ONE * art_scale, 0.2)
	await get_tree().create_timer(saved_message_time).timeout
	if token == _msg_token:
		_set_label_default()
