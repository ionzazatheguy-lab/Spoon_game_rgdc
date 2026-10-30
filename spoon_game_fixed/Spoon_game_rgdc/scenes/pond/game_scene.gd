extends Node2D

const SUGAR_SCENE := preload("res://scenes/sugar/sugar.tscn")
const LILYPAD_SCENE := preload("res://scenes/LilyPad/lily_pad.tscn")
const STEALER_SCENE := preload("res://scenes/stealer_enemy/stealer.tscn")
const SAVE_POINT := preload("res://scenes/save_point/save_point.gd")
@export var debug_sugar_key := true   # F1 = +50 sugar. Untick before releasing!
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

@export_group("Lilypad Spawning")
@export var lilypad_spawn_interval := 4.0 # seconds between spawn checks
@export var lilypad_tiers: Array[SpawnTier] = []
var _lilypad_spawn_timer := 0.0

@export_group("stealer Spawning")
@export var wave_delay := 5.0          # seconds of calm between waves
@export var stealer_tiers: Array[SpawnTier] = []
var _wave_timer := 0.0

@export_group("spawn_timings")
@export var lifetime_sugars_for_lilypad_spawning:int = 25
@export var lifetime_sugars_for_stealer_spawning:int = 1


@onready var pond: Pond = $pond
@onready var player: CharacterBody2D = $player
@onready var hud_layer: CanvasLayer = $CanvasLayer
@export_group("Dash HUD")
@export var dash_icon: Texture2D            # drag any upgrade texture here
@export var dash_icon_size := 160.0
@export var dash_icon_margin := Vector2(40, 40)   # distance from the bottom-right corner
var _dash_bar: TextureProgressBar
var _dash_was_ready := true
var _hud: Label
var _spawn_timer := 0.0


func _ready() -> void:
	
	
	add_child(preload("res://scenes/menus/pause_menu.tscn").instantiate())
	AudioManager.play_music("game")
	if Engine.is_editor_hint():
		return
	_build_hud()
	_build_save_point()
	if not UpgradeManager.load_game():   # continues from the last save, if there is one
		UpgradeManager.reset_progress()  # no save: start clean instead of keeping the last run's upgrades
	_build_upgrade_notifier()
	await get_tree().process_frame
	pond.talk()



func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_update_hud()
	
	# --- Sugar Spawning ---
	_spawn_timer += delta
	var rate := _spawn_rate()
	if _spawn_timer >= spawn_interval / rate:
		_spawn_timer = 0.0
		if _free_cube_count() < max_free_cubes + int((rate - 1.0) * 4.0):
			_spawn_cube()

	# --- Lily Pad Spawning ---
	_lilypad_spawn_timer += delta
	if _lilypad_spawn_timer >= lilypad_spawn_interval:
		_lilypad_spawn_timer = 0.0
		if _get_count("lilypads") < _tier_max(lilypad_tiers):
			_spawn_lilypads()

	# --- stealer Spawning ---
	var stealer_cap := _tier_max(stealer_tiers)
	if stealer_cap > 0 and _get_count("stealer") == 0:   # previous wave is gone
		_wave_timer += delta
		if _wave_timer >= wave_delay:
			_wave_timer = 0.0
			for i in stealer_cap:
				spawn_stealer()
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

## "An upgrade is available" toast + a small badge that stays until the player opens the tree.
func _build_upgrade_notifier() -> void:
	var tree := hud_layer.get_node_or_null("UpgradeTree")
	if tree == null or not tree.has_method("affordable_upgrades"):
		return
	var n := UpgradeNotifier.new()
	n.tree = tree
	hud_layer.add_child(n)
	hud_layer.move_child(n, 0)   # under the upgrade tree and dialogue, like the HUD text

func _build_hud() -> void:
	_hud = Label.new()
	_hud.position = Vector2(60, 30)
	_hud.custom_minimum_size = Vector2(1200, 0)
	_hud.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hud.add_theme_font_size_override("font_size", 40)
	_hud.add_theme_color_override("font_outline_color", Color.BLACK)
	_hud.add_theme_constant_override("outline_size", 10)
	hud_layer.add_child(_hud)
	hud_layer.move_child(_hud, 0)  # keep it underneath the upgrade tree and dialogue
	_dash_bar = TextureProgressBar.new()
	_dash_bar.texture_under = dash_icon
	_dash_bar.texture_progress = dash_icon
	_dash_bar.tint_under = Color(0.25, 0.25, 0.25, 0.85)   # dark version while recharging
	_dash_bar.fill_mode = TextureProgressBar.FILL_CLOCKWISE
	_dash_bar.min_value = 0.0
	_dash_bar.max_value = 1.0
	_dash_bar.step = 0.001
	_dash_bar.nine_patch_stretch = true    # makes it the size we set instead of the texture's size
	_dash_bar.size = Vector2.ONE * dash_icon_size
	_dash_bar.visible = false
	hud_layer.add_child(_dash_bar)


