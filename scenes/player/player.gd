extends CharacterBody2D

@onready var sprite: Sprite2D = $spoon_front

@export_group("Capacity Skins")
## Sprite used for each capacity upgrade. Drag the textures in the Inspector.
@export var skin_capacity_1: Texture2D
@export var skin_capacity_2: Texture2D
@export var skin_capacity_3: Texture2D   # for a future "capacity_3" upgrade
@export var stats:PlayerStats
@onready var star_pop: CPUParticles2D = $StarPop

# ---------------------------------------------------------------- movement
var max_speed: float
@export var acceleration: float = 1600.0
@export var friction: float = 1400.0
@export var turn_boost: float = 2.0  # extra acceleration when reversing direction

@export_group("Pond Border")
@export var player_border_radius: float = 120.0 # keep the player's center this far inside the pond edge
var _pond: Node = null

var can_dash: bool = true
var is_dashing: bool = false
var dash_direction: Vector2 = Vector2.ZERO
# --------------------------------------------------------------- animation
@export_group("Animation")
@export var move_threshold: float = 10.0   # px/s to count as "moving"

@export_group("Idle Animation")
@export var idle_tilt_deg: float = 3.0
@export var idle_half_time: float = 0.9    # seconds from one side to the other
@export var idle_breath: float = 0.025     # scale pulse amount

@export_group("Walk Animation")
@export var walk_tilt_deg: float = 9.0
@export var walk_step_time: float = 0.2    # seconds from one tilt extreme to the other
@export var walk_squash: float = 0.07      # squash/stretch amount

const PARRY_FX := preload("res://scenes/player/parry_fx.gd")

@export_group("parry")
@export var flip_time := 0.5
@export var flip_hop_height := 120.0
@export var flash_fade_time := 0.35    # how long the white takes to fade
@export_subgroup("Parry juice")
@export var parry_hitstop_time := 0.09     # seconds the whole game freezes the moment you parry
@export var parry_slowmo_scale := 0.2      # game speed during the slow motion (1 = normal)
@export var parry_slowmo_time := 0.45      # seconds of slow motion after the freeze
@export var parry_release_time := 0.3      # seconds to speed back up to normal
@export var parry_zoom := 1.55             # camera zoom-in multiplier while parrying
@export var parry_zoom_time := 0.07        # how fast the camera punches in
@export var parry_zoom_follow := 0.5       # 0 = zoom on screen centre, 1 = zoom right onto the spoon


var _flip_offset := 0.0
var _flipping := false
var _parry_fx: Node
var _base_skin: Texture2D
## If set (the main menu does this), the skin is picked from these ids instead of the live run.
var skin_ids_override: Variant = null
var _upgrade_sfx_enabled := false   # off while the game loads, so loading a save doesn't play upgrade sounds

signal sugar_rush_changed(stacks: int)

@export_group("Sugar Rush")
@export var rush_duration := 5.0               # seconds each stack lasts (was 6)
@export var rush_max_stacks := 5
@export var rush_value_bonus_per_stack := 0.5  # +50% sugar per cube, per stack
@export var rush_refresh_when_maxed := true    # parry at max stacks resets the oldest stack

var _rush_timers: Array[float] = []           # one entry per stack = seconds left
var _rush_rainbow_time: float = 0.0

@export_group("Aiming & Swing")
## The spoon turns to face the way you move. If your art has the head pointing
## somewhere other than UP, set this (0 = head up, 180 = head down, 90 = head right...).
@export var head_angle_offset_deg: float = 0.0
@export var turn_speed: float = 14.0       # how quickly the spoon turns (higher = snappier)
@export var swing_arc_deg: float = 90.0    # how wide the swing is
@export var swing_windup: float = 0.07     # pull-back time
@export var swing_sweep: float = 0.12      # the fast part that grabs the cube
@export var swing_recover: float = 0.15    # coming back to rest
@export var swing_lunge_speed: float = 650.0   # the little push forward
@export var swing_lunge_time: float = 0.14     # ...for this long (distance = speed x time)
@export var swing_cooldown: float = 0.15

var _aim := 0.0            # spoon rotation caused by where you are facing
var _tilt := 0.0           # idle / walk wobble (animated by the tweens below)
var _swing_offset := 0.0   # extra rotation during a swing
var _swinging := false
var _sweep_active := false # checks for hits every frame during the active swing
var _swing_cd := 0.0
var _lunge_left := 0.0
var _lunge_dir := Vector2.ZERO

