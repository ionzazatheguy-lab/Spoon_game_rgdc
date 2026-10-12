extends CharacterBody2D

@onready var sprite: Sprite2D = $spoon_front


@export var stats:PlayerStats
# ---------------------------------------------------------------- movement
var max_speed: float
@export var acceleration: float = 1600.0
@export var friction: float = 1400.0
@export var turn_boost: float = 2.0  # extra acceleration when reversing direction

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

func _ready() -> void:
	print(ProjectSettings.globalize_path("user://"))
	stats = stats.duplicate()
	UpgradeManager.player_stats = stats
	UpgradeManager.upgrade_unlocked.connect(_refresh_stats)
	_refresh_stats()
	_sprites.append(sprite)
	for s in _sprites:
		_base_scale[s] = s.scale
		_base_rot[s] = s.rotation
	_start_idle()

func _refresh_stats(_upgrade: UpgradeResource = null) -> void:
	max_speed = stats.move_speed
	sugar_holding_capacity = stats.holding_capacity


## Closest point on the spoon's body (a line) to a world position.
func spoon_closest_point(point: Vector2) -> Vector2:
	var axis := Vector2.UP.rotated(sprite.rotation) * spoon_half_length
	return Geometry2D.get_closest_point_to_segment(point, global_position - axis, global_position + axis)


## E: feed the pond if standing at its mouth, otherwise pick up the closest cube.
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
	if carried_cubes().size() >= sugar_holding_capacity:
		print("Spoon is full!")
		return
	var cube := _nearest_pickable()
	if cube != null:
		cube.pick_up(self)


func _nearest_pickable() -> Node:
	var best: Node = null
	var best_d := pickup_range + stats.pickup_range_bonus   # Long Reach adds to this
	for c in get_tree().get_nodes_in_group("sugar_cubes"):
		if c.is_following:
			continue
		var d: float = c.global_position.distance_to(spoon_closest_point(c.global_position))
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


## Sugar cubes currently following the spoon.
func carried_cubes() -> Array:
	return get_tree().get_nodes_in_group("sugar_cubes").filter(
		func(c): return c.is_following)

func start_dash(dir:Vector2):
	
	if stats.has_unlocked_dash == true:
		can_dash = false
		is_dashing = true
		dash_direction = dir.normalized()
		trigger_dash_shader()
		await get_tree().create_timer(stats.dash_duration).timeout
		
		is_dashing = false
		
		await get_tree().create_timer(stats.dash_cooldown).timeout
		can_dash = true

func _physics_process(delta: float) -> void:
	
	if is_dashing:
		velocity = dash_direction * stats.dash_speed
		move_and_slide()
		return
	
	if Input.is_action_just_pressed("interact"):
		_interact()
	_update_pickup_highlight()

	var input_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")

	if input_dir != Vector2.ZERO:
		var accel := acceleration
		# Snappier direction changes: stronger acceleration when input opposes current velocity
		if velocity.dot(input_dir) < 0.0:
			accel *= turn_boost
		velocity = velocity.move_toward(input_dir * max_speed * speed_multiplier, accel * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)
	if Input.is_action_just_pressed("dash") and can_dash and input_dir != Vector2.ZERO:
		start_dash(input_dir)

	move_and_slide()
	_update_animation()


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
		_tween.set_speed_scale(clampf(speed / max_speed, 0.6, 1.0))


## One-shot "juice" (pickup, spawn, hit). Resumes idle/walk afterwards.
func pop(strength: float = 0.25) -> void:
	_state = &"pop"
	var t := _new_tween()
	_scale_step(t, Vector2.ONE * (1.0 + strength), 0.08, Tween.TRANS_BACK, Tween.EASE_OUT)
	_scale_step(t, Vector2.ONE, 0.18, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
	t.tween_callback(_resume)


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
	for s in _sprites:
		t.tween_property(s, "rotation", _base_rot[s], 0.5) \
			.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		t.tween_property(s, "scale", _base_scale[s], 0.3) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.chain().tween_callback(_start_idle)


func _resume() -> void:
	if _moving:
		_start_walk()
	else:
		_start_idle()


# ----------------------------------------------------------------- helpers

## One keyframe for BOTH sprites: rotation offset + scale multiplier, in parallel.
func _key(t: Tween, rot: float, scl: Vector2, dur: float, rot_ease: Tween.EaseType) -> void:
	var first := true
	for s in _sprites:
		if first:
			first = false
		else:
			t.parallel()
		t.tween_property(s, "rotation", _base_rot[s] + rot, dur) \
			.set_trans(Tween.TRANS_SINE).set_ease(rot_ease)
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
