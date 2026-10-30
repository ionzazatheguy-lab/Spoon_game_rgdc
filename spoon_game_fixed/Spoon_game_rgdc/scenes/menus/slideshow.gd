extends Control
## Exact Undertale-style intro/ending slideshow with your Dialogue System's
## AudioStreamPlayer .ogg typing sound logic built in!

const FONT_PATH := "res://assets/pond/Fraunces-Italic-VariableFont_SOFT,WONK,opsz,wght.ttf"

@export var slides: Array[Texture2D] = []
@export_multiline var captions: PackedStringArray = []
@export_file("*.tscn") var next_scene := "res://scenes/menus/main_menu.tscn"
@export var music_track := ""            # e.g. "ending"; empty = leave the music alone
@export var typing_sound: AudioStream    # <-- Drag your typing .ogg file here!

@export_group("Undertale Look & Colors")
@export var image_box_size := Vector2(640, 340)
@export var caption_width := 640.0
@export var caption_size := 34
@export var background_color := Color.BLACK
@export var text_color := Color.WHITE
@export var use_undertale_sepia := true
@export var sepia_dark := Color(0.14, 0.08, 0.04)
@export var sepia_light := Color(0.96, 0.86, 0.63)
@export var show_white_border := false

@export_group("Timing & Typewriter")
@export var fade_time := 0.55
@export var hold_time := 3.5
@export var chars_per_second := 25.0     # Matches your dialogue system's speed setup
@export var show_skip_hint := true

var _pic_frame: PanelContainer
var _picture: TextureRect
var _caption: Label
var _hint: Label
var _audio_player: AudioStreamPlayer
var _ui_font: Font
var _advance := false
var _skip_all := false
var _finished := false


func _ready() -> void:
	_setup_font()
	var t := UiStyle.make_theme()
	if _ui_font:
		t.default_font = _ui_font
	theme = t

	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if music_track != "":
		AudioManager.play_music(music_track)

	# Create AudioStreamPlayer just like your Dialogue System
	_audio_player = AudioStreamPlayer.new()
	_audio_player.bus = "SFX" if AudioServer.get_bus_index("SFX") != -1 else "Master"
	_audio_player.stream = typing_sound
	if _audio_player.stream is AudioStreamOggVorbis:
		_audio_player.stream.loop = true
	add_child(_audio_player)

	# 1. Pure Black Background
	var bg := ColorRect.new()
	bg.color = background_color
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	# 2. Centered Undertale Column
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 46)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(vbox)

	# 3. Top Picture Box
	var pic_center := CenterContainer.new()
	pic_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(pic_center)

	_pic_frame = PanelContainer.new()
	_pic_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pic_frame.add_theme_stylebox_override("panel", _make_frame_style())
	_pic_frame.modulate.a = 0.0
	pic_center.add_child(_pic_frame)

	_picture = TextureRect.new()
	_picture.custom_minimum_size = image_box_size
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if use_undertale_sepia:
		_picture.material = _make_sepia_shader()
	_pic_frame.add_child(_picture)

	# 4. Bottom Undertale Text Area
	_caption = Label.new()
	_caption.custom_minimum_size = Vector2(caption_width, 170)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.add_theme_font_size_override("font_size", caption_size)
	_caption.add_theme_color_override("font_color", text_color)
	_caption.add_theme_constant_override("line_spacing", 12)
	if _ui_font:
		_caption.add_theme_font_override("font", _ui_font)
	vbox.add_child(_caption)

	# 5. Subtle Skip Hint
	_hint = Label.new()
	_hint.text = "[Z / Click] Next   [Esc] Skip"
	_hint.add_theme_font_size_override("font_size", 18)
	_hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.35))
	if _ui_font:
		_hint.add_theme_font_override("font", _ui_font)
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint.offset_right = -32
	_hint.offset_bottom = -20
	_hint.visible = show_skip_hint
	add_child(_hint)

	_play()


