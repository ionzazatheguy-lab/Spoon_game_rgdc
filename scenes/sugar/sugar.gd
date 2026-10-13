extends CharacterBody2D



# ------------------------------------------------------------ following (carried)
@export var follow: FollowBehavior
@export var target: Node2D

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
var _sprite_base_scale := Vector2.ONE

func _ready() -> void:
	add_to_group("sugar_cubes")
	_sprite_base_scale = sprite.scale
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var shape := $seperation_area/CollisionShape2D.shape as CircleShape2D
	separation_radius = shape.radius
	velocity = Vector2.from_angle(randf() * TAU) * wander_speed
	_set_anim(&"idle")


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
	if _age >= lifetime:
		_dissolve()


## 1.0 = brand new, 0.0 = about to dissolve.
func freshness() -> float:
	return clampf(1.0 - (_age - fresh_time) / maxf(lifetime - fresh_time, 0.01), 0.0, 1.0)


## How much sugar this cube is worth right now, given its full value (e.g. 5).
func value_for(full_value: int) -> int:
	var frac := lerpf(min_value_fraction, 1.0, freshness())
	return maxi(roundi(full_value * frac), 1)


func _dissolve() -> void:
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

	if is_following:
		_follow_target()
	else:
		_run_free(delta)

	move_and_slide()

	if not is_following:
		_bounce_off_border()

	if flip_with_direction and absf(velocity.x) > 1.0:
		sprite.flip_h = velocity.x > 0.0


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


## Brightens the cube that E would pick up right now.
func set_highlight(on: bool) -> void:
	sprite.modulate = Color(1.5, 1.5, 0.9) if on else Color.WHITE


## Called by the pond. Flies to the mouth, shrinks, disappears.
func deliver_to(point: Vector2) -> void:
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
