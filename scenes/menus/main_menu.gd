extends Control
## Slick Title Screen: Asymmetric glass card, ambient pond particles,
## floating title, Fraunces variable font, and smooth hover tween animations.

const FONT_PATH := "res://assets/pond/Fraunces-Italic-VariableFont_SOFT,WONK,opsz,wght.ttf"

@export var game_title := "Spoon Game"
@export var game_subtitle := "A Cozy Pond Adventure"
@export var background: Texture2D             # drag your title art here
@export var logo: Texture2D                   # optional; replaces the text title
@export var background_color := Color(0.11, 0.22, 0.19)   # deep pond teal/green
@export var accent_color := Color(0.55, 0.85, 0.65)       # lily-pad mint accent
@export var music_track := "menu"
@export var title_font_size := 46
@export var button_font_size := 22
var _menu_card: PanelContainer
var _buttons: VBoxContainer
var _title_node: Control
var _settings: SettingsPanel
var _settings_btn: Button
var _time := 0.0
var _title_font: Font
var _ui_font: Font


func _ready() -> void:
	_setup_fonts()
	var t := UiStyle.make_theme()
	if _ui_font:
		t.default_font = _ui_font
	theme = t

	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# If the opening scene music is still playing, let it finish: the main theme starts right after it.
	AudioManager.play_music(music_track, true)

	# The menu spoon is a real player node. It must show what the SAVE FILE holds (plain spoon if
	# there is none), not whatever the last run left behind in the UpgradeManager.
	var menu_spoon := get_node_or_null("player")
	if menu_spoon != null and menu_spoon.has_method("preview_skin"):
		menu_spoon.preview_skin(UpgradeManager.saved_upgrade_ids())

	_build_background()
	_build_ambient_particles()
	_build_menu_card()
	_build_settings()
	_animate_entrance()


func _setup_fonts() -> void:
	if not ResourceLoader.exists(FONT_PATH):
		push_warning("Fraunces font not found at: " + FONT_PATH)
		return
	var base_font: FontFile = load(FONT_PATH)
	
	# Bold, extra-soft & wonky variation for Titles
	var tf := FontVariation.new()
	tf.base_font = base_font
	tf.variation_opentype = {"wght": 700, "SOFT": 100, "WONK": 1, "opsz": 72}
	_title_font = tf

	# Clean, medium-weight soft variation for Buttons & UI
	var uf := FontVariation.new()
	uf.base_font = base_font
	uf.variation_opentype = {"wght": 550, "SOFT": 100, "WONK": 1, "opsz": 24}
	_ui_font = uf


func _process(delta: float) -> void:
	if is_instance_valid(_title_node):
		_time += delta
		_title_node.position.y = sin(_time * 2.0) * 4.0


func _build_background() -> void:
	if background != null:
		var bg := TextureRect.new()
		bg.texture = background
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(bg)

		bg.pivot_offset = get_viewport_rect().size * 0.5
		var bg_tween := create_tween().set_loops()
		bg_tween.tween_property(bg, "scale", Vector2(1.04, 1.04), 12.0).set_trans(Tween.TRANS_SINE)
		bg_tween.tween_property(bg, "scale", Vector2.ONE, 12.0).set_trans(Tween.TRANS_SINE)
	else:
		var flat := ColorRect.new()
		flat.color = background_color
		flat.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(flat)

	var gradient_rect := TextureRect.new()
	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(0.04, 0.09, 0.08, 0.85),
		Color(0.04, 0.09, 0.08, 0.45),
		Color(0.04, 0.09, 0.08, 0.0)
	])
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var grad_tex := GradientTexture2D.new()
	grad_tex.gradient = grad
	grad_tex.fill_from = Vector2(0.0, 0.5)
	grad_tex.fill_to = Vector2(1.0, 0.5)
	gradient_rect.texture = grad_tex
	gradient_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gradient_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gradient_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(gradient_rect)