func _update_hud() -> void:
	var carried: int = player.carried_cubes().size()
	var cap: int = player.sugar_holding_capacity
	var sugar: int = UpgradeManager.resources.get("sugar", 0)
	_hud.text = "Sugar: %d\nCarrying: %d / %d%s\n[Mouse left click] grab / feed / save [Space bar to parry]   [Tab] upgrades" % [
		sugar, carried, cap, "  FULL" if carried >= cap else ""]
	if player.stats != null and player.stats.has_unlocked_dash:
		_hud.text += "\nPress Shift to dash(upgrade)"
	var show_dash: bool = dash_icon != null and player.stats != null and player.stats.has_unlocked_dash
	_dash_bar.visible = show_dash
	if show_dash:
		var vp := get_viewport().get_visible_rect().size
		_dash_bar.position = vp - _dash_bar.size - dash_icon_margin
		var f: float = player.dash_ready_fraction()
		_dash_bar.value = f
		var is_ready := f >= 1.0
		if is_ready and not _dash_was_ready:   # just recharged: little pop
			_dash_bar.pivot_offset = _dash_bar.size * 0.5
			var t := create_tween()
			t.tween_property(_dash_bar, "scale", Vector2.ONE * 1.25, 0.08)
			t.tween_property(_dash_bar, "scale", Vector2.ONE, 0.15)
		_dash_was_ready = is_ready


# ----------------------------------------------------------------- spawning

func _free_cube_count() -> int:
	var n := 0
	for c in get_tree().get_nodes_in_group("sugar_cubes"):
		if not c.is_following:
			n += 1
	return n



# 1. The Spawning Function
func _spawn_cube() -> void:
	var pos_variant = _get_random_spawn_position()
	
	# If no valid position was found within 30 tries, stop here
	if pos_variant == null:
		return
	
	var pos: Vector2 = pos_variant
	
	# Actual spawning and animation logic
	var cube := SUGAR_SCENE.instantiate()
	cube.z_index = 1
	add_child(cube)
	cube.global_position = pos
	cube.scale = Vector2.ZERO
	create_tween().tween_property(cube, "scale", Vector2.ONE, 0.5) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# 2. The Position-Checking Function
func _get_random_spawn_position() -> Variant:
	var mouth := pond.mouth_position()
	var max_dist: float = pond.border_world_radius() - border_margin
	
	for i in 30:
		# Note: Ensure the minus (-) here is intentional or if it should be a multiplication (*)
		var distance := randf_range(spawn_min_distance, max_dist)
		var pos: Vector2 = pond.border_center() + Vector2.from_angle(randf() * TAU) * distance
			
		if pos.distance_to(mouth) < keep_clear_of_mouth:
			continue
		if pos.distance_to(player.global_position) < keep_clear_of_player:
			continue
			
		# Return the first valid position found
		return pos
		
	# Returns null if all 30 attempts fail
	return null

func _spawn_lilypads() -> void:
	var pos_variant = _get_random_spawn_position()
		
		# If no valid position was found within 30 tries, stop here
	if pos_variant == null:
		return
		
	var pos: Vector2 = pos_variant
	var lily_pad := LILYPAD_SCENE.instantiate()
	var random_scale = randf_range(1.0 , 2.0)
	lily_pad.z_index = 1
	add_child(lily_pad)
	lily_pad.global_position = pos
	lily_pad.scale = Vector2.ZERO
	
	var tween = create_tween().tween_property(lily_pad, "scale", Vector2.ONE * random_scale, 0.3) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		
	tween.finished.connect(func():
		lily_pad.enable_collision())
	
	
func _get_count(group) -> int:
	return get_tree().get_nodes_in_group(group).size()

func _tier_max(tiers: Array[SpawnTier]) -> int:
	var lifetime: int = UpgradeManager.lifetime_resources["sugar"]
	var best := 0
	for t in tiers:
		if t != null and lifetime >= t.lifetime_sugar:
			best = maxi(best, t.max_count)
	return best


func spawn_stealer() -> void:
	var stealer := STEALER_SCENE.instantiate()
	add_child(stealer)                # _ready() runs here and sets position + aim
	stealer.add_to_group("stealer")

func _unhandled_input(event: InputEvent) -> void:
	if not debug_sugar_key:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F1:
		UpgradeManager.add_resource("sugar", 50)
