extends Node
## Volume / display settings. Saved to user://settings.cfg (works in the web build too).
## The settings menu talks to this; nothing else needs to.

signal changed

const PATH := "user://settings.cfg"

var master := 0.8       # 0..1
var music := 0.8
var sfx := 1.0
var muted := false
var fullscreen := false

var _save_timer: Timer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	AudioManager.ensure_buses()
	_save_timer = Timer.new()
	_save_timer.one_shot = true
	_save_timer.wait_time = 0.4   # dragging a slider shouldn't write the file 60 times a second
	_save_timer.timeout.connect(save)
	add_child(_save_timer)
	load_settings()
	apply()


func set_master(v: float) -> void:
	master = clampf(v, 0.0, 1.0)
	_changed()

func set_music(v: float) -> void:
	music = clampf(v, 0.0, 1.0)
	_changed()

func set_sfx(v: float) -> void:
	sfx = clampf(v, 0.0, 1.0)
	_changed()

func set_muted(v: bool) -> void:
	muted = v
	_changed()

func set_fullscreen(v: bool) -> void:
	fullscreen = v
	_changed()


func _changed() -> void:
	apply()
	changed.emit()
	_save_timer.start()


func apply() -> void:
	_set_bus(AudioManager.MASTER_BUS, master)
	_set_bus(AudioManager.MUSIC_BUS, music)
	_set_bus(AudioManager.SFX_BUS, sfx)
	AudioServer.set_bus_mute(AudioServer.get_bus_index(AudioManager.MASTER_BUS), muted)
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)


func _set_bus(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.0001)))
	AudioServer.set_bus_mute(idx, linear <= 0.001)


func save() -> void:
	var c := ConfigFile.new()
	c.set_value("audio", "master", master)
	c.set_value("audio", "music", music)
	c.set_value("audio", "sfx", sfx)
	c.set_value("audio", "muted", muted)
	c.set_value("display", "fullscreen", fullscreen)
	c.save(PATH)


func load_settings() -> void:
	var c := ConfigFile.new()
	if c.load(PATH) != OK:
		return
	master = c.get_value("audio", "master", master)
	music = c.get_value("audio", "music", music)
	sfx = c.get_value("audio", "sfx", sfx)
	muted = c.get_value("audio", "muted", muted)
	fullscreen = c.get_value("display", "fullscreen", fullscreen)