func _build_ambient_particles() -> void:
	var particles := CPUParticles2D.new()
	particles.position = Vector2(960, 1100)
	particles.amount = 32
	particles.lifetime = 9.0
	particles.preprocess = 4.0
	particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	particles.emission_rect_extents = Vector2(1000, 100)
	particles.direction = Vector2(0.15, -1.0)
	particles.spread = 20.0
	particles.gravity = Vector2(0, -12)
	particles.initial_velocity_min = 15.0
	particles.initial_velocity_max = 45.0
	particles.scale_amount_min = 3.0
	particles.scale_amount_max = 9.0

	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for x in range(16):
		for y in range(16):
			var dist := Vector2(x - 7.5, y - 7.5).length() / 7.5
			var alpha := clampf(1.0 - dist, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, alpha * alpha))
	particles.texture = ImageTexture.create_from_image(img)

	var color_ramp := Gradient.new()
	color_ramp.colors = PackedColorArray([
		Color(accent_color.r, accent_color.g, accent_color.b, 0.0),
		Color(accent_color.r, accent_color.g, accent_color.b, 0.35),
		Color(1.0, 0.98, 0.85, 0.0)
	])
	color_ramp.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	particles.color_ramp = color_ramp
	add_child(particles)


func _build_menu_card() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	margin.add_theme_constant_override("margin_left", 80)
	margin.add_theme_constant_override("margin_top", 60)
	margin.add_theme_constant_override("margin_bottom", 60)
	add_child(margin)


	_buttons = VBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 14)
	main_vbox.add_child(_buttons)

	var has_save: bool = UpgradeManager.has_save()
	var first: Button
	
	# FIXED: Continue button calls GameFlow.continue_game() which loads the save data
	if has_save:
		first = _make_slick_button("Continue", GameFlow.continue_game, true)
		_buttons.add_child(first)
		var ng := _make_slick_button("New Game", Callable(), false)
		UiStyle.two_step(ng, "Delete save? Press again", GameFlow.new_game)
		_buttons.add_child(ng)
	else:
		first = _make_slick_button("Play", GameFlow.new_game, true)
		_buttons.add_child(first)

	_settings_btn = _make_slick_button("Settings", _open_settings, false)
	_buttons.add_child(_settings_btn)

	if not OS.has_feature("web"):
		_buttons.add_child(_make_slick_button("Quit", GameFlow.quit, false))

	first.grab_focus()
	var center_v := CenterContainer.new()
	margin.add_child(center_v)

	_menu_card = PanelContainer.new()
	_menu_card.custom_minimum_size = Vector2(390, 0)
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.08, 0.14, 0.12, 0.78)
	card_style.border_color = Color(accent_color.r, accent_color.g, accent_color.b, 0.28)
	card_style.set_border_width_all(2)
	card_style.border_width_left = 5
	card_style.set_corner_radius_all(20)
	card_style.content_margin_left = 42
	card_style.content_margin_right = 42
	card_style.content_margin_top = 48
	card_style.content_margin_bottom = 48
	card_style.shadow_color = Color(0, 0, 0, 0.35)
	card_style.shadow_size = 24
	card_style.shadow_offset = Vector2(0, 10)
	_menu_card.add_theme_stylebox_override("panel", card_style)
	center_v.add_child(_menu_card)

	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 12)
	_menu_card.add_child(main_vbox)

	
	var title_holder := Control.new()
	title_holder.custom_minimum_size = Vector2(0, 56) # Reduced height from 76 to 56
	main_vbox.add_child(title_holder)

	if logo != null:
		var l := TextureRect.new()
		l.texture = logo
		l.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		l.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		title_holder.add_child(l)
		_title_node = l
	else:
		# Pass title_font_size here AND force-override it so it fits inside the card
		var title_lbl := UiStyle.title(game_title, title_font_size)
		title_lbl.add_theme_font_size_override("font_size", title_font_size)
		title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		title_lbl.add_theme_color_override("font_color", Color(0.96, 0.99, 0.94))
		title_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
		title_lbl.add_theme_constant_override("shadow_offset_y", 3)
		if _title_font:
			title_lbl.add_theme_font_override("font", _title_font)
		title_holder.add_child(title_lbl)
		_title_node = title_lbl
	if not game_subtitle.is_empty():
		var sub := Label.new()
		sub.text = game_subtitle
		sub.add_theme_font_size_override("font_size", 16)
		sub.add_theme_color_override("font_color", accent_color)
		if _ui_font:
			sub.add_theme_font_override("font", _ui_font)
		main_vbox.add_child(sub)

	var divider := ColorRect.new()
	divider.custom_minimum_size.y = 2
	divider.color = Color(accent_color.r, accent_color.g, accent_color.b, 0.25)
	main_vbox.add_child(divider)

	var gap := Control.new()
	gap.custom_minimum_size.y = 18
	main_vbox.add_child(gap)

	_buttons = VBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 14)
	main_vbox.add_child(_buttons)

	var has_save: bool = UpgradeManager.has_save()
	var first: Button
	if has_save:
		first = _make_slick_button("Continue", GameFlow.continue_game, true)
		_buttons.add_child(first)
		var ng := _make_slick_button("New Game", Callable(), false)
		UiStyle.two_step(ng, "Delete save? Press again", GameFlow.new_game)
		_buttons.add_child(ng)
	else:
		first = _make_slick_button("Play", GameFlow.new_game, true)
		_buttons.add_child(first)

	_settings_btn = _make_slick_button("Settings", _open_settings, false)
	_buttons.add_child(_settings_btn)

	if not OS.has_feature("web"):
		_buttons.add_child(_make_slick_button("Quit", GameFlow.quit, false))

	first.grab_focus()


