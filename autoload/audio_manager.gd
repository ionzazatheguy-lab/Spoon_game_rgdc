extends Node
## Plays sound effects (with random variations) and music.
##
##   AudioManager.play("dash")              # random variation, random pitch
##   AudioManager.play_music("game")        # fades the old track out, the new one in
##   AudioManager.fade_out_music()
##
## To add a sound: add one line to _define_sounds() below and drop the files in
## the folder it points at. Files that don't exist yet are skipped silently, so
## you can wire a sound up first and add the art/audio later.

const MASTER_BUS := "Master"
const MUSIC_BUS := "Music"
const SFX_BUS := "SFX"

const SFX_DIR := "res://assets/audio/sfx/"
const MUSIC_DIR := "res://assets/audio/music/"

@export var pool_size := 16
@export var music_fade_time := 1.0

var _sfx := {}                 # name -> {streams, pitch, volume_db, cooldown_ms}
var _music := {}               # name -> {stream, volume_db}
var _last_variant := {}
var _last_played_ms := {}
var _players: Array[AudioStreamPlayer] = []
var _next_player := 0
var _music_player: AudioStreamPlayer
var _music_tween: Tween
var _music_name := ""
var _muffle: AudioEffectLowPassFilter


## ---------------------------------------------------------------- YOUR SOUNDS
func _define_sounds() -> void:
	# name, [files], pitch variation (0.08 = +-8%), volume_db
	#
	# Variations: list several files and one is picked at random each time
	# (never the same one twice in a row). _numbered("dash", 3) is shorthand for
	# dash_1.wav, dash_2.wav, dash_3.wav in the SFX folder.
	_add_sfx("dash",     _numbered("dash", 3),     0.06)
	_add_sfx("catch",    _numbered("catch", 3),    0.10)
	_add_sfx("swing",    _numbered("swing", 3),    0.08)
	_add_sfx("feed",     _numbered("feed", 3),     0.06)
	_add_sfx("upgrade",  _numbered("upgrade", 1),  0.0)
	_add_sfx("ui_hover", _numbered("ui_hover", 1), 0.04, -8.0)
	_add_sfx("ui_click", _numbered("ui_click", 2), 0.04)
	# the pond's dialogue blip you already have:
	_add_sfx("dialogue", ["res://assets/sound_efffects/Dialogue.wav"], 0.0)

	# name, file, volume_db
	_add_music("menu", MUSIC_DIR + "menu.ogg")
	_add_music("game", MUSIC_DIR + "game.ogg")
	_add_music("ending", MUSIC_DIR + "ending.ogg")
## ---------------------------------------------------------------------------


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS    # keep working while the game is paused
	ensure_buses()
	_define_sounds()
	for i in pool_size:
		var p := AudioStreamPlayer.new()
		p.bus = SFX_BUS
		add_child(p)
		_players.append(p)
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = MUSIC_BUS
	add_child(_music_player)


## Makes sure the Music and SFX buses exist (so it works even if the project's
## bus layout file is missing) and adds the "muffled while paused" filter.
func ensure_buses() -> void:
	for b in [MUSIC_BUS, SFX_BUS]:
		if AudioServer.get_bus_index(b) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, b)
			AudioServer.set_bus_send(idx, MASTER_BUS)
	if _muffle == null:
		var m := AudioServer.get_bus_index(MUSIC_BUS)
		for i in AudioServer.get_bus_effect_count(m):
			if AudioServer.get_bus_effect(m, i) is AudioEffectLowPassFilter:
				_muffle = AudioServer.get_bus_effect(m, i)
		if _muffle == null:
			_muffle = AudioEffectLowPassFilter.new()
			_muffle.cutoff_hz = 20500.0
			AudioServer.add_bus_effect(m, _muffle)


# -------------------------------------------------------------------- sfx

