extends Control
signal dialog_finished

@onready var dialogue_text: Label = %Label
@onready var audio_stream_player: AudioStreamPlayer = %AudioStreamPlayer
@onready var action_buttons_v_box_container: VBoxContainer = %ActionButtonsVBoxContainer
@onready var body: TextureRect = %Body
@onready var expression: TextureRect = %Expression
@export var dialogue_items: Array[DialogueItem_step_1] = []

@export_group("Text layout")
## Where the text goes while the pond face is showing (x, y, width, height).
@export var text_area := Rect2(480, 672, 680, 320)
## Where the text goes when a line has no face picture, so it can be wider.
@export var text_area_no_face := Rect2(200, 672, 960, 320)
## Text starts at the big size and shrinks until it fits...
@export var max_font_size := 48
## ...but never below this. Anything longer is split into pages with a Next button.
@export var min_font_size := 32
@export var chars_per_second := 40.0
@export var advance_cooldown_after_line := 2.0  # seconds before the player can advance after a line finishes

var _item: DialogueItem_step_1
var _pages: Array[String] = []
var _page := 0
var _font_size := 48
var _avail_height := 320.0
var _tween: Tween
var _typing := false
var _advance_cooldown_token := 0


func _ready() -> void:
	audio_stream_player.bus = "SFX"
	add_to_group("dialog")
	hide_dialog()


func start(items: Array[DialogueItem_step_1], start_idx: int = 0) -> void:
	if not items.is_empty():
		dialogue_items = items
	show()
	show_text(start_idx)


func hide_dialog() -> void:
	_stop_typing()
	audio_stream_player.stop()
	hide()
	dialog_finished.emit()


func show_text(current_item_index: int) -> void:
	if current_item_index < 0 or current_item_index >= dialogue_items.size():
		push_warning("Dialogue: line %d doesn't exist" % current_item_index)
		hide_dialog()
		return
	_item = dialogue_items[current_item_index]

	if _item.expression != null and _item.expression.get_width() > 0:
		expression.texture = _item.expression
		expression.show()
	else:
		expression.texture = null
		expression.hide()

	if _item.character != null and _item.character.get_width() > 0:
		body.texture = _item.character
		body.show()
	else:
		body.texture = null
		body.hide()

	_apply_text_area()
	_pages = _paginate(_item.text)
	_page = 0
	_show_page()


# ------------------------------------------------------------------ text fitting

func _apply_text_area() -> void:
	var r := text_area if body.visible else text_area_no_face
	dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue_text.position = r.position
	dialogue_text.size = r.size
	_avail_height = r.size.y


func _fits(text: String, font_size: int) -> bool:
	dialogue_text.add_theme_font_size_override("font_size", font_size)
	dialogue_text.text = text
	var lines := dialogue_text.get_line_count()
	var height := lines * dialogue_text.get_line_height() \
		+ maxi(lines - 1, 0) * dialogue_text.get_theme_constant("line_spacing")
	return height <= _avail_height


## Returns the text as one page if it fits (shrinking the font if needed),
## otherwise as several pages at the smallest font size.
func _paginate(text: String) -> Array[String]:
	var pages: Array[String] = []
	for fs in range(max_font_size, min_font_size - 1, -2):
		if _fits(text, fs):
			_font_size = fs
			pages.append(text)
			return pages

	_font_size = min_font_size
	var words := text.split(" ", false)
	var i := 0
	while i < words.size():
		# binary search: how many more words fit on this page?
		var lo := 1
		var hi := words.size() - i
		while lo < hi:
			var mid := int((lo + hi + 1) * 0.5)
			if _fits(" ".join(words.slice(i, i + mid)), _font_size):
				lo = mid
			else:
				hi = mid - 1
		pages.append(" ".join(words.slice(i, i + lo)))
		i += lo
	return pages


func _show_page() -> void:
	dialogue_text.add_theme_font_size_override("font_size", _font_size)
	dialogue_text.text = _pages[_page]
	dialogue_text.visible_ratio = 0.0
	
	_clear_buttons()
	if _page < _pages.size() - 1:
		_add_button("Next (%d/%d)" % [_page + 1, _pages.size()], func() -> void:
			_page += 1
			_show_page())
	else:
		create_buttons(_item.choices)

	_start_typing(_pages[_page].length() / chars_per_second)


# ------------------------------------------------------------------ typing effect

func _start_typing(duration: float) -> void:
	_stop_typing()
	_typing = true
	_set_buttons_disabled(true)
	_tween = create_tween()
	_tween.tween_property(dialogue_text, "visible_ratio", 1.0, maxf(duration, 0.01))
	_tween.finished.connect(_on_typing_done)
	if audio_stream_player.stream != null:
		var max_offset := maxf(audio_stream_player.stream.get_length() - duration, 0.0)
		audio_stream_player.play(randf() * max_offset)


func _stop_typing() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_typing = false


func _on_typing_done() -> void:
	_typing = false
	audio_stream_player.stop()

	# Prevent accidentally skipping through dialogue too quickly.
	_advance_cooldown_token += 1
	var token := _advance_cooldown_token
	_set_buttons_disabled(true)

	if advance_cooldown_after_line <= 0.0:
		_set_buttons_disabled(false)
		return

	await get_tree().create_timer(advance_cooldown_after_line).timeout
	if token == _advance_cooldown_token and visible and not _typing:
		_set_buttons_disabled(false)


## Click or Enter / Space / E while the text is typing = show it all instantly.
func _input(event: InputEvent) -> void:
	if not visible or not _typing:
		return
	var clicked: bool = event is InputEventMouseButton and event.pressed \
		and event.button_index == MOUSE_BUTTON_LEFT
	var key: bool = event.is_action_pressed("ui_accept") \
		or (InputMap.has_action("interact") and event.is_action_pressed("interact"))
	if clicked or key:
		_stop_typing()
		dialogue_text.visible_ratio = 1.0
		_on_typing_done()
		get_viewport().set_input_as_handled()


# ------------------------------------------------------------------ buttons

func _clear_buttons() -> void:
	for button in action_buttons_v_box_container.get_children():
		action_buttons_v_box_container.remove_child(button)
		button.queue_free()


func _set_buttons_disabled(disabled: bool) -> void:
	for button: Button in action_buttons_v_box_container.get_children():
		button.disabled = disabled


func _add_button(text: String, on_pressed: Callable) -> Button:
	var button := Button.new()
	action_buttons_v_box_container.add_child(button)
	button.text = text
	button.add_theme_color_override("font_color", Color.BLACK)
	button.add_theme_color_override("font_hover_color", Color.BLACK)
	button.add_theme_color_override("font_pressed_color", Color.BLACK)
	button.add_theme_color_override("font_focus_color", Color.BLACK)
	button.add_theme_color_override("font_hover_pressed_color", Color.BLACK)
	button.add_theme_color_override("font_disabled_color", Color(0, 0, 0, 0.5))
	button.pressed.connect(on_pressed)
	return button

func create_buttons(choices_data: Array[DialogueChoice_step_1]) -> void:
	if choices_data.is_empty():
		_add_button("Close", hide_dialog)   # never leave the player stuck
		return
	for choice in choices_data:
		if choice.is_quit:
			_add_button(choice.text, hide_dialog)
		else:
			_add_button(choice.text, show_text.bind(choice.target_line_idx))
