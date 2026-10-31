extends Node
## The game's start -> play -> end flow, with a fade between every scene.
##
##   intro slideshow -> main menu -> game -> (end_game) ending slideshow -> credits -> main menu
##
## Call these from anywhere:
##   GameFlow.new_game()   GameFlow.continue_game()   GameFlow.to_menu()
##   GameFlow.end_game()   GameFlow.quit()

const INTRO := "res://scenes/menus/intro_slideshow.tscn"
const MENU := "res://scenes/menus/main_menu.tscn"
const GAME := "res://scenes/pond/game_scene.tscn"
const ENDING := "res://scenes/menus/ending_slideshow.tscn"
const CREDITS := "res://scenes/menus/credits.tscn"

@export var fade_time := 0.35

var _fade: ColorRect
var _busy := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var layer := CanvasLayer.new()
	layer.layer = 128   # above everything, including the pause menu
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.modulate.a = 0.0
	layer.add_child(_fade)


## True while a scene change (fade out -> switch -> fade in) is running.
## Anything that wants to leave a scene should check this first: go() ignores
## calls made while busy, so a "skip" pressed mid-fade would otherwise be lost.
func is_busy() -> bool:
	return _busy


## Fades to black, switches scene, fades back in.
func go(path: String) -> void:
	if _busy:
		return
	_busy = true
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP   # no clicks while fading
	var tw := create_tween()
	tw.tween_property(_fade, "modulate:a", 1.0, fade_time)
	await tw.finished
	get_tree().paused = false
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame
	tw = create_tween()
	tw.tween_property(_fade, "modulate:a", 0.0, fade_time)
	await tw.finished
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false


func new_game() -> void:
	UpgradeManager.delete_save()
	UpgradeManager.reset_progress()
	AudioManager.fade_out_music()
	go(GAME)


func continue_game() -> void:
	AudioManager.fade_out_music()
	go(GAME)   # game_scene.gd loads the save by itself


func to_menu() -> void:
	go(MENU)


func end_game() -> void:
	# The ending plays once per run. After it, "Continue" returns to the game with everything kept,
	# so finishing never locks the save and the player can keep going (e.g. the Advanced tab).
	if UpgradeManager.ending_seen:
		return
	UpgradeManager.ending_seen = true
	UpgradeManager.save_game()   # keep everything earned, marked as finished
	while _busy:                 # a scene fade may still be running: wait for it instead of losing the ending
		await get_tree().process_frame
	go(ENDING)

func show_credits() -> void:
	go(CREDITS)


func quit() -> void:
	if OS.has_feature("web"):
		to_menu()   # a browser tab can't be closed from inside the game
	else:
		get_tree().quit()