var _sprites: Array[Sprite2D] = []
var _base_scale := {}
var _base_rot := {}
var _tween: Tween
var _moving := false
var _state := &"idle"
# --------------------------------------------------------------- stats
var sugar_holding_capacity:int 
var speed_multiplier:float = 1

# --------------------------------------------------------------- picking up sugar
@export_group("Sugar pickup")
@export var pickup_range := 220.0        # max distance from the spoon's body to a cube
@export var spoon_half_length := 300.0   # the spoon's body is a vertical line this long (x2)
var _highlighted: Node = null
var _cap_label: Label

@export_group("Reach arc")
@export var show_reach := true
@export var reach_arc_deg := 180.0     # how wide the grab zone is, in front of the head
@export var reach_line := Color(1, 0.95, 0.5, 0.5)
@export var reach_line_width := 14.0   # keep thick, the camera is zoomed out
@export var reach_mark := Color(1, 0.15, 0.15, 0.95)   # red line at the middle of the arc = where the spoon looks
@export var reach_mark_width := 18.0
@export var reach_mark_length := 90.0   # how far the red line sticks in and out of the arc

func _ready() -> void:
	print(ProjectSettings.globalize_path("user://"))
	stats = stats.duplicate()
	UpgradeManager.player_stats = stats
	_base_skin = sprite.texture   # the plain spoon, so we can go back to it
	if get_parent() is Control:   # the decorative spoon on the main menu: mirror the save file, not the last run
		skin_ids_override = UpgradeManager.saved_upgrade_ids()
	UpgradeManager.upgrade_unlocked.connect(_refresh_stats)
	UpgradeManager.progress_reset.connect(_refresh_stats)   # new game / load: skin must follow
	_refresh_stats()
	_sprites.append(sprite)
	for s in _sprites:
		_base_scale[s] = s.scale
		_base_rot[s] = s.rotation
	_start_idle()
	_make_capacity_label()
	# The game scene loads the save right after this _ready(); give it a moment before sounds are allowed.
	await get_tree().process_frame
	await get_tree().process_frame
	_upgrade_sfx_enabled = true

func _refresh_stats(_upgrade: UpgradeResource = null) -> void:
	var old_capacity := sugar_holding_capacity
	max_speed = stats.move_speed
	sugar_holding_capacity = stats.holding_capacity
	_update_skin()
	if _upgrade_sfx_enabled and sugar_holding_capacity > old_capacity:
		AudioManager.play("capacity_upgrade")


## Closest point on the spoon's body (a line) to a world position.
func spoon_closest_point(point: Vector2) -> Vector2:
	var axis := Vector2.UP.rotated(sprite.rotation - deg_to_rad(head_angle_offset_deg)) * spoon_half_length
	return Geometry2D.get_closest_point_to_segment(point, global_position - axis, global_position + axis)


## The direction the spoon head points (unit vector).
func facing() -> Vector2:
	return Vector2.UP.rotated(_aim - deg_to_rad(head_angle_offset_deg))


## How far a point is from the head tip, or INF if it is outside the arc. A swing grabs only what is inside the arc.
func _head_distance(point: Vector2) -> float:
	var f := facing()
	var tip := global_position + f * spoon_half_length
	var to := point - tip
	var d := to.length()
	# Pull the angle origin slightly back (80px) so lunging over a cube still counts as in front of the head
	var arc_origin := global_position + f * (spoon_half_length - 80.0)
	var to_arc := point - arc_origin
	if d > 0.001 and absf(angle_difference(f.angle(), to_arc.angle())) > deg_to_rad(reach_arc_deg) * 0.5:
		return INF
	return d


## Handled the instant the key / button goes down (not polled once per physics frame), so swings,
## feeding and dashes respond on the very frame of the press - also during the parry slow motion.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		if not is_dashing:
			_interact()
	elif event.is_action_pressed("dash"):
		_try_dash()


func _try_dash() -> void:
	if not can_dash or is_dashing:
		return
	var input_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if input_dir != Vector2.ZERO:
		start_dash(input_dir)


