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
@export var sugar_per_cube := 5   # a brand-new cube; older cubes are worth less
@export var show_feed_zone := true              # yellow circle, turn off when happy

@export_group("Combo")
## Feed at least this many cubes in one go to get a combo.
@export var combo_min_cubes := 2
## Extra sugar for EVERY cube in a combo, no matter how dissolved it is.
@export var combo_bonus_per_cube := 2
@export var combo_text_size := 110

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

	var base_total := 0

	for cube in cubes:
		# include_rush = false: the Sugar Rush is applied once, just below (it used to be counted
		# here AND below, so a x4 rush paid x16).
		base_total += cube.value_for(sugar_per_cube, false) \
			+ player.stats.sugar_per_cube_bonus

		cube.deliver_to(mouth_position())
		animated_sprite_2d.play("pond_animation")

	# Sugar Rush: +50% per active stack.
	var rush_multiplier: float = player.sugar_rush_multiplier()
	var rush_bonus: int = roundi(base_total * rush_multiplier) - base_total

	var total := base_total + rush_bonus

	# Combo bonus is added separately, not multiplied by Sugar Rush.
	var combo_bonus := 0
	var combo := cubes.size() >= combo_min_cubes

	if combo:
		combo_bonus = combo_bonus_per_cube * cubes.size()
		total += combo_bonus

	if combo:
		_show_combo(total)
		_play_combo_sound(cubes.size(), player)

	_show_gain(total, combo_bonus, rush_bonus)

	UpgradeManager.add_resource("sugar", total)
	player.pop()
	fed.emit(cubes.size())

	return true

# ------------------------------------------------------------------ combo sound

## Bigger combos get a bigger sound: Combo1 .. Combo4 as the cube count grows,
## and MaxCombo when the whole spoon (every slot) is fed at once.
func _play_combo_sound(cube_count: int, player: Node) -> void:
	var capacity: int = cube_count
	if "sugar_holding_capacity" in player:
		capacity = player.sugar_holding_capacity
	if cube_count >= capacity:
		AudioManager.play("max_combo")
		return
	var tier := clampi(cube_count - combo_min_cubes, 0, 3) + 1   # 1..4
	AudioManager.play("combo%d" % tier)


# ------------------------------------------------------------------ combo text

## Colourful "COMBO!" text with the sugar gained: pops in, floats up, fades out.
func _show_combo(gained: int) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)

	var label := Label.new()
	label.text = "COMBO!\n+%d sugar" % gained
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", combo_text_size)
	label.add_theme_constant_override("outline_size", 18)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	if ResourceLoader.exists("res://Resources/main_theme.tres"):
		label.theme = load("res://Resources/main_theme.tres")
	var vp := get_viewport().get_visible_rect().size
	label.size = Vector2(vp.x, combo_text_size * 3.0)
	label.position = Vector2(0.0, vp.y * 0.18)
	label.pivot_offset = label.size * 0.5
	label.scale = Vector2.ZERO
	label.rotation = deg_to_rad(-8.0)
	layer.add_child(label)

	var start_y := label.position.y
	var t := create_tween().set_parallel(true)
	# pop in with a bounce, then settle
	t.tween_property(label, "scale", Vector2.ONE, 0.35) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# wobble from tilted to the other way and back
	t.tween_property(label, "rotation", deg_to_rad(6.0), 0.35) \
		.set_trans(Tween.TRANS_SINE)
	t.tween_property(label, "rotation", 0.0, 0.4).set_delay(0.35) \
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	# rainbow colours cycling the whole time
	var set_rainbow := func(h: float) -> void:
		label.add_theme_color_override("font_color", Color.from_hsv(fmod(h, 1.0), 0.75, 1.0))
	t.tween_method(set_rainbow, 0.0, 3.0, 1.6)
	# float up, then fade out
	t.tween_property(label, "position:y", start_y - 90.0, 1.6) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(label, "modulate:a", 0.0, 0.4).set_delay(1.2)
	t.chain().tween_callback(layer.queue_free)
## "+12" (or "+12  combo +4") floating up above the pond's mouth.

func _show_gain(total: int, combo_bonus: int, rush_bonus: int) -> void:
	var label := Label.new()
	label.text = "+%d sugar" % total

	if combo_bonus > 0:
		label.text += "\ncombo +%d" % combo_bonus

	if rush_bonus > 0:
		label.text += "\nSugar rush +%d" % rush_bonus

	label.size = Vector2(700, 360)
	label.position = mouth_offset - Vector2(350, 460)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 100)
	label.add_theme_constant_override("outline_size", 20)
	label.add_theme_color_override("font_outline_color", Color.BLACK)

	if rush_bonus > 0:
		label.add_theme_color_override("font_color", Color.MEDIUM_PURPLE)
	elif combo_bonus > 0:
		label.add_theme_color_override("font_color", Color.ORANGE)
	else:
		label.add_theme_color_override("font_color", Color.GOLD)

	label.z_index = 10
	add_child(label)

	var t := create_tween().set_parallel(true)
	t.tween_property(label, "position:y", label.position.y - 160.0, 1.0) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(label, "modulate:a", 0.0, 0.4).set_delay(0.7)
	t.chain().tween_callback(label.queue_free)