func _make_slick_button(label: String, callback: Callable, is_primary: bool) -> Button:
	var btn := UiStyle.button(label, callback)
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.custom_minimum_size = Vector2(280, 52)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if _ui_font:
		btn.add_theme_font_override("font", _ui_font)

	var normal := StyleBoxFlat.new()
	normal.bg_color = accent_color if is_primary else Color(1, 1, 1, 0.07)
	normal.set_corner_radius_all(12)
	normal.content_margin_left = 22
	normal.content_margin_right = 22
	if not is_primary:
		normal.border_width_left = 3
		normal.border_color = Color(accent_color.r, accent_color.g, accent_color.b, 0.45)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = accent_color.lightened(0.18) if is_primary else Color(accent_color.r, accent_color.g, accent_color.b, 0.22)
	hover.border_width_left = 6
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
	t.tween_property(btn, "scale", Vector2(1.03, 1.03) if active else Vector2.ONE, 0.16)
	t.parallel().tween_property(btn, "custom_minimum_size:x", 294.0 if active else 280.0, 0.16)


func _animate_entrance() -> void:
	_menu_card.modulate.a = 0.0
	_menu_card.position.x -= 40.0
	var card_tween := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUART)
	card_tween.tween_property(_menu_card, "modulate:a", 1.0, 0.45)
	card_tween.parallel().tween_property(_menu_card, "position:x", _menu_card.position.x + 40.0, 0.45)

	var delay := 0.12
	for child in _buttons.get_children():
		if child is Control:
			child.modulate.a = 0.0
			var bt := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
			bt.tween_interval(delay)
			bt.tween_property(child, "modulate:a", 1.0, 0.3)
			delay += 0.07


func _build_settings() -> void:
	_settings = SettingsPanel.new()
	_settings.visible = false
	_settings.closed.connect(_close_settings)
	add_child(_settings)


func _open_settings() -> void:
	var t := create_tween().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(_menu_card, "modulate:a", 0.0, 0.18)
	t.tween_callback(func():
		_menu_card.hide()
		_settings.modulate.a = 0.0
		_settings.show()
	)
	t.tween_property(_settings, "modulate:a", 1.0, 0.2)


func _close_settings() -> void:
	var t := create_tween().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(_settings, "modulate:a", 0.0, 0.15)
	t.tween_callback(func():
		_settings.hide()
		_menu_card.show()
		_settings_btn.grab_focus()
	)
	t.tween_property(_menu_card, "modulate:a", 1.0, 0.2)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _settings.visible:
		_close_settings()
