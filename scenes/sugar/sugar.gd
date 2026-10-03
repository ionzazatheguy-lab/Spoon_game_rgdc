extends CharacterBody2D

@export var target: Node2D
@export var speed: float = 200.0
@export var follow_distance: float = 80.0
@export var separation_radius: float = 60.0
@export var separation_weight: float = 8.0

@onready var separation_area: Area2D = $seperation_area
@onready var sep_shape: CollisionShape2D = $seperation_area/CollisionShape2D



func _ready() -> void:
	add_to_group("sugar_cubes")
	var shape := $seperation_area/CollisionShape2D.shape as CircleShape2D
	separation_radius = shape.radius

func _physics_process(_delta: float) -> void:
	if not target:
		return

	var to_target := target.global_position - global_position
	var dist := to_target.length()
	var desired := Vector2.ZERO
	if dist > follow_distance:
		desired = to_target.normalized() * minf(speed, (dist - follow_distance) * 4.0)

	var sep := Vector2.ZERO
	for other in separation_area.get_overlapping_bodies():
		if other == self or not other.is_in_group("sugar_cubes"):
			continue
		var diff: Vector2 = global_position - other.global_position
		var d := diff.length()
		if d >= separation_radius:   # area overlaps by shape, not center distance
			continue
		if d < 0.001:
			diff = Vector2.from_angle(randf() * TAU)
			d = 0.001
		sep += diff.normalized() * (1.0 - d / separation_radius)

	desired *= (1.0 - clampf(sep.length(), 0.0, 1.0))   # crowded cubes stop chasing
	velocity = (desired + sep * separation_weight * speed).limit_length(speed * 1.5)
	move_and_slide()
