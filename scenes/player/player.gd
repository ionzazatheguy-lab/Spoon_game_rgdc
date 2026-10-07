extends CharacterBody2D

@onready var spoon_front: Sprite2D = $spoon_front

@export var stats:PlayerStats
# ---------------------------------------------------------------- movement
# var stats.move_speed: float
@export var acceleration: float = 1600.0
@export var friction: float = 1400.0
@export var turn_boost: float = 2.0  # extra acceleration when reversing direction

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

func _ready() -> void:
	
	if stats == null:
		stats = PlayerStats.new()
		
	# Connect signal to print/debug speed changes
	stats.stats_changed.connect(_on_stats_changed)

	# Register the EXACT resource instance with the Autoload
	UpgradeManager.register_player_stats(stats)
	
	
	
	_sprites.append(spoon_front)
	#_sprites.append(spoon_back)
	for s in _sprites:
		_base_scale[s] = s.scale
		_base_rot[s] = s.rotation
	_start_idle()


func _physics_process(delta: float) -> void:
	
	
	var input_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")

	if input_dir != Vector2.ZERO:
		var accel := acceleration
		# Snappier direction changes: stronger acceleration when input opposes current velocity
		if velocity.dot(input_dir) < 0.0:
			accel *= turn_boost
		velocity = velocity.move_toward(input_dir * stats.move_speed * speed_multiplier, accel * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)

	move_and_slide()
	_update_animation()

func _on_stats_changed() -> void:
	print("Updated Move Speed: ", stats.move_speed)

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
		_tween.set_speed_scale(clampf(speed / stats.move_speed, 0.6, 1.0))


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
