class_name PauseMenu
extends CanvasLayer
## Esc pauses: the game blurs behind a sleek pond-glass card with
## Resume / Settings / Main Menu / Quit and Fraunces typography.

signal pause_changed(is_paused: bool)

const FONT_PATH := "res://assets/pond/Fraunces-Italic-VariableFont_SOFT,WONK,opsz,wght.ttf"

@export var open_time := 0.28
@export var blur_strength := 2.5
@export var tint_strength := 0.25
@export var desaturate_to := 0.35
@export var accent_color := Color(0.55, 0.85, 0.65)

var is_open := false
var _we_paused := false
var _amount := 0.0
var _tween: Tween
var _root: Control
var _blur: ColorRect
var _menu: CenterContainer
var _card: PanelContainer
var _settings: SettingsPanel
var _resume_btn: Button
var _settings_btn: Button
var _title_font: Font
var _ui_font: Font


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_fonts()

	var root := Control.new()
	_root = root
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var t := UiStyle.make_theme()
	if _ui_font:
		t.default_font = _ui_font
	root.theme = t
	add_child(root)

	_blur = ColorRect.new()
	_blur.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_blur.material = ShaderMaterial.new()
	_blur.material.shader = load("res://scenes/menus/blur.gdshader")
	root.add_child(_blur)

	_menu = CenterContainer.new()
	_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(_menu)

	# Sleek glass card matching the Title Screen
	_card = PanelContainer.new()
	_card.custom_minimum_size = Vector2(420, 0)
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.07, 0.13, 0.11, 0.88)
	card_style.border_color = Color(accent_color.r, accent_color.g, accent_color.b, 0.35)
	card_style.set_border_width_all(2)
	card_style.border_width_top = 5
	card_style.set_corner_radius_all(22)
	card_style.content_margin_left = 44
	card_style.content_margin_right = 44
	card_style.content_margin_top = 42
	card_style.content_margin_bottom = 42
	card_style.shadow_color = Color(0, 0, 0, 0.45)
	card_style.shadow_size = 28
	card_style.shadow_offset = Vector2(0, 12)
	_card.add_theme_stylebox_override("panel", card_style)
	_menu.add_child(_card)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	_card.add_child(box)

	var title_lbl := UiStyle.title("Paused", 64)
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_color_override("font_color", Color(0.96, 0.99, 0.94))
	if _title_font:
		title_lbl.add_theme_font_override("font", _title_font)
	box.add_child(title_lbl)

	var sub := Label.new()
	sub.text = ""
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 15)
	sub.add_theme_color_override("font_color", accent_color)
	if _ui_font:
		sub.add_theme_font_override("font", _ui_font)
	box.add_child(sub)

	var divider := ColorRect.new()
	divider.custom_minimum_size.y = 2
	divider.color = Color(accent_color.r, accent_color.g, accent_color.b, 0.22)
	box.add_child(divider)

	var spacer := Control.new()
	spacer.custom_minimum_size.y = 8
	box.add_child(spacer)

	_resume_btn = _make_slick_button("Resume", resume, true)
	box.add_child(_resume_btn)

	_settings_btn = _make_slick_button("Settings", _open_settings, false)
	box.add_child(_settings_btn)

	var menu_btn := _make_slick_button("Main Menu", Callable(), false)
	UiStyle.two_step(menu_btn, "Unsaved progress is lost!", _to_menu)
	box.add_child(menu_btn)

	if not OS.has_feature("web"):
		var quit_btn := _make_slick_button("Quit", Callable(), false)
		UiStyle.two_step(quit_btn, "Unsaved progress is lost!", GameFlow.quit)
		box.add_child(quit_btn)

	_settings = SettingsPanel.new()
	_settings.visible = false
	_settings.closed.connect(_close_settings)
	root.add_child(_settings)
	_apply(0.0)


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


func _make_slick_button(label: String, callback: Callable, is_primary: bool) -> Button:
	var btn := UiStyle.button(label, callback)
	btn.custom_minimum_size = Vector2(310, 52)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if _ui_font:
		btn.add_theme_font_override("font", _ui_font)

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
	pressed.bg_color = accent_color.darkened(0.15)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_stylebox_override("pressed", pressed)

	var text_col := Color(0.06, 0.14, 0.10) if is_primary else Color(0.92, 0.96, 0.93)
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", Color(0.04, 0.10, 0.07) if is_primary else Color.WHITE)
	btn.add_theme_color_override("font_focus_color", Color(0.04, 0.10, 0.07) if is_primary else Color.WHITE)

	btn.mouse_entered.connect(func(): _tween_button_hover(btn, true))
	btn.mouse_exited.connect(func(): _tween_button_hover(btn, false))
	btn.focus_entered.connect(func(): _tween_button_hover(btn, true))
	btn.focus_exited.connect(func(): _tween_button_hover(btn, false))

	return btn


func _tween_button_hover(btn: Button, active: bool) -> void:
	btn.pivot_offset = btn.size * 0.5
	var t := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(btn, "scale", Vector2(1.03, 1.03) if active else Vector2.ONE, 0.15)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if is_open:
		if _settings.visible:
			_close_settings()
		else:
			resume()
	elif not get_tree().paused:
		pause()
	else:
		return
	get_viewport().set_input_as_handled()


func pause() -> void:
	if is_open:
		return
	is_open = true
	_we_paused = true
	get_tree().paused = true
	AudioManager.set_muffled(true)
	_animate(1.0)
	_resume_btn.grab_focus()
	pause_changed.emit(true)


func resume() -> void:
	if not is_open:
		return
	is_open = false
	if _we_paused:
		get_tree().paused = false
		_we_paused = false
	AudioManager.set_muffled(false)
	_settings.hide()
	_menu.show()
	_animate(0.0)
	pause_changed.emit(false)


func _to_menu() -> void:
	AudioManager.set_muffled(false)
	GameFlow.to_menu()


func _open_settings() -> void:
	_menu.hide()
	_settings.show()


func _close_settings() -> void:
	_settings.hide()
	_menu.show()
	_settings_btn.grab_focus()


func _animate(target: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_tween.tween_method(_apply, _amount, target, open_time * absf(target - _amount) + 0.01)


## 0 = fully hidden, 1 = fully open.
func _apply(amount: float) -> void:
	_amount = amount
	_root.visible = amount > 0.0
	_menu.modulate.a = amount
	_settings.modulate.a = amount
	if is_instance_valid(_card):
		_card.pivot_offset = _card.size * 0.5
		_card.scale = Vector2.ONE * lerpf(0.92, 1.0, amount)
	var m := _blur.material as ShaderMaterial
	m.set_shader_parameter("blur_amount", amount * blur_strength)
	m.set_shader_parameter("tint_strength", amount * tint_strength)
	m.set_shader_parameter("saturation", lerpf(1.0, desaturate_to, amount))


func _exit_tree() -> void:
	AudioManager.set_muffled(false)
