extends Node2D

const SUGAR_SCENE := preload("res://scenes/sugar/sugar.tscn")
const SAVE_POINT := preload("res://scenes/save_point/save_point.gd")

@export_group("Saving")
@export var save_point_offset := Vector2(0, 2350)  # from the pond centre; the pond art ends near y=2000
@export var save_point_radius := 450.0      # how close you must stand to save
@export var save_point_art: Texture2D       # drag your drawing here
@export var save_point_art_scale := 1.0
@export var save_point_show_circle := true  # untick to hide the blue circle
@export var save_point_show_label := true   # untick to hide the "SAVE [E]" text

@export_group("Sugar spawning")
@export var max_free_cubes := 5            # cubes lying around waiting to be picked up
@export var spawn_interval := 2.0          # seconds between spawn checks
@export var spawn_min_distance := 300.0    # closest to the pond centre a cube may appear
@export var border_margin := 200.0         # stay this far inside the pond border
@export var keep_clear_of_mouth := 500.0   # never spawn this close to the mouth
@export var keep_clear_of_player := 700.0  # ...or this close to the spoon

@onready var pond: Pond = $pond
@onready var player: CharacterBody2D = $player
@onready var hud_layer: CanvasLayer = $CanvasLayer

var _hud: Label
var _spawn_timer := 0.0


func _ready() -> void:
	_build_hud()
	_build_save_point()
	UpgradeManager.load_game()   # continues from the last save, if there is one
	await get_tree().process_frame
	pond.talk()


func _process(delta: float) -> void:
	_update_hud()
	_spawn_timer += delta
	var rate := _spawn_rate()
	if _spawn_timer >= spawn_interval / rate:
		_spawn_timer = 0.0
		# Sugar Bloom also raises how many cubes can lie around (+4 per +100% rate)
		if _free_cube_count() < max_free_cubes + int((rate - 1.0) * 4.0):
			_spawn_cube()


## 1.0 normally; the Sugar Bloom upgrade raises it.
func _spawn_rate() -> float:
	if player.stats != null:
		return player.stats.spawn_rate_mult
	return 1.0


# --------------------------------------------------------------- save point

func _build_save_point() -> void:
	var sp := SAVE_POINT.new()
	sp.position = pond.global_position + save_point_offset
	sp.interact_radius = save_point_radius
	sp.art = save_point_art
	sp.art_scale = save_point_art_scale
	sp.show_circle = save_point_show_circle
	sp.show_label = save_point_show_label
	add_child(sp)


# --------------------------------------------------------------------- HUD

func _build_hud() -> void:
	_hud = Label.new()
	_hud.position = Vector2(30, 20)
	_hud.add_theme_font_size_override("font_size", 40)
	_hud.add_theme_color_override("font_outline_color", Color.BLACK)
	_hud.add_theme_constant_override("outline_size", 10)
	hud_layer.add_child(_hud)
	hud_layer.move_child(_hud, 0)  # keep it underneath the upgrade tree and dialogue


func _update_hud() -> void:
	var carried: int = player.carried_cubes().size()
	var cap: int = player.sugar_holding_capacity
	var sugar: int = UpgradeManager.resources.get("sugar", 0)
	_hud.text = "Sugar: %d\nCarrying: %d / %d%s\n[E] grab / feed / save    [Tab] upgrades" % [
		sugar, carried, cap, "  FULL" if carried >= cap else ""]
	if player.stats != null and player.stats.has_unlocked_dash:
		_hud.text += "\nPress Shift to dash(upgrade)"


# ----------------------------------------------------------------- spawning

func _free_cube_count() -> int:
	var n := 0
	for c in get_tree().get_nodes_in_group("sugar_cubes"):
		if not c.is_following:
			n += 1
	return n


func _spawn_cube() -> void:
	var mouth := pond.mouth_position()
	var max_dist: float = pond.border_world_radius() - border_margin
	for i in 30:
		var pos: Vector2 = pond.border_center() + Vector2.from_angle(randf() * TAU) \
			* randf_range(spawn_min_distance, max_dist)
		if pos.distance_to(mouth) < keep_clear_of_mouth:
			continue
		if pos.distance_to(player.global_position) < keep_clear_of_player:
			continue
		var cube := SUGAR_SCENE.instantiate()
		cube.z_index = 1
		add_child(cube)
		cube.global_position = pos
		cube.scale = Vector2.ZERO
		create_tween().tween_property(cube, "scale", Vector2.ONE, 0.3) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		return
