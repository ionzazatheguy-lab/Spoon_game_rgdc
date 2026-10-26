extends Control
## A fading slideshow with optional captions. Used for the intro AND the ending.
##
##   click / Space / Enter  -> next slide      Esc -> skip it all
##
## Fill `slides` (pictures) and/or `captions` (text) in the Inspector. Slide 1
## shows slides[0] + captions[0], and so on. A slide can have a picture only, text
## only, or both. With nothing filled in it jumps straight to `next_scene`.

@export var slides: Array[Texture2D] = []
@export_multiline var captions: PackedStringArray = []
@export_file("*.tscn") var next_scene := "res://scenes/menus/main_menu.tscn"
@export var music_track := ""            # e.g. "ending"; empty = leave the music alone
@export var fade_time := 0.8
@export var hold_time := 4.0             # seconds each slide stays (click to go faster)
@export var caption_size := 64
@export var show_skip_hint := true
@export var background_color := Color.BLACK

var _picture: TextureRect
var _caption: Label
var _hint: Label
var _advance := false     # set by a click while a slide is showing
var _skip_all := false
var _finished := false


func _ready() -> void:
	theme = UiStyle.make_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE   # so clicks reach _unhandled_input below
	if music_track != "":
		AudioManager.play_music(music_track)

	var bg := ColorRect.new()
	bg.color = background_color
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	_picture = TextureRect.new()
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_picture.modulate.a = 0.0
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_picture)

	_caption = Label.new()
	_caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_caption.set_anchor_and_offset(SIDE_LEFT, 0.0, 120.0)
	_caption.set_anchor_and_offset(SIDE_RIGHT, 1.0, -120.0)
	_caption.set_anchor_and_offset(SIDE_TOP, 0.0, 0.0)
	_caption.set_anchor_and_offset(SIDE_BOTTOM, 1.0, -90.0)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.add_theme_font_size_override("font_size", caption_size)
	_caption.modulate.a = 0.0
	add_child(_caption)

	_hint = Label.new()
	_hint.text = "Click to continue   -   Esc to skip"
	_hint.add_theme_font_size_override("font_size", 30)
	_hint.modulate.a = 0.55
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint.offset_right = -40
	_hint.offset_bottom = -24
	_hint.visible = show_skip_hint
	add_child(_hint)

	_play()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_skip_all = true
		_advance = true
	elif (event is InputEventMouseButton and event.pressed) \
			or (event is InputEventKey and event.pressed and not event.echo
				and (event.keycode == KEY_SPACE or event.keycode == KEY_ENTER)):
		_advance = true


func _play() -> void:
	var count := maxi(slides.size(), captions.size())
	for i in count:
		if _skip_all or not is_inside_tree():
			break
		_picture.texture = slides[i] if i < slides.size() else null
		_caption.text = captions[i] if i < captions.size() else ""
		_advance = false

		var tw := create_tween().set_parallel(true)
		tw.tween_property(_picture, "modulate:a", 1.0, fade_time)
		tw.tween_property(_caption, "modulate:a", 1.0, fade_time)
		await _wait(fade_time, false)   # a click during the fade-in still counts: it skips the hold

		await _wait(hold_time)

		tw = create_tween().set_parallel(true)
		tw.tween_property(_picture, "modulate:a", 0.0, fade_time * 0.6)
		tw.tween_property(_caption, "modulate:a", 0.0, fade_time * 0.6)
		await tw.finished
	if is_inside_tree():
		_finish()


## Waits `seconds`, or until the player clicks / skips.
func _wait(seconds: float, interruptible := true) -> void:
	var t := 0.0
	while t < seconds and not (interruptible and _advance):
		if not is_inside_tree():
			return   # the scene was left while we were waiting
		await get_tree().process_frame
		if not is_inside_tree():
			return
		t += get_process_delta_time()
	if interruptible:
		_advance = _skip_all


func _finish() -> void:
	if _finished:
		return
	_finished = true
	GameFlow.go(next_scene)