## Plays a sound effect by name. Returns the player (or null if it's unknown/silent).
func play(sfx_name: String, volume_db := 0.0, start_pos := 0.0) -> AudioStreamPlayer:
	var data: Dictionary = _sfx.get(sfx_name, {})
	var streams: Array = data.get("streams", [])
	if streams.is_empty():
		return null   # no files for this sound (yet)

	var now := Time.get_ticks_msec()
	if now - _last_played_ms.get(sfx_name, -10000) < data.cooldown_ms:
		return null   # stops 5 catches in one frame turning into a wall of noise
	_last_played_ms[sfx_name] = now

	var i := randi() % streams.size()
	if streams.size() > 1 and _last_variant.get(sfx_name, -1) == i:
		i = (i + 1) % streams.size()
	_last_variant[sfx_name] = i

	var p := _free_player()
	p.stream = streams[i]
	var pv: float = data.pitch
	p.pitch_scale = 1.0 + randf_range(-pv, pv)
	p.volume_db = data.volume_db + volume_db
	p.play(start_pos)
	return p


func stop_sfx(sfx_name: String) -> void:
	var data: Dictionary = _sfx.get(sfx_name, {})
	for p in _players:
		if p.playing and p.stream in data.get("streams", []):
			p.stop()


func has_sfx(sfx_name: String) -> bool:
	return not _sfx.get(sfx_name, {}).get("streams", []).is_empty()


func _free_player() -> AudioStreamPlayer:
	for k in _players.size():
		var p := _players[(_next_player + k) % _players.size()]
		if not p.playing:
			_next_player = (_next_player + k + 1) % _players.size()
			return p
	var stolen := _players[_next_player]   # all busy: reuse the oldest
	_next_player = (_next_player + 1) % _players.size()
	return stolen


func _add_sfx(sfx_name: String, files: Array, pitch := 0.0, volume_db := 0.0, cooldown_ms := 40) -> void:
	var streams: Array = []
	for f in files:
		if ResourceLoader.exists(f):
			streams.append(load(f))
	_sfx[sfx_name] = {"streams": streams, "pitch": pitch, "volume_db": volume_db, "cooldown_ms": cooldown_ms}


func _numbered(base: String, count: int, ext := "wav") -> Array:
	var out: Array = []
	for n in range(1, count + 1):
		out.append("%s%s_%d.%s" % [SFX_DIR, base, n, ext])
	return out


# ------------------------------------------------------------------ music

func _add_music(track_name: String, file: String, volume_db := 0.0) -> void:
	if ResourceLoader.exists(file):
		_music[track_name] = {"stream": load(file), "volume_db": volume_db}


## Fades out whatever is playing and fades the named track in. Does nothing if
## that track is already playing.
func play_music(track_name: String) -> void:
	if track_name == _music_name and _music_player.playing:
		return
	_music_name = track_name
	if _music_tween:
		_music_tween.kill()
	var track: Dictionary = _music.get(track_name, {})
	if track.is_empty():
		fade_out_music()
		return
	_music_tween = create_tween()
	if _music_player.playing:
		_music_tween.tween_property(_music_player, "volume_db", -60.0, music_fade_time * 0.5)
	_music_tween.tween_callback(func():
		_music_player.stream = track.stream
		_music_player.volume_db = -60.0
		_music_player.play())
	_music_tween.tween_property(_music_player, "volume_db", track.volume_db, music_fade_time)


func fade_out_music() -> void:
	_music_name = ""
	if _music_tween:
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.tween_property(_music_player, "volume_db", -60.0, music_fade_time)
	_music_tween.tween_callback(_music_player.stop)


func stop_music() -> void:
	_music_name = ""
	if _music_tween:
		_music_tween.kill()
	_music_player.stop()


## Dulls the music (used by the pause menu).
func set_muffled(on: bool) -> void:
	if _muffle == null:
		return
	var tw := create_tween()
	tw.tween_property(_muffle, "cutoff_hz", 900.0 if on else 20500.0, 0.25)
