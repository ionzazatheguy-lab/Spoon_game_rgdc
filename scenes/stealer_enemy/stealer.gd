extends Area2D
# Scene layout:
#   Enemy (Area2D)  <- this script (this is the HITBOX: kills sugar cubes, hurts the player)
#     Sprite2D      (art should face RIGHT)
#     CollisionShape2D          (the enemy's actual body)
#     WarningIcon   (Sprite2D, arrow/exclamation art that points RIGHT)
#     ParryZone     (Area2D)
#       CollisionShape2D        (a bigger circle around the enemy, e.g. radius 300)
#
# Collision setup:
#   Enemy (root): mask = player layer + sugar cube layer
#   ParryZone:    layer = none, mask = player layer
# Groups: player body -> "player", sugar cubes -> "sugar_cube"
# Input Map: add an action called "parry" and bind it to Space.

enum State { WARNING, LAUNCHED, PARRIED }

@export var spawn_margin := 200.0   # how far outside the screen edge to spawn
@export var warning_time := 1.0
@export var launch_speed := 2500.0
@export var parried_speed_mult := 1.3
@export var lifetime_after_launch := 5.0
@export var screen_margin := 60.0       # how far inside the screen edge the icon sits
@export var icon_ahead_offset := 120.0  # icon distance ahead of the enemy if it's already on screen
## Space pressed up to this many seconds BEFORE the enemy reaches the parry zone still counts
## (so a slightly early press is not thrown away).
@export var parry_buffer := 0.10

var state := State.WARNING
var direction := Vector2.RIGHT
var speed := 0.0
var _timer := 0.0
var _player_in_zone := false
var _parry_buffered_until_ms := 0
var player: Node2D

@onready var sprite: Sprite2D = $Sprite2D
@onready var icon: Sprite2D = $warning_icon

@onready var parry_zone: Area2D = $parryzone



func _ready() -> void:
	player = get_tree().get_first_node_in_group("player")

	var view := get_viewport()
	var rect: Rect2 = view.get_canvas_transform().affine_inverse() * view.get_visible_rect()
	var radius := rect.size.length() * 0.5 + spawn_margin   # just beyond the screen corners
	global_position = rect.get_center() + Vector2.from_angle(randf() * TAU) * radius
	if is_instance_valid(player):
		direction = (player.global_position - global_position).normalized()
	rotation = direction.angle()

	icon.top_level = true   # icon ignores the enemy's position/rotation, we place it ourselves
	icon.show()
	icon.z_index = 100
	
	area_entered.connect(_on_hit)
	body_entered.connect(_on_hit)

	# Parry zone: tracks whether the player is inside it
	parry_zone.body_entered.connect(_on_zone_entered)
	parry_zone.area_entered.connect(_on_zone_entered)
	parry_zone.body_exited.connect(_on_zone_exited)
	parry_zone.area_exited.connect(_on_zone_exited)


func _input(event: InputEvent) -> void:
	# _input, not _unhandled_input: Space is also "ui_accept", so a focused UI button would
	# swallow the key before the parry ever saw it. This way the parry reacts the instant Space goes down.
	if not event.is_action_pressed("parry"):
		return
	if not _try_parry():
		# too early (or nothing in range yet): remember the press for a split second
		_parry_buffered_until_ms = Time.get_ticks_msec() + int(parry_buffer * 1000.0)


## Parries right now if the enemy is flying and the spoon is inside the parry zone.
func _try_parry() -> bool:
	if state != State.LAUNCHED or not _in_zone_now():
		return false
	var focused := get_viewport().gui_get_focus_owner()
	if focused != null:
		focused.release_focus()   # so the same Space press can't also click a focused button
	_parry()
	return true


func _in_zone_now() -> bool:
	return _player_in_zone or (is_instance_valid(player) and parry_zone.overlaps_body(player))


func _physics_process(delta: float) -> void:
	_timer += delta
	match state:
		State.WARNING:
			_place_icon()
			icon.modulate.a = 0.6 + 0.4 * sin(_timer * 20.0)   # blink
			if _timer >= warning_time:
				_launch()
		State.LAUNCHED, State.PARRIED:
			if state == State.LAUNCHED and Time.get_ticks_msec() <= _parry_buffered_until_ms:
				_try_parry()   # Space was pressed a moment ago; now the enemy is in range
			global_position += direction * speed * delta
			if _timer >= lifetime_after_launch:
				queue_free()


# Puts the warning icon on the enemy's fixed flight line, inside the camera view.
# It only depends on the enemy's path and the camera, not on the player.
func _place_icon() -> void:
	var view := get_viewport()
	var full: Rect2 = view.get_canvas_transform().affine_inverse() * view.get_visible_rect()
	var rect := full.grow(-screen_margin)

	var pos: Vector2
	if rect.has_point(global_position):
		# Enemy is already visible: show the icon a bit ahead of it
		pos = global_position + direction * icon_ahead_offset
	else:
		var closest := global_position + direction * (rect.get_center() - global_position).dot(direction)
		var origin := closest.clamp(rect.position, rect.end)
		pos = _exit_point(rect, origin, -direction)

	# Keep the whole sprite inside the screen (accounts for its size and scale)
	var half := icon.get_rect().size * icon.global_scale.abs() * 0.5
	icon.global_position = pos.clamp(full.position + half, full.end - half)
	icon.rotation = 0.0   # never tilts, reads straight like a book

# Where a ray starting inside `rect` leaves it
func _exit_point(rect: Rect2, from: Vector2, dir: Vector2) -> Vector2:
	var t := INF
	if dir.x > 0.0:
		t = minf(t, (rect.end.x - from.x) / dir.x)
	elif dir.x < 0.0:
		t = minf(t, (rect.position.x - from.x) / dir.x)
	if dir.y > 0.0:
		t = minf(t, (rect.end.y - from.y) / dir.y)
	elif dir.y < 0.0:
		t = minf(t, (rect.position.y - from.y) / dir.y)
	return from + dir * t


func _launch() -> void:
	state = State.LAUNCHED
	_timer = 0.0
	speed = launch_speed
	icon.hide()


func _parry() -> void:
	_parry_buffered_until_ms = 0
	# Feedback first: sound, zoom, hit-stop and slow-mo all start on the very frame of the key press.
	if is_instance_valid(player) and player.has_method("do_backflip"):
		player.do_backflip()
	if is_instance_valid(player) and player.has_method("add_sugar_rush"):
		player.add_sugar_rush()

	state = State.PARRIED
	_timer = 0.0
	direction = -direction          # fly back the way it came
	speed *= parried_speed_mult
	rotation = direction.angle()
	sprite.modulate = Color.GREEN
	parry_zone.set_deferred("monitoring", false)   # zone is done, stop listening


func _on_zone_entered(other: Node) -> void:
	if other.is_in_group("player"):
		_player_in_zone = true


func _on_zone_exited(other: Node) -> void:
	if other.is_in_group("player"):
		_player_in_zone = false


func _on_hit(other: Node) -> void:
	print("hit: ", other.name, " groups: ", other.get_groups())
	if other.is_in_group("sugar_cubes"):
		
		
		if other.has_method("die"):
			other.die()
		else:
			other.queue_free()
	
