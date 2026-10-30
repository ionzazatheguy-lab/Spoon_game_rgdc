class_name SettingsPanel
extends Control
## Slick Settings Panel: Automatically stretches your hand-drawn 9-slice PNG
## border (`panel_texture`) around volume sliders and toggle buttons.

signal closed

const FONT_PATH := "res://assets/pond/Fraunces-Italic-VariableFont_SOFT,WONK,opsz,wght.ttf"

@export_group("Custom Hand-Drawn UI Borders (9-Slice PNGs)")
@export var panel_texture: Texture2D
@export var frame_slice := 48
@export var frame_padding := Vector2(48, 42)
@export var tile_edges := false
@export var button_texture: Texture2D
@export var button_slice := 18

@export_group("Typography & Colors")
@export var title_font_size := 40
@export var button_font_size := 20
@export var accent_color := Color(0.55, 0.85, 0.65)

var _panel: PanelContainer
var _master: HSlider
var _music: HSlider
var _sfx: HSlider
var _mute: Button
var _fullscreen: Button
var _back_btn: Button
var _percent := {}
var _title_font: Font
var _ui_font: Font


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_fonts()

	var t := UiStyle.make_theme()
	if _ui_font:
		t.default_font = _ui_font
	theme = t
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(640, 0)
	_panel.add_theme_stylebox_override("panel", _make_panel_style())
	center.add_child(_panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	_panel.add_child(box)

	var title_lbl := UiStyle.title("Settings", title_font_size)
	title_lbl.add_theme_font_size_override("font_size", title_font_size)
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_color_override("font_color", Color(0.96, 0.99, 0.94))
	if _title_font:
		title_lbl.add_theme_font_override("font", _title_font)
	box.add_child(title_lbl)

	var divider := ColorRect.new()
	divider.custom_minimum_size.y = 2
	divider.color = Color(accent_color.r, accent_color.g, accent_color.b, 0.22)
	box.add_child(divider)

	_master = _slider_row(box, "Master Volume", SettingsManager.master, SettingsManager.set_master)
	_music = _slider_row(box, "Music", SettingsManager.music, SettingsManager.set_music)
	_sfx = _slider_row(box, "Sound Effects", SettingsManager.sfx, SettingsManager.set_sfx)
	_sfx.drag_ended.connect(func(_changed): AudioManager.play("ui_click"))

	var spacer := Control.new()
	spacer.custom_minimum_size.y = 4
	box.add_child(spacer)

	var toggles_row := HBoxContainer.new()
	toggles_row.add_theme_constant_override("separation", 14)
	toggles_row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(toggles_row)

	_mute = _make_toggle_button(SettingsManager.muted, func(on: bool):
		SettingsManager.set_muted(on)
		_refresh_toggles())
	toggles_row.add_child(_mute)

	if not OS.has_feature("web"):
		_fullscreen = _make_toggle_button(SettingsManager.fullscreen, func(on: bool):
			SettingsManager.set_fullscreen(on)
			_refresh_toggles())
		toggles_row.add_child(_fullscreen)

	_back_btn = _make_action_button("Back", func(): closed.emit(), true)
	_back_btn.name = "BackButton"
	box.add_child(_back_btn)

	_refresh_toggles()
	visibility_changed.connect(func():
		if visible:
			_sync()
			_back_btn.grab_focus())


## Called automatically by TitleScreen or PauseMenu to pass their custom PNG border in.
func apply_custom_frame(p_tex: Texture2D, p_slice: int, p_pad: Vector2, p_tile: bool, b_tex: Texture2D, b_slice: int) -> void:
	if p_tex != null:
		panel_texture = p_tex
		frame_slice = p_slice
		frame_padding = p_pad
		tile_edges = p_tile
		if is_instance_valid(_panel):
			_panel.add_theme_stylebox_override("panel", _make_panel_style())
	if b_tex != null:
		button_texture = b_tex
		button_slice = b_slice
		if is_instance_valid(_mute):
			_style_pill_button(_mute, false)
		if is_instance_valid(_fullscreen):
			_style_pill_button(_fullscreen, false)
		if is_instance_valid(_back_btn):
			_style_pill_button(_back_btn, true)


func _setup_fonts() -> void:
	if not ResourceLoader.exists(FONT_PATH):
		return
	var base_font: FontFile = load(FONT_PATH)

	var tf := FontVariation.new()
	tf.base_font = base_font
	tf.variation_opentype = {"wght": 700, "SOFT": 100, "WONK": 1, "opsz": 72}
	_title_font = tf

	var uf := FontVariation.new()
	uf.base_font = base_font
	uf.variation_opentype = {"wght": 550, "SOFT": 100, "WONK": 1, "opsz": 24}
	_ui_font = uf


func _make_panel_style() -> StyleBox:
	if panel_texture != null:
		var sb := StyleBoxTexture.new()
		sb.texture = panel_texture
		sb.texture_margin_left = frame_slice
		sb.texture_margin_right = frame_slice
		sb.texture_margin_top = frame_slice
		sb.texture_margin_bottom = frame_slice
		sb.content_margin_left = frame_padding.x
		sb.content_margin_right = frame_padding.x
		sb.content_margin_top = frame_padding.y
		sb.content_margin_bottom = frame_padding.y
		var mode := StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT if tile_edges else StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		sb.axis_stretch_horizontal = mode
		sb.axis_stretch_vertical = mode
		return sb

	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.07, 0.13, 0.11, 0.90)
	card_style.border_color = Color(accent_color.r, accent_color.g, accent_color.b, 0.35)
	card_style.set_border_width_all(2)
	card_style.border_width_top = 5
	card_style.set_corner_radius_all(22)
	card_style.content_margin_left = frame_padding.x
	card_style.content_margin_right = frame_padding.x
	card_style.content_margin_top = frame_padding.y
	card_style.content_margin_bottom = frame_padding.y
	card_style.shadow_color = Color(0, 0, 0, 0.45)
	card_style.shadow_size = 28
	card_style.shadow_offset = Vector2(0, 12)
	return card_style