func _setup_font() -> void:
	if not ResourceLoader.exists(FONT_PATH):
		return
	var base_font: FontFile = load(FONT_PATH)
	var uf := FontVariation.new()
	uf.base_font = base_font
	uf.variation_opentype = {"wght": 600, "SOFT": 100, "WONK": 1, "opsz": 36}
	_ui_font = uf


func _make_frame_style() -> StyleBox:
	if show_white_border:
		var flat := StyleBoxFlat.new()
		flat.bg_color = Color.BLACK
		flat.border_color = Color.WHITE
		flat.set_border_width_all(4)
		flat.content_margin_left = 6
		flat.content_margin_right = 6
		flat.content_margin_top = 6
		flat.content_margin_bottom = 6
		return flat
	return StyleBoxEmpty.new()


func _make_sepia_shader() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform vec4 dark_col : source_color = vec4(0.14, 0.08, 0.04, 1.0);
uniform vec4 light_col : source_color = vec4(0.96, 0.86, 0.63, 1.0);

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float lum = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	lum = smoothstep(0.05, 0.95, lum);
	vec3 sepia = mix(dark_col.rgb, light_col.rgb, lum);
	COLOR = vec4(sepia, tex.a * COLOR.a);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("dark_col", sepia_dark)
	mat.set_shader_parameter("light_col", sepia_light)
	return mat


func _unhandled_input(event: InputEvent) -> void:
	if _finished or event.is_echo():
		return
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and event.keycode == KEY_X):
		_skip_all = true
		_advance = true
		AudioManager.skip_lead_in()   # skipped: the menu music starts now instead of after the opening track
	elif (event is InputEventMouseButton and event.pressed) \
			or (event is InputEventKey and event.pressed and not event.echo
				and (event.keycode == KEY_SPACE or event.keycode == KEY_ENTER or event.keycode == KEY_Z)):
		_advance = true


func _play() -> void:
	var count := maxi(slides.size(), captions.size())
	for i in count:
		if _skip_all or not is_inside_tree():
			break

		var tex: Texture2D = slides[i] if i < slides.size() else null
		var text_str: String = captions[i] if i < captions.size() else ""

		_picture.texture = tex
		_pic_frame.visible = (tex != null)
		_caption.text = text_str
		_caption.visible_ratio = 0.0
		_caption.modulate.a = 1.0
		_advance = false

		var tw := create_tween()
		tw.tween_property(_pic_frame, "modulate:a", 1.0, fade_time)

		if not text_str.is_empty():
			await _typewrite_with_ogg(text_str.length() / maxf(chars_per_second, 1.0))
		else:
			await _wait(fade_time, false)

		await _wait(hold_time)

		tw = create_tween().set_parallel(true)
		tw.tween_property(_pic_frame, "modulate:a", 0.0, fade_time)
		tw.tween_property(_caption, "modulate:a", 0.0, fade_time)
		await tw.finished

	if is_inside_tree():
		_finish()


## Uses the exact same visible_ratio + random OGG offset logic as your Dialogue script!
func _typewrite_with_ogg(duration: float) -> void:
	if _audio_player.stream != null:
		var max_offset := maxf(_audio_player.stream.get_length() - duration, 0.0)
		_audio_player.play(randf() * max_offset)

	var elapsed := 0.0
	var total_time := maxf(duration, 0.01)
	while elapsed < total_time and not _advance and not _skip_all:
		if not is_inside_tree():
			_audio_player.stop()
			return
		await get_tree().process_frame
		if not is_inside_tree():
			_audio_player.stop()
			return
		elapsed += get_process_delta_time()
		_caption.visible_ratio = clampf(elapsed / total_time, 0.0, 1.0)

	_caption.visible_ratio = 1.0
	_audio_player.stop()
	if not _skip_all:
		_advance = false


func _wait(seconds: float, interruptible := true) -> void:
	var t := 0.0
	while t < seconds and not (interruptible and _advance):
		if not is_inside_tree():
			return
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
	_audio_player.stop()
	GameFlow.go(next_scene)