## E: feed the pond if standing at its mouth, otherwise swing the spoon.
func _interact() -> void:
	var dialog := get_tree().get_first_node_in_group("dialog")
	if dialog != null and dialog.visible:
		return
	var pond := get_tree().get_first_node_in_group("pond")
	if pond != null and pond.try_feed(self):
		return
	var save_point := get_tree().get_first_node_in_group("save_point")
	if save_point != null and save_point.try_save(self):
		return
	_start_swing()   # swinging is allowed when full; a full spoon just can't grab anything


# ------------------------------------------------------------------ swing

func _start_swing() -> void:
	if _swinging or is_dashing or _swing_cd > 0.0:
		return
	_swinging = true
	_sweep_active = false
	_lunge_dir = facing()
	AudioManager.play("swing")
	# Grab immediately if a cube is already in range when E is pressed
	_try_grab_cube()

	var half := deg_to_rad(swing_arc_deg) * 0.5
	var t := create_tween()
	t.tween_property(self, "_swing_offset", -half, swing_windup) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	# the sweep: the push forward and active hit window start here
	t.tween_callback(func() -> void:
		_lunge_left = swing_lunge_time
		_sweep_active = true
		_try_grab_cube()
	)
	t.tween_property(self, "_swing_offset", half, swing_sweep) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	t.tween_callback(func() -> void:
		_try_grab_cube()
		_sweep_active = false
	)
	t.tween_property(self, "_swing_offset", 0.0, swing_recover) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_callback(func() -> void:
		_swinging = false
		_swing_cd = swing_cooldown)


## Grabs the closest cube in range if the spoon has room.
func _try_grab_cube() -> void:
	if carried_cubes().size() >= sugar_holding_capacity:
		return
	var cube := _nearest_pickable()
	if cube != null:
		cube.pick_up(self)
		pop(0.12)


func _nearest_pickable() -> Node:
	var best: Node = null
	var best_d := pickup_range + stats.pickup_range_bonus   # Long Reach adds to this
	for c in get_tree().get_nodes_in_group("sugar_cubes"):
		if c.is_following:
			continue
		var d: float = _head_distance(c.global_position)
		if d <= best_d:
			best = c
			best_d = d
	return best


## Lights up the cube that E would grab right now.
func _update_pickup_highlight() -> void:
	var want: Node = null
	if carried_cubes().size() < sugar_holding_capacity:
		want = _nearest_pickable()
	if want == _highlighted:
		return
	if is_instance_valid(_highlighted):
		_highlighted.set_highlight(false)
	_highlighted = want
	if _highlighted != null:
		_highlighted.set_highlight(true)


## True while the spoon can still hold another cube.
func has_free_slot() -> bool:
	return carried_cubes().size() < sugar_holding_capacity


## Sugar cubes currently following the spoon.
func carried_cubes() -> Array:
	return get_tree().get_nodes_in_group("sugar_cubes").filter(
		func(c): return c.is_following)


var _dash_cd_started_ms := 0

func start_dash(dir: Vector2):
	if stats.has_unlocked_dash == true:
		can_dash = false
		is_dashing = true
		dash_direction = dir.normalized()
		trigger_dash_shader()
		SoundEffects.play(SoundEffects.dash)
		await get_tree().create_timer(stats.dash_duration).timeout

		is_dashing = false
		_dash_cd_started_ms = Time.get_ticks_msec()   # the icon starts filling now
		await get_tree().create_timer(stats.dash_cooldown).timeout
		can_dash = true


## 0 = just dashed, 1 = ready. The HUD icon reads this.
func dash_ready_fraction() -> float:
	if can_dash:
		return 1.0
	if is_dashing or stats.dash_cooldown <= 0.0:
		return 0.0
	var elapsed := (Time.get_ticks_msec() - _dash_cd_started_ms) / 1000.0
	return clampf(elapsed / stats.dash_cooldown, 0.0, 1.0)

func add_sugar_rush() -> void:
	if _rush_timers.size() < rush_max_stacks:
		_rush_timers.append(rush_duration)
	elif rush_refresh_when_maxed:
		_rush_timers.sort()
		_rush_timers[0] = rush_duration
	sugar_rush_changed.emit(_rush_timers.size())


func sugar_rush_multiplier() -> float:
	return 1.0 + _rush_timers.size() * rush_value_bonus_per_stack


## Sugar Rush adds 200 to the player's normal movement speed while active.
## When Sugar Rush ends, normal upgraded movement speed is restored.
func _current_move_speed() -> float:
	var normal_speed := max_speed * speed_multiplier
	if not _rush_timers.is_empty():
		return normal_speed + 200.0
	return normal_speed


