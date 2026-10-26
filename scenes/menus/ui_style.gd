class_name UiStyle
extends RefCounted
## One look for every menu (main menu, pause, settings, credits), built in code so
## it needs no art. To restyle everything: change the colours/sizes below, or
## drop a font at FONT_PATH. Sizes are for the 1920x1080 game window.

const FONT_PATH := "res://assets/fonts/menu_font.ttf"   # optional; used if it exists

const ACCENT := Color(0.89, 0.26, 0.66)         # the pink from your boot splash
const ACCENT_LIGHT := Color(1.0, 0.55, 0.82)
const PANEL := Color(0.07, 0.08, 0.1, 0.82)
const TEXT := Color(1, 1, 1)

const FONT_SIZE := 52
const TITLE_SIZE := 120


static func make_theme() -> Theme:
	var t := Theme.new()
	if ResourceLoader.exists(FONT_PATH):
		t.default_font = load(FONT_PATH)
	t.default_font_size = FONT_SIZE

	# Buttons
	t.set_stylebox("normal", "Button", _box(Color(0.1, 0.1, 0.13, 0.85), ACCENT, 5))
	t.set_stylebox("hover", "Button", _box(ACCENT.darkened(0.15), ACCENT_LIGHT, 5))
	t.set_stylebox("pressed", "Button", _box(ACCENT.darkened(0.4), ACCENT_LIGHT, 5))
	t.set_stylebox("focus", "Button", _box(Color(0, 0, 0, 0), Color.WHITE, 5))
	t.set_stylebox("disabled", "Button", _box(Color(0.1, 0.1, 0.13, 0.5), Color(0.5, 0.5, 0.5, 0.5), 5))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(c, "Button", TEXT)
	t.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.4))
	t.set_font_size("font_size", "Button", FONT_SIZE)

	# Labels
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_outline_color", "Label", Color.BLACK)
	t.set_constant("outline_size", "Label", 10)
	t.set_font_size("font_size", "Label", FONT_SIZE)

	# Panels
	var panel := _box(PANEL, ACCENT, 6)
	for side in ["left", "right"]:
		panel.set("content_margin_" + side, 70.0)
	for side in ["top", "bottom"]:
		panel.set("content_margin_" + side, 50.0)
	panel.set_corner_radius_all(32)
	t.set_stylebox("panel", "PanelContainer", panel)

	# Sliders (a chunky bar and a round handle, no art needed)
	var bar := StyleBoxFlat.new()
	bar.bg_color = Color(1, 1, 1, 0.2)
	bar.set_corner_radius_all(10)
	bar.content_margin_top = 10
	bar.content_margin_bottom = 10
	var fill := StyleBoxFlat.new()
	fill.bg_color = ACCENT
	fill.set_corner_radius_all(10)
	fill.content_margin_top = 10
	fill.content_margin_bottom = 10
	t.set_stylebox("slider", "HSlider", bar)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	t.set_icon("grabber", "HSlider", _dot(Color.WHITE))
	t.set_icon("grabber_highlight", "HSlider", _dot(ACCENT_LIGHT))
	t.set_icon("grabber_disabled", "HSlider", _dot(Color(0.6, 0.6, 0.6)))
	return t


static func _box(bg: Color, border: Color, border_w: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(22)
	s.content_margin_left = 48
	s.content_margin_right = 48
	s.content_margin_top = 14
	s.content_margin_bottom = 14
	return s


static func _dot(color: Color) -> Texture2D:
	var g := Gradient.new()
	g.colors = PackedColorArray([color, color, Color(color, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.92, 1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 56
	tex.height = 56
	return tex


## Hover / click sounds for a button. Silent until you add ui_hover / ui_click files.
static func wire(btn: BaseButton) -> void:
	btn.mouse_entered.connect(func(): AudioManager.play("ui_hover"))
	btn.focus_entered.connect(func(): AudioManager.play("ui_hover"))
	btn.pressed.connect(func(): AudioManager.play("ui_click"))


static func button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(620, 100)
	if on_press.is_valid():
		b.pressed.connect(on_press)
	wire(b)
	return b


## First press changes the text, second press (within 3 s) does the action.
## For things that throw progress away.
static func two_step(btn: Button, confirm_text: String, action: Callable) -> void:
	var original := btn.text
	var armed := [false]
	btn.pressed.connect(func():
		if armed[0]:
			armed[0] = false
			btn.text = original
			action.call()
			return
		armed[0] = true
		btn.text = confirm_text
		await btn.get_tree().create_timer(3.0, true).timeout
		if armed[0]:
			armed[0] = false
			btn.text = original)


static func title(text: String, size := TITLE_SIZE) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(1, 0.93, 0.5))
	l.add_theme_constant_override("outline_size", 20)
	return l
