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

@export var spawn_radius := 4000.0
@export var warning_time := 1.0
@export var launch_speed := 2500.0
@export var parried_speed_mult := 1.3
@export var lifetime_after_launch := 5.0
@export var screen_margin := 60.0       # how far inside the screen edge the icon sits
@export var icon_ahead_offset := 120.0  # icon distance ahead of the enemy if it's already on screen

var state := State.WARNING
var direction := Vector2.RIGHT
var speed := 0.0
var _timer := 0.0
var _player_in_zone := false
var player: Node2D

@onready var sprite: Sprite2D = $Sprite2D
@onready var icon: Sprite2D = $warning_icon

@onready var parry_zone: Area2D = $parryzone



func _ready() -> void:
	player = get_tree().get_first_node_in_group("player")

	# Random point ON the 4000px circle around (0, 0):
	global_position = Vector2.from_angle(randf() * TAU) * spawn_radius
	# Want anywhere INSIDE the circle instead? Use this line:
	# global_position = Vector2.from_angle(randf() * TAU) * spawn_radius * sqrt(randf())

	# Aim ONCE, when the warning starts. After this the enemy never follows the player.
	if is_instance_valid(player):
		direction = (player.global_position - global_position).normalized()
	rotation = direction.angle()

	icon.top_level = true   # icon ignores the enemy's position/rotation, we place it ourselves

	area_entered.connect(_on_hit)
	body_entered.connect(_on_hit)

	# Parry zone: tracks whether the player is inside it
	parry_zone.body_entered.connect(_on_zone_entered)
	parry_zone.area_entered.connect(_on_zone_entered)
	parry_zone.body_exited.connect(_on_zone_exited)
	parry_zone.area_exited.connect(_on_zone_exited)


func _unhandled_input(event: InputEvent) -> void:
	# Space pressed while the enemy is flying AND the player is inside its parry zone
	if event.is_action_pressed("parry") and state == State.LAUNCHED and _player_in_zone:
		_parry()


func _physics_process(delta: float) -> void:
	_timer += delta
	match state:
		State.WARNING:
			_place_icon()
			icon.modulate.a = 0.6 + 0.4 * sin(_timer * 20.0)   # blink
			if _timer >= warning_time:
				_launch()
		State.LAUNCHED, State.PARRIED:
			global_position += direction * speed * delta
			if _timer >= lifetime_after_launch:
				queue_free()


# Puts the warning icon on the enemy's fixed flight line, inside the camera view.
# It only depends on the enemy's path and the camera, not on the player.
func _place_icon() -> void:
	var view := get_viewport()
	var rect: Rect2 = view.get_canvas_transform().affine_inverse() * view.get_visible_rect()
	rect = rect.grow(-screen_margin)

	if rect.has_point(global_position):
		# Enemy is already visible: show the icon a bit ahead of it
		icon.global_position = global_position + direction * icon_ahead_offset
	else:
		# Point on the flight line closest to the screen center, then walk back
		# toward the enemy until we hit the screen edge
		var closest := global_position + direction * (rect.get_center() - global_position).dot(direction)
		var origin := closest.clamp(rect.position, rect.end)
		icon.global_position = _exit_point(rect, origin, -direction)

	icon.rotation = direction.angle()   # arrow points the way the enemy will fly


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
	if other.is_in_group("sugar_cube"):
		var cube := other.get_parent()   # seperation_area is a child of the actual cube
		if cube.has_method("die"):
			cube.die()
		else:
			cube.queue_free()
	