func _slider_row(parent: Control, label: String, value: float, setter: Callable) -> HSlider:
	var row_panel := PanelContainer.new()
	var row_style := StyleBoxFlat.new()
	row_style.bg_color = Color(1, 1, 1, 0.04)
	row_style.set_corner_radius_all(12)
	row_style.content_margin_left = 18
	row_style.content_margin_right = 18
	row_style.content_margin_top = 10
	row_style.content_margin_bottom = 10
	row_panel.add_theme_stylebox_override("panel", row_style)
	parent.add_child(row_panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	row_panel.add_child(row)

	var name_label := Label.new()
	name_label.text = label
	name_label.custom_minimum_size.x = 175
	name_label.add_theme_font_size_override("font_size", 20)
	name_label.add_theme_color_override("font_color", Color(0.92, 0.96, 0.93))
	if _ui_font:
		name_label.add_theme_font_override("font", _ui_font)
	row.add_child(name_label)

	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = value
	s.custom_minimum_size = Vector2(240, 32)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.03, 0.07, 0.06, 0.9)
	track.set_corner_radius_all(6)
	track.content_margin_top = 6
	track.content_margin_bottom = 6

	var fill := StyleBoxFlat.new()
	fill.bg_color = accent_color
	fill.set_corner_radius_all(6)

	var fill_hover := fill.duplicate() as StyleBoxFlat
	fill_hover.bg_color = accent_color.lightened(0.18)

	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill_hover)
	row.add_child(s)

	var pct := Label.new()
	pct.custom_minimum_size.x = 68
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pct.add_theme_font_size_override("font_size", 20)
	pct.add_theme_color_override("font_color", accent_color)
	if _ui_font:
		pct.add_theme_font_override("font", _ui_font)
	pct.text = "%d%%" % roundi(value * 100.0)
	row.add_child(pct)

	_percent[s] = pct
	s.value_changed.connect(func(v: float):
		setter.call(v)
		pct.text = "%d%%" % roundi(v * 100.0))
	return s


func _make_toggle_button(initial_state: bool, on_toggle: Callable) -> Button:
	var btn := Button.new()
	btn.toggle_mode = true
	btn.button_pressed = initial_state
	btn.custom_minimum_size = Vector2(250, 48)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", button_font_size)
	if _ui_font:
		btn.add_theme_font_override("font", _ui_font)
	btn.toggled.connect(on_toggle)
	UiStyle.wire(btn)
	_style_pill_button(btn, false)
	return btn


func _make_action_button(label: String, callback: Callable, is_primary: bool) -> Button:
	var btn := UiStyle.button(label, callback)
	btn.custom_minimum_size = Vector2(0, 50)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", button_font_size)
	if _ui_font:
		btn.add_theme_font_override("font", _ui_font)
	_style_pill_button(btn, is_primary)
	return btn