func _tick_sugar_rush(delta: float) -> void:
	
	if _rush_timers.is_empty():
		return
	
	var before := _rush_timers.size()
	for i in range(_rush_timers.size() - 1, -1, -1):
		_rush_timers[i] -= delta
		if _rush_timers[i] <= 0.0:
			_rush_timers.remove_at(i)
	if _rush_timers.size() != before:
		sugar_rush_changed.emit(_rush_timers.size())

## Prevents moving bodies (including lily pads or enemies) from pushing the player outside the pond.
func _keep_inside_pond() -> void:
	if _pond == null or not is_instance_valid(_pond):
		_pond = get_tree().get_first_node_in_group("pond")
	if _pond == null or not _pond.has_method("border_center") or not _pond.has_method("border_world_radius"):
		return

	var centre: Vector2 = _pond.border_center()
	var limit: float = maxf(_pond.border_world_radius() - player_border_radius, 0.0)
	var offset: Vector2 = global_position - centre
	if offset.length() <= limit:
		return

	var outward := offset.normalized()
	global_position = centre + outward * limit
	# Remove only the velocity component that points out through the border.
	var outward_speed := velocity.dot(outward)
	if outward_speed > 0.0:
		velocity -= outward * outward_speed


func _physics_process(delta: float) -> void:
	_swing_cd = maxf(_swing_cd - delta, 0.0)
	_tick_sugar_rush(delta)
	_update_rush_rainbow(delta)
	_update_capacity_label()
	if is_dashing:
		_aim_toward(dash_direction, delta)
		_apply_spoon_rotation()
		velocity = dash_direction * stats.dash_speed
		move_and_slide()
		_keep_inside_pond()
		return

	if _sweep_active:
		_try_grab_cube()

	_update_pickup_highlight()

	var input_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")

	# Turn the spoon toward where you are going (reduced turn speed while swinging so you can still adjust aim).
	if input_dir != Vector2.ZERO:
		var turn_mult := 0.35 if _swinging else 1.0
		_aim_toward(input_dir, delta * turn_mult)
		if _lunge_left > 0.0:
			_lunge_dir = facing()
	_apply_spoon_rotation()

	# The little push forward during a swing.
	if _lunge_left > 0.0:
		_lunge_left -= delta
		velocity = _lunge_dir * swing_lunge_speed
		move_and_slide()
		_keep_inside_pond()
		if _sweep_active:
			_try_grab_cube()
		_update_animation()
		if _lunge_left <= 0.0:
			velocity = velocity.limit_length(_current_move_speed())   # no sliding after the push
		return

	if input_dir != Vector2.ZERO:
		var accel := acceleration
		# Snappier direction changes: stronger acceleration when input opposes current velocity
		if velocity.dot(input_dir) < 0.0:
			accel *= turn_boost
		velocity = velocity.move_toward(input_dir * _current_move_speed(), accel * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)

	move_and_slide()
	_keep_inside_pond()
	if _sweep_active:
		_try_grab_cube()
	_update_animation()


# ------------------------------------------------------- spoon rotation

func _aim_toward(dir: Vector2, delta: float) -> void:
	var target := dir.angle() + PI * 0.5 + deg_to_rad(head_angle_offset_deg)
	_aim = lerp_angle(_aim, target, 1.0 - exp(-turn_speed * delta))


func _apply_spoon_rotation() -> void:
	var r: float = _base_rot[sprite] + _aim + _tilt + _swing_offset + _flip_offset
	sprite.rotation = r
	$CollisionShape2D.rotation = _aim - deg_to_rad(head_angle_offset_deg)   # the hitbox turns with the spoon
	queue_redraw()


# ------------------------------------------------------- animation control

func _update_animation() -> void:
	var speed := velocity.length()
	# Hysteresis so it doesn't flicker between idle and walk at the threshold
	var want := speed > (move_threshold * 0.5 if _moving else move_threshold)
	if want != _moving:
		_moving = want
		if _moving:
			_start_walk()
		else:
			_settle()
	# Walk faster/slower with actual speed
	if _state == &"walk" and _tween and _tween.is_valid():
		_tween.set_speed_scale(clampf(speed / maxf(_current_move_speed(), 1.0), 0.6, 1.0))


