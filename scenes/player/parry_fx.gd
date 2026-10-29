extends Node
## The "juice" for a successful parry: camera punch-in, a brief freeze, slow motion, then back to normal.
##
## Everything here runs on the REAL clock (Time.get_ticks_msec), not on game time, because the
## effect itself changes Engine.time_scale. Created and started by player.gd (do_backflip()).
##
## Timeline (seconds, real time):
##   0 .. hitstop                       game completely frozen, camera snaps in
##   hitstop .. +slow_time              slow motion, camera stays zoomed in
##   .. +release_time                   time speeds back up to normal while the camera zooms out
##
## Safe by design: if the pause menu opens, the scene changes or this node is freed, time and the
## camera are put back to normal.

var hitstop := 0.09          # freeze length
var slow_scale := 0.2        # game speed during the slow motion (1 = normal)
var slow_time := 0.45        # how long the slow motion lasts
var release_time := 0.3      # how long it takes to ease back to normal speed
var zoom_in_factor := 1.55   # camera zoom is multiplied by this at full punch-in
var zoom_in_time := 0.07     # how fast the camera punches in
var follow_amount := 0.5     # 0 = zoom to the screen centre, 1 = zoom right onto the spoon

var _running := false
var _start_ms := 0
var _camera: Camera2D
var _focus: Node2D
var _zoom_0 := Vector2.ONE
var _pos_0 := Vector2.ZERO
var _pos_was_smoothed := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # keep running while the tree is paused so we can clean up


func is_running() -> bool:
	return _running


## Starts the effect. `focus` is what the camera slides toward (the spoon).
func start(focus: Node2D) -> void:
	var cam := get_viewport().get_camera_2d()
	if _running:
		# Parried again during the effect: just restart the timeline, the camera's rest pose is already saved.
		_start_ms = Time.get_ticks_msec()
		_focus = focus
		return
	_camera = cam
	_focus = focus
	if _camera != null:
		_zoom_0 = _camera.zoom
		_pos_0 = _camera.global_position
		_pos_was_smoothed = _camera.position_smoothing_enabled
		_camera.position_smoothing_enabled = false   # we move the camera ourselves
	_start_ms = Time.get_ticks_msec()
	_running = true
	_apply(0.0)


func _process(_delta: float) -> void:
	if not _running:
		return
	if get_tree().paused:
		stop()   # pause menu opened: never leave the game in slow motion behind it
		return
	var t := (Time.get_ticks_msec() - _start_ms) / 1000.0
	if t >= hitstop + slow_time + maxf(release_time, 0.01):
		stop()
		return
	_apply(t)


## time = seconds since the effect began
func _apply(t: float) -> void:
	var t_slow_start := hitstop
	var t_release_start := hitstop + slow_time

	# --- game speed
	var scale_now := 1.0
	if t < t_slow_start:
		scale_now = 0.0
	elif t < t_release_start:
		scale_now = slow_scale
	else:
		var k := clampf((t - t_release_start) / maxf(release_time, 0.01), 0.0, 1.0)
		scale_now = lerpf(slow_scale, 1.0, k * k)   # eases out of the slow motion
	Engine.time_scale = scale_now

	# --- camera: punch in fast, hold, then ease back out while time speeds up
	var z := 1.0
	if t < zoom_in_time:
		var a := clampf(t / maxf(zoom_in_time, 0.001), 0.0, 1.0)
		z = 1.0 - pow(1.0 - a, 3.0)   # ease out: a sharp punch
	elif t >= t_release_start:
		var k2 := clampf((t - t_release_start) / maxf(release_time, 0.01), 0.0, 1.0)
		z = 1.0 - k2 * k2 * (3.0 - 2.0 * k2)   # smoothstep back to 0
	if _camera != null and is_instance_valid(_camera):
		_camera.zoom = _zoom_0 * lerpf(1.0, zoom_in_factor, z)
		if _focus != null and is_instance_valid(_focus):
			_camera.global_position = _pos_0.lerp(_focus.global_position, follow_amount * z)


## Puts speed and camera back exactly how they were.
func stop() -> void:
	if not _running:
		return
	_running = false
	Engine.time_scale = 1.0
	if _camera != null and is_instance_valid(_camera):
		_camera.zoom = _zoom_0
		_camera.global_position = _pos_0
		_camera.position_smoothing_enabled = _pos_was_smoothed
	_camera = null
	_focus = null


func _exit_tree() -> void:
	stop()
