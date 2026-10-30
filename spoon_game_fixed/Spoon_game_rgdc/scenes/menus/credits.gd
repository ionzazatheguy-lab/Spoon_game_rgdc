extends Control
## Scrolling credits. Edit the names in res://config/credits/credits_config.tres
## (add CreditsEntry items: a role and a name). Roles and names sort themselves.
## Click / Space speeds it up, Esc skips. When it's done it returns to the menu.

@export var config: CreditsConfig
@export var title := "Thanks for playing!"
@export var scroll_speed := 90.0
@export var fast_multiplier := 5.0
@export var role_size := 64
@export var name_size := 48
@export var gap_between_roles := 70
@export var music_track := "ending"
@export var background_color := Color(0.05, 0.05, 0.07)

var _scroll: ScrollContainer
var _content: VBoxContainer
var _done := false


func _ready() -> void:
	theme = UiStyle.make_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if music_track != "":
		AudioManager.play_music(music_track)

	var bg := ColorRect.new()
	bg.color = background_color
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	_scroll = ScrollContainer.new()
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 14)
	_scroll.add_child(_content)

	_space(1080)   # start with a screen of black so the credits rise from the bottom
	_content.add_child(UiStyle.title(title))
	_space(gap_between_roles * 2)

	if config != null:
		var grouped := {}
		for e in config.entries:
			if not grouped.has(e.role):
				grouped[e.role] = []
			grouped[e.role].append(e.entry_name)
		var roles := grouped.keys()
		roles.sort()
		for role in roles:
			_content.add_child(_label(role, role_size, Color(1, 0.93, 0.5)))
			var names: Array = grouped[role]
			names.sort()
			for n in names:
				_content.add_child(_label(n, name_size, Color.WHITE))
			_space(gap_between_roles)
	_space(900)


func _process(delta: float) -> void:
	if _done:
		return
	var fast := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_key_pressed(KEY_SPACE)
	_scroll.scroll_vertical += int(scroll_speed * (fast_multiplier if fast else 1.0) * delta + 0.5)
	if _scroll.scroll_vertical >= _content.size.y - _scroll.size.y and not GameFlow.is_busy():
		_finish()


func _unhandled_input(event: InputEvent) -> void:
	# Ignore key-repeat (holding Esc to skip the slideshow would otherwise skip these too).
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		_finish()


func _finish() -> void:
	if _done:
		return
	# A scene fade is still running (e.g. we just arrived from the skipped slideshow):
	# GameFlow would ignore the request, so don't mark ourselves done - try again next time.
	if GameFlow.is_busy():
		return
	_done = true
	GameFlow.to_menu()


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _space(h: float) -> void:
	var s := Control.new()
	s.custom_minimum_size.y = h
	_content.add_child(s)
