extends Node


@export var dash: AudioStream = preload("res://assets/sound_efffects/dash.tres")
@export var catch_cube: AudioStream = preload("res://assets/sound_efffects/catch.tres")
@export var feed: AudioStream   # add more banks the same way

func play(stream: AudioStream, volume_db := 0.0) -> void:
	if stream == null:
		return
	var p := AudioStreamPlayer.new()   # a new player each time, so sounds can overlap
	p.stream = stream
	p.volume_db = volume_db
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
