extends CharacterBody2D


@export_group("Value label")
@export var show_value := true
@export var value_font_size := 90
@export var value_offset := Vector2(0, -150)   # above the cube
var _value_label: Label
var _shown_value := -1
var _reach_level := 0.0
# ------------------------------------------------------------ following (carried)
@export var follow: FollowBehaviorNode
@export var target: Node2D
@onready var death_p: CPUParticles2D = $CPUParticles2D

@export var separation_radius: float = 60.0


# ------------------------------------------------------------ running away (free)
@export_group("Running away")
@export var wander_speed: float = 140.0    # constant drift when nobody is near (DVD-logo style)
@export var flee_speed: float = 330.0      # keep this BELOW the player's speed (400) or they can't be caught
@export var flee_radius: float = 750.0     # how close the spoon can get before the cube panics
@export var min_flee_radius: float = 350.0 # the Tiptoe upgrade can never shrink the panic zone below this
@export var flee_accel: float = 1200.0     # how quickly it changes direction
@export var cube_radius: float = 90.0      # used to bounce off the border by the cube's edge
@export var bounce_lock_time: float = 0.6  # after hitting the border, ignore the spoon for this long

@export_group("Animation")
@export var flip_with_direction := true

@export_group("Lifetime")
@export var lifetime := 30.0          # seconds from spawn until the cube dissolves
@export var fresh_time := 6.0         # at first the cube keeps full size and value
@export var blink_time := 6.0         # blinks during the last N seconds before dissolving
@export var min_scale := 0.55         # size it shrinks to just before it dissolves
@export var min_value_fraction := 0.2 # value it falls to (0.2 of 5 sugar = 1 sugar)

@onready var separation_area: Area2D = $seperation_area
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

var is_following: bool = false
var _delivered: bool = false
var _anim: StringName = &""
var _pond: Node = null
var _player: Node2D = null
var _bounce_lock := 0.0

var is_shader_visible:bool = false
var _age := 0.0
var _dissolving := false
var _dying := false
var _sprite_base_scale := Vector2.ONE

func _ready() -> void:
	add_to_group("sugar_cubes")
	_sprite_base_scale = sprite.scale
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var shape := $seperation_area/CollisionShape2D.shape as CircleShape2D
	separation_radius = shape.radius
	velocity = Vector2.from_angle(randf() * TAU) * wander_speed
	_set_anim(&"idle")
	_make_value_label()
	_ensure_follow()


func _process(delta: float) -> void:
	if _delivered or _dissolving:
		return
	_age += delta
	var f := freshness()
	sprite.scale = _sprite_base_scale * lerpf(min_scale, 1.0, f)
	# Blink faster and faster as the end gets closer.
	var left := lifetime - _age
	if left > blink_time:
		sprite.visible = true
	else:
		var rate := lerpf(4.0, 14.0, 1.0 - left / blink_time)   # blinks per second
		sprite.visible = int(_age * rate * 2.0) % 2 != 0   # on/off blink
		_update_value_label()
	_value_label.visible = show_value and sprite.visible   # blinks along with the cube
	if _age >= lifetime:
		_dissolve()


## 1.0 = brand new, 0.0 = about to dissolve.
func freshness() -> float:
	return clampf(1.0 - (_age - fresh_time) / maxf(lifetime - fresh_time, 0.01), 0.0, 1.0)


## How much sugar this cube is worth right now, given its full value (e.g. 5).
func value_for(full_value: int) -> int:
	var frac := lerpf(min_value_fraction, 1.0, freshness())
	var rush := 1.0
	if _player != null and _player.has_method("sugar_rush_multiplier"):
		rush = _player.sugar_rush_multiplier()
	return maxi(roundi(full_value * frac * rush), 1)


