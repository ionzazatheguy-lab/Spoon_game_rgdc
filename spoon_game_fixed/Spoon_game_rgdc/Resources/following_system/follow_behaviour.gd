class_name FollowBehaviorNode
extends Resource

@export var speed: float = 200.0
@export var follow_distance: float = 80.0
@export var separation_weight: float = 8.0
@export var neighbor_group: StringName = &"sugar_cubes"


## Pure function: takes what it needs, returns a velocity. No tree access.
func compute_velocity(body: Node2D, target: Node2D, neighbors: Array, separation_radius: float) -> Vector2:
	var to_target := target.global_position - body.global_position
	var dist := to_target.length()
	var desired := Vector2.ZERO
	if dist > follow_distance:
		desired = to_target.normalized() * minf(speed, (dist - follow_distance) * 4.0)

	var sep := Vector2.ZERO
	for other in neighbors:
		if other == body or not other.is_in_group(neighbor_group):
			continue
		var diff: Vector2 = body.global_position - other.global_position
		var d := diff.length()
		if d >= separation_radius:
			continue
		if d < 0.001:
			diff = Vector2.from_angle(randf() * TAU)
			d = 0.001
		sep += diff.normalized() * (1.0 - d / separation_radius)

	desired *= (1.0 - clampf(sep.length(), 0.0, 1.0))
	return (desired + sep * separation_weight * speed).limit_length(speed * 1.5)
