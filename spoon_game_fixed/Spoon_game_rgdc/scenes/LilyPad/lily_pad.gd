extends CharacterBody2D

@export var speed := 120.0          # constant drift speed
@export var pad_radius := 150.0     # bounce off the border by the pad's edge
@export var spin_deg_per_sec := 0.0 # optional slow rotation of the art



@onready var collision_shape: CollisionShape2D = $CollisionShape2D

var _pond: Node = null


func _ready() -> void:
	if collision_shape:
		collision_shape.disabled = true
	add_to_group("lily_pads")
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	velocity = Vector2.from_angle(randf() * TAU) * speed


func _physics_process(delta: float) -> void:
	if _pond == null:
		_pond = get_tree().get_first_node_in_group("pond")

	velocity = velocity.normalized() * speed
	move_and_slide()

	# Bounce off whatever blocked us (the player), so it never gets stuck pushing.
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		velocity = velocity.bounce(hit.get_normal())

	_bounce_off_border()
	rotation += deg_to_rad(spin_deg_per_sec) * delta


## Same reflection rule the sugar cubes use.
func _bounce_off_border() -> void:
	if _pond == null:
		return
	var centre: Vector2 = _pond.border_center()
	var limit: float = _pond.border_world_radius() - pad_radius
	var off := global_position - centre
	if off.length() <= limit:
		return
	var n_out := off.normalized()
	global_position = centre + n_out * limit
	if velocity.dot(n_out) > 0.0:
		velocity = velocity.bounce(-n_out)


func _on_timer_timeout() -> void:
	self.queue_free()
	
func enable_collision() -> void:
	if collision_shape:
		collision_shape.disabled = false