func _dissolve() -> void:
	_value_label.visible = false
	_dissolving = true
	is_following = false
	remove_from_group("sugar_cubes")   # can't be grabbed or counted any more
	velocity = Vector2.ZERO
	$CollisionShape2D.set_deferred("disabled", true)
	separation_area.set_deferred("monitoring", false)
	sprite.visible = true
	sprite.self_modulate.a = 1.0
	var t := create_tween().set_parallel(true)
	t.tween_property(sprite, "scale", Vector2.ZERO, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.tween_property(sprite, "self_modulate:a", 0.0, 0.4)
	t.chain().tween_callback(queue_free)


func _physics_process(delta: float) -> void:
	if _delivered or _dissolving:
		return
	# The pond and player are found lazily because they may be created after us.
	if _pond == null:
		_pond = get_tree().get_first_node_in_group("pond")
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
		# Prevent the player's physical hitbox from kicking the cube away during lunges
		if _player is PhysicsBody2D:
			add_collision_exception_with(_player)
			_player.add_collision_exception_with(self)

	if is_following:
		_follow_target()
	else:
		_run_free(delta)

	move_and_slide()

	if not is_following:
		_bounce_off_border()

	if flip_with_direction and absf(velocity.x) > 1.0:
		sprite.flip_h = velocity.x > 0.0


## The follow behaviour comes from base_sugar.tres. If that file can't be loaded (for example a
## folder-name capitalisation mismatch, which breaks on Linux / the web build but not on Windows/Mac),
## the cube would silently never follow the spoon. Fall back to a built-in one so it always works.
func _ensure_follow() -> void:
	if follow != null and follow.has_method("compute_velocity"):
		return
	push_warning("sugar: follow behaviour missing, using the built-in default (check scenes/sugar/base_sugar.tres)")
	follow = FollowBehaviorNode.new()
	follow.speed = 1000.0


# ------------------------------------------------------------------ upgrade effects

## Sweet Talk: 1.0 normally, 0.8 = 20% slower.
func _speed_mult() -> float:
	if _player != null and _player.stats != null:
		return _player.stats.cube_speed_mult
	return 1.0


## Tiptoe: how many pixels smaller the panic zone is.
func _scare_reduction() -> float:
	if _player != null and _player.stats != null:
		return _player.stats.scare_radius_reduction
	return 0.0


# ------------------------------------------------------------------ free movement

func _run_free(delta: float) -> void:
	if _bounce_lock > 0.0:
		_bounce_lock -= delta

	var scared := false
	if _player != null and _player.has_method("spoon_closest_point"):
		var from_spoon: Vector2 = global_position - _player.spoon_closest_point(global_position)
		var d := from_spoon.length()
		if d < maxf(flee_radius - _scare_reduction(), min_flee_radius):
			scared = true
			var away := from_spoon / d if d > 0.001 else Vector2.from_angle(randf() * TAU)

			if _bounce_lock <= 0.0:
				velocity = velocity.move_toward(away * flee_speed * _speed_mult(), flee_accel * delta)

	if not scared and _bounce_lock <= 0.0:
		# DVD-logo drift: keep going in a straight line at a constant speed.
		if velocity.length() < 1.0:
			velocity = Vector2.from_angle(randf() * TAU) * wander_speed * _speed_mult()
		velocity = velocity.move_toward(velocity.normalized() * wander_speed * _speed_mult(), flee_accel * delta)

	_set_anim(&"scared" if scared else &"idle")


## Perfect reflection off the circular pond border, like the DVD logo.
func _bounce_off_border() -> void:
	if _pond == null:
		return
	var centre: Vector2 = _pond.border_center()
	var off := global_position - centre
	var limit: float = _pond.border_world_radius() - cube_radius
	if off.length() <= limit:
		return
	var n_out := off.normalized()
	global_position = centre + n_out * limit
	if velocity.dot(n_out) > 0.0:
		velocity = velocity.bounce(-n_out)   # bounce() wants the normal pointing back inside
		# Keep flying the way we bounced for a moment, otherwise the "run away" push
		# shoves the cube straight back into the wall and it slides along it.
		velocity = velocity.normalized() * maxf(velocity.length(), flee_speed * _speed_mult())
		_bounce_lock = bounce_lock_time


# ------------------------------------------------------------------ following

func _set_outline(value: float) -> void:
	if sprite.material is ShaderMaterial:
		sprite.material.set_shader_parameter("outline_opacity", value)


func _follow_target() -> void:
	if not target or not follow:
		if is_shader_visible :
			_set_outline(0.0)
			is_shader_visible = false
		return
	if not is_shader_visible :
		_set_outline(1.0)
		is_shader_visible = true
	velocity = follow.compute_velocity(
		self, target,
		separation_area.get_overlapping_bodies(),
		separation_radius
	)

# ------------------------------------------------------------------ called by others

## Called by the player when E is pressed close enough.
func pick_up(by: Node2D) -> void:
	target = by
	is_following = true
	set_highlight(false)
	_set_anim(&"carried")
	SoundEffects.play(SoundEffects.catch_cube)   # last, so a sound problem can never stop the cube from sticking


## Brightens the cube that E would pick up right now.
func set_highlight(on: bool) -> void:
	sprite.modulate = Color(1.5, 1.5, 0.9) if on else Color.WHITE


## Called by the pond. Flies to the mouth, shrinks, disappears.
func deliver_to(point: Vector2) -> void:
	_value_label.visible = false
	if _delivered:
		return
	_delivered = true
	sprite.visible = true
	sprite.self_modulate.a = 1.0
	is_following = false
	remove_from_group("sugar_cubes")
	velocity = Vector2.ZERO
	$CollisionShape2D.set_deferred("disabled", true)
	separation_area.set_deferred("monitoring", false)
	var t := create_tween().set_parallel(true)
	t.tween_property(self, "global_position", point, 0.45) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	t.tween_property(sprite, "scale", Vector2.ZERO, 0.45)
	t.chain().tween_callback(queue_free)


# ------------------------------------------------------------------ animation

## Plays an animation if it exists. Missing names are ignored, so you can add art one at a time.
func _set_anim(anim: StringName) -> void:
	if anim == _anim:
		return
	_anim = anim
	if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(anim):
		sprite.play(anim)

## Called by the player every frame: 0 = out of reach, 0.45 = in reach, 1 = the cube E/swing would grab.
func set_reach(level: float) -> void:
	if is_following or is_equal_approx(level, _reach_level):
		return
	_reach_level = level
	_set_outline(level)


func _make_value_label() -> void:
	_value_label = Label.new()
	_value_label.size = Vector2(160, 110)
	_value_label.position = value_offset - _value_label.size * 0.5
	_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_value_label.add_theme_font_size_override("font_size", value_font_size)
	_value_label.add_theme_constant_override("outline_size", 16)
	_value_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_value_label.z_index = 2
	_value_label.visible = show_value
	add_child(_value_label)


## Shows what the cube is worth right now: green when fresh, red when nearly worthless.
func _update_value_label() -> void:
	if _pond == null or _value_label == null:
		return
	var full: int = _pond.sugar_per_cube
	var v := value_for(full)
	if v == _shown_value:
		return
	_shown_value = v
	_value_label.text = str(v)
	var t := clampf(float(v - 1) / maxf(float(full - 1), 1.0), 0.0, 1.0)
	_value_label.add_theme_color_override("font_color", Color.from_hsv(lerpf(0.0, 0.33, t), 0.85, 1.0))

## A sugar thief hit this cube: it pops into particles and is gone (it no longer counts as carried).
func die() -> void:
	if _dying:
		return
	_dying = true
	_dissolving = true            # stops all movement / blinking logic
	is_following = false
	remove_from_group("sugar_cubes")
	velocity = Vector2.ZERO
	sprite.visible = false
	_value_label.visible = false
	$CollisionShape2D.set_deferred("disabled", true)
	separation_area.set_deferred("monitoring", false)
	death_p.emitting = true
	# safety net in case the particles' finished signal never arrives
	await get_tree().create_timer(2.0).timeout
	if is_instance_valid(self):
		queue_free()


func _on_cpu_particles_2d_finished() -> void:
	queue_free()
