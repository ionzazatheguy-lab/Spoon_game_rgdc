class_name Pond
extends Area2D

@onready var animated_sprite_2d: AnimatedSprite2D = $AnimatedSprite2D
signal fed(count: int)

@export var lines: Array[DialogueItem_step_1] = []
@export var start_line := 0
@export_group("Triggers")
@export var auto_talk_delay := -1.0
@export var talk_on_body_enter := false
@export var talk_on_click := false

@export_group("Behaviors")
@export var talk_once := true
@export var pause_game := false

@export_group("Feeding")
@export var mouth_offset := Vector2(-245, 311)  # mouth position relative to the pond
@export var feed_radius := 450.0                # how close the spoon must be
@export var auto_feed := false                  # true = no key press needed
@export var sugar_per_cube := 1
@export var show_feed_zone := true              # yellow circle, turn off when happy

@export_group("Border")
@export var border_radius := 1200.0             # sugar cubes bounce off this circle
@export var show_border := true
@export var border_color := Color(0.96, 0.9, 0.7)

var _dialog: Control
var _talking := false
var _has_talked := false

func _ready() -> void:
	add_to_group("pond")
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)
	input_event.connect(_on_input_event)
	if show_border:
		var ring := Node2D.new()
		ring.draw.connect(func() -> void:
			ring.draw_arc(Vector2.ZERO, border_radius, 0.0, TAU, 160, Color(0, 0, 0, 0.45), 26.0)
			ring.draw_arc(Vector2.ZERO, border_radius, 0.0, TAU, 160, border_color, 14.0))
		add_child(ring)
	if show_feed_zone:
		var marker := Node2D.new()
		marker.position = mouth_offset
		marker.draw.connect(func() -> void:
			marker.draw_circle(Vector2.ZERO, feed_radius, Color(1, 1, 0, 0.2))
			marker.draw_arc(Vector2.ZERO, feed_radius, 0.0, TAU, 64, Color.YELLOW, 8.0))
		add_child(marker)
	if auto_talk_delay >= 0.0:
		await get_tree().create_timer(auto_talk_delay, false).timeout
		talk()


func talk() -> void:
	if _talking or (talk_once and _has_talked):
		return
	_dialog = get_tree().get_first_node_in_group("dialog")
	if _dialog == null or _dialog.visible:
		return
	_talking = true
	_has_talked = true
	if pause_game:
		get_tree().paused = true

	_dialog.dialog_finished.connect(_on_dialog_finished, CONNECT_ONE_SHOT)
	_dialog.start(lines, start_line)


func _on_dialog_finished() -> void:
	_talking = false
	if pause_game:
		get_tree().paused = false


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		animated_sprite_2d.play("pond_animation")
		print("entered")
	if talk_on_body_enter:
		talk()


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		animated_sprite_2d.play("pond_animation", -1.0, true) # custom_speed=-1.0, from_end=true
		print("exited")


func _on_input_event(_vp: Node, event: InputEvent, _shape: int) -> void:
	if talk_on_click and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		talk()


# ------------------------------------------------------------------ feeding

func _physics_process(_delta: float) -> void:
	if auto_feed:
		var player := get_tree().get_first_node_in_group("player")
		if player != null:
			try_feed(player)


## Border radius in world pixels. Follows the pond's scale, so scaling the node works.
func border_world_radius() -> float:
	return border_radius * absf(global_scale.x)


func border_center() -> Vector2:
	return global_position


func mouth_position() -> Vector2:
	return global_position + mouth_offset


## Called by the player when E is pressed. Returns true if sugar was delivered.
func try_feed(player: Node) -> bool:
	if not player.has_method("carried_cubes"):
		return false
	var dialog := get_tree().get_first_node_in_group("dialog")
	if dialog != null and dialog.visible:
		return false
	if player.global_position.distance_to(mouth_position()) > feed_radius:
		return false
	var cubes: Array = player.carried_cubes()
	if cubes.is_empty():
		return false
	for cube in cubes:
		cube.deliver_to(mouth_position())
		animated_sprite_2d.play("pond_animation")
		
	var per_cube: int = sugar_per_cube + player.stats.sugar_per_cube_bonus   # Sweet Tooth
	UpgradeManager.add_resource("sugar", cubes.size() * per_cube)
	player.pop()
	fed.emit(cubes.size())
	return true