func _style_pill_button(btn: Button, is_primary: bool) -> void:
	if button_texture != null:
		var normal_tex := StyleBoxTexture.new()
		normal_tex.texture = button_texture
		normal_tex.texture_margin_left = button_slice
		normal_tex.texture_margin_right = button_slice
		normal_tex.texture_margin_top = button_slice
		normal_tex.texture_margin_bottom = button_slice
		normal_tex.content_margin_left = 20
		normal_tex.content_margin_right = 20
		normal_tex.modulate_color = accent_color if is_primary else Color(0.85, 0.92, 0.88, 0.9)

		var hover_tex := normal_tex.duplicate() as StyleBoxTexture
		hover_tex.modulate_color = Color.WHITE

		var pressed_tex := normal_tex.duplicate() as StyleBoxTexture
		pressed_tex.modulate_color = accent_color.darkened(0.2)

		btn.add_theme_stylebox_override("normal", normal_tex)
		btn.add_theme_stylebox_override("hover", hover_tex)
		btn.add_theme_stylebox_override("focus", hover_tex)
		btn.add_theme_stylebox_override("pressed", pressed_tex)
		btn.add_theme_stylebox_override("hover_pressed", hover_tex)
	else:
		var normal := StyleBoxFlat.new()
		normal.bg_color = accent_color if is_primary else Color(1, 1, 1, 0.07)
		normal.set_corner_radius_all(12)
		normal.content_margin_left = 20
		normal.content_margin_right = 20
		if not is_primary:
			normal.border_width_left = 3
			normal.border_width_right = 3
			normal.border_color = Color(accent_color.r, accent_color.g, accent_color.b, 0.4)

		var hover := normal.duplicate() as StyleBoxFlat
		hover.bg_color = accent_color.lightened(0.18) if is_primary else Color(accent_color.r, accent_color.g, accent_color.b, 0.22)
		hover.border_width_left = 5
		hover.border_width_right = 5
		hover.border_color = Color.WHITE if is_primary else accent_color

		var pressed := hover.duplicate() as StyleBoxFlat
		pressed.bg_color = accent_color.darkened(0.15) if is_primary else Color(accent_color.r, accent_color.g, accent_color.b, 0.30)

		btn.add_theme_stylebox_override("normal", normal)
		btn.add_theme_stylebox_override("hover", hover)
		btn.add_theme_stylebox_override("focus", hover)
		btn.add_theme_stylebox_override("pressed", pressed)
		btn.add_theme_stylebox_override("hover_pressed", hover)

		var text_col := Color(0.06, 0.14, 0.10) if is_primary else Color(0.92, 0.96, 0.93)
		btn.add_theme_color_override("font_color", text_col)
		btn.add_theme_color_override("font_hover_color", Color(0.04, 0.10, 0.07) if is_primary else Color.WHITE)
		btn.add_theme_color_override("font_focus_color", Color(0.04, 0.10, 0.07) if is_primary else Color.WHITE)
		btn.add_theme_color_override("font_pressed_color", Color(0.04, 0.10, 0.07) if is_primary else Color.WHITE)

	if not btn.has_meta("hover_wired"):
		btn.set_meta("hover_wired", true)
		btn.mouse_entered.connect(func(): _tween_button_hover(btn, true))
		btn.mouse_exited.connect(func(): _tween_button_hover(btn, false))
		btn.focus_entered.connect(func(): _tween_button_hover(btn, true))
		btn.focus_exited.connect(func(): _tween_button_hover(btn, false))


func _tween_button_hover(btn: Button, active: bool) -> void:
	btn.pivot_offset = btn.size * 0.5
	var t := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(btn, "scale", Vector2(1.02, 1.02) if active else Vector2.ONE, 0.15)


func _refresh_toggles() -> void:
	_mute.text = "Sound: OFF" if _mute.button_pressed else "Sound: ON"
	if _fullscreen:
		_fullscreen.text = "Fullscreen: ON" if _fullscreen.button_pressed else "Fullscreen: OFF"


func _sync() -> void:
	_master.set_value_no_signal(SettingsManager.master)
	_music.set_value_no_signal(SettingsManager.music)
	_sfx.set_value_no_signal(SettingsManager.sfx)
	for s in _percent:
		_percent[s].text = "%d%%" % roundi(s.value * 100.0)
	_mute.set_pressed_no_signal(SettingsManager.muted)
	if _fullscreen:
		_fullscreen.set_pressed_no_signal(SettingsManager.fullscreen)
	_refresh_toggles()