## One-shot "juice" (pickup, spawn, hit). Resumes idle/walk afterwards.
func pop(strength: float = 0.25) -> void:
	_state = &"pop"
	var t := _new_tween()
	_scale_step(t, Vector2.ONE * (1.0 + strength), 0.08, Tween.TRANS_BACK, Tween.EASE_OUT)
	_scale_step(t, Vector2.ONE, 0.18, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
	t.tween_callback(_resume)


## Called by the stealer the moment a parry lands (the instant Space is pressed in range).
func do_backflip() -> void:
	if _flipping:
		return
	_flipping = true
	var base_y := sprite.position.y

	# 1) Everything that must happen on the very frame of the key press:
	#    sound, white flash, camera punch-in, freeze, then slow motion (see parry_fx.gd)
	AudioManager.play("parry")
	_set_flash(1.0)
	_start_parry_fx()

	# 2) The flip (spin + fade the white out). Tweens run on game time, so they sit still during the
	#    freeze and play in slow motion afterwards.
	pop(0.3)
	var t := create_tween().set_parallel(true)
	t.tween_property(self, "_flip_offset", -TAU, flip_time) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_method(_set_flash, 1.0, 0.0, flash_fade_time)

	# 3) The hop (up then down)
	var hop := create_tween()
	hop.tween_property(sprite, "position:y", base_y - flip_hop_height, flip_time * 0.5) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	hop.tween_property(sprite, "position:y", base_y, flip_time * 0.5) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

	await t.finished
	_flip_offset = 0.0
	_flipping = false


func _start_parry_fx() -> void:
	if _parry_fx == null or not is_instance_valid(_parry_fx):
		_parry_fx = PARRY_FX.new()
		add_child(_parry_fx)
	_parry_fx.hitstop = parry_hitstop_time
	_parry_fx.slow_scale = parry_slowmo_scale
	_parry_fx.slow_time = parry_slowmo_time
	_parry_fx.release_time = parry_release_time
	_parry_fx.zoom_in_factor = parry_zoom
	_parry_fx.zoom_in_time = parry_zoom_time
	_parry_fx.follow_amount = parry_zoom_follow
	_parry_fx.start(self)


func _set_flash(v: float) -> void:
	if sprite.material is ShaderMaterial:
		sprite.material.set_shader_parameter("parry_flash", v)
	else:
		# fallback if the sprite has no flash shader
		sprite.self_modulate = Color.WHITE.lerp(Color(8, 8, 8), v)



# ------------------------------------------------------------------ states

func _start_idle() -> void:
	_state = &"idle"
	var t := _new_tween().set_loops()  # infinite
	var tilt := deg_to_rad(idle_tilt_deg)
	# Breathe in (taller + thinner) while leaning left, out while leaning right
	var big := Vector2(1.0 - idle_breath * 0.5, 1.0 + idle_breath)
	_key(t, -tilt, big, idle_half_time, Tween.EASE_IN_OUT)
	_key(t, tilt, Vector2.ONE, idle_half_time, Tween.EASE_IN_OUT)


func _start_walk() -> void:
	_state = &"walk"
	var t := _new_tween().set_loops()  # infinite
	var tilt := deg_to_rad(walk_tilt_deg)
	var h := walk_step_time * 0.5
	# Volume-preserving: wider = shorter, taller = thinner
	var stretch := Vector2(1.0 - walk_squash, 1.0 + walk_squash)
	var squash := Vector2(1.0 + walk_squash, 1.0 - walk_squash)
	for side in [1.0, -1.0]:
		# Swing through the middle: fastest rotation, stretched
		_key(t, 0.0, stretch, h, Tween.EASE_IN)
		# Land on this side: rotation eases to rest, squashed
		_key(t, tilt * side, squash, h, Tween.EASE_OUT)


func _settle() -> void:
	_state = &"settle"
	var t := _new_tween().set_parallel(true)
	# Wobble to rest like a spoon put down on a table
	t.tween_property(self, "_tilt", 0.0, 0.5) \
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	for s in _sprites:
		t.tween_property(s, "scale", _base_scale[s], 0.3) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.chain().tween_callback(_start_idle)


func _resume() -> void:
	if _moving:
		_start_walk()
	else:
		_start_idle()


# ----------------------------------------------------------------- helpers

## One keyframe: wobble (tilt) + scale multiplier, in parallel.
## The wobble goes into _tilt, which is added on top of the aim direction.
func _key(t: Tween, rot: float, scl: Vector2, dur: float, rot_ease: Tween.EaseType) -> void:
	t.tween_property(self, "_tilt", rot, dur) \
		.set_trans(Tween.TRANS_SINE).set_ease(rot_ease)
	for s in _sprites:
		t.parallel().tween_property(s, "scale", _base_scale[s] * scl, dur) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Scale-only step for BOTH sprites (used by pop()).
func _scale_step(t: Tween, scl: Vector2, dur: float, trans: Tween.TransitionType, ease_type: Tween.EaseType) -> void:
	var first := true
	for s in _sprites:
		if first:
			first = false
		else:
			t.parallel()
		t.tween_property(s, "scale", _base_scale[s] * scl, dur) \
			.set_trans(trans).set_ease(ease_type)


## Always kill the previous tween before making a new one (no property fights).
func _new_tween() -> Tween:
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	return _tween


func trigger_dash_shader():
	if not (sprite.material is ShaderMaterial):
		return
	var set_flash := func(val: float) -> void:
		sprite.material.set_shader_parameter("flash_intensity", val)
	var tween := create_tween()
	tween.tween_method(set_flash, 0.0, 1.0, 0.25)
	tween.tween_method(set_flash, 1.0, 0.0, 0.2)


# ------------------------------------------------------- number above the spoon

func _make_capacity_label() -> void:
	_cap_label = Label.new()
	_cap_label.size = Vector2(400, 160)
	_cap_label.position = Vector2(-200, -spoon_half_length - 280)   # above the spoon, doesn't rotate
	_cap_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cap_label.add_theme_font_size_override("font_size", 130)
	_cap_label.add_theme_constant_override("outline_size", 20)
	_cap_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_cap_label.z_index = 5
	add_child(_cap_label)


func _update_capacity_label() -> void:
	var left := sugar_holding_capacity - carried_cubes().size()
	_cap_label.text = "FULL" if left <= 0 else str(left)
	_cap_label.add_theme_color_override("font_color", Color.ORANGE_RED if left <= 0 else Color.WHITE)


# ------------------------------------------------------- reach arc

func _draw() -> void:
	if not show_reach or stats == null:
		return
	if carried_cubes().size() >= sugar_holding_capacity:
		return   # can't carry any more, so no arc
	var f := facing()
	var r := pickup_range + stats.pickup_range_bonus
	var half := deg_to_rad(reach_arc_deg) * 0.5
	var a := f.angle()
	var tip := f * spoon_half_length
	draw_arc(tip, r, a - half, a + half, 40, reach_line, reach_line_width, true)
	# red line at the exact middle of the arc: the direction the spoon is facing
	draw_line(tip + f * (r - reach_mark_length * 0.5), tip + f * (r + reach_mark_length * 0.5),
		reach_mark, reach_mark_width, true)

## Picks the sprite for the highest capacity upgrade you own - or the plain spoon if none.
func _update_skin() -> void:
	var ids: Dictionary = skin_ids_override if skin_ids_override is Dictionary else UpgradeManager.unlocked_upgrade_ids
	var tex: Texture2D = _base_skin
	if ids.has("capacity_3") and skin_capacity_3:
		tex = skin_capacity_3
	elif ids.has("capacity_2") and skin_capacity_2:
		tex = skin_capacity_2
	elif ids.has("capacity_1") and skin_capacity_1:
		tex = skin_capacity_1
	if tex == null or tex == sprite.texture:
		return
	var upgraded := tex != _base_skin
	sprite.texture = tex
	if upgraded:
		pop(0.3)   # a little squash and stretch so the change feels good
		star_pop.restart()
		star_pop.emitting = true


## Shows the skin for a given set of upgrade ids without touching the run (main menu preview).
func preview_skin(ids: Dictionary) -> void:
	skin_ids_override = ids
	_update_skin()
		

func _update_rush_rainbow(delta: float) -> void:
	if not (sprite.material is ShaderMaterial):
		return

	var shader_material := sprite.material as ShaderMaterial

	if _rush_timers.is_empty():
		shader_material.set_shader_parameter("rainbow_strength", 0.0)
		_rush_rainbow_time = 0.0
		return

	_rush_rainbow_time += delta * 2.5

	shader_material.set_shader_parameter(
		"rainbow_hue",
		fposmod(_rush_rainbow_time, 1.0)
	)
	shader_material.set_shader_parameter("rainbow_strength", 1.0)
