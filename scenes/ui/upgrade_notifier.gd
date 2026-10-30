class_name UpgradeNotifier
extends Control
## Tells the player when an upgrade can be bought with a prominent pond-glass style.

const FONT_PATH := "res://assets/pond/Fraunces-Italic-VariableFont_SOFT,WONK,opsz,wght.ttf"

var tree = null                            # the UpgradeTree node
@export var remind_every := 45.0           # seconds between repeat reminders (0 = never repeat)
@export var toast_time := 4.0
@export var accent_color := Color(0.55, 0.85, 0.65)

@export_category("Audio")
@export var notification_sound: AudioStream  # Drag and drop your audio file here in the Inspector!
@export var sound_volume_db := 0.0

var _known := {}                           # ids we've already announced and that are still affordable
var _dirty := true
var _since_reminder := 0.0
var _toast: PanelContainer
var _toast_label: Label
var _badge: PanelContainer
var _toast_tween: Tween
var _pulse := 0.0
var _ui_font: Font
var _sfx_player: AudioStreamPlayer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_setup_font()
	_setup_audio()
	_build_ui()
	UpgradeManager.resources_changed.connect(_mark_dirty)
	UpgradeManager.upgrade_unlocked.connect(_mark_dirty)
	UpgradeManager.progress_reset.connect(_on_reset)
	
	# Automatically find the UpgradeTree node if not assigned in the inspector
	if tree == null:
		tree = get_tree().get_first_node_in_group("upgrade_tree")
		if tree == null:
			var canvas_layer = get_parent()
			if canvas_layer:
				tree = canvas_layer.get_node_or_null("UpgradeTree")

	if tree != null and tree.has_signal("visibility_changed"):
		tree.visibility_changed.connect(_mark_dirty)


func _setup_font() -> void:
	if not ResourceLoader.exists(FONT_PATH):
		return
	var base_font: FontFile = load(FONT_PATH)
	var uf := FontVariation.new()
	uf.base_font = base_font
	uf.variation_opentype = {"wght": 700, "SOFT": 100, "WONK": 1, "opsz": 32}
	_ui_font = uf


func _setup_audio() -> void:
	_sfx_player = AudioStreamPlayer.new()
	var sfx_bus_idx := AudioServer.get_bus_index("SFX")
	_sfx_player.bus = "SFX" if sfx_bus_idx != -1 else "Master"
	add_child(_sfx_player)


func _mark_dirty(_arg = null) -> void:
	_dirty = true


func _on_reset() -> void:
	_known.clear()
	_since_reminder = 0.0
	_mark_dirty()


func _process(delta: float) -> void:
	if tree == null:
		tree = get_node_or_null("../UpgradeTree")
		if tree != null:
			_mark_dirty()

	_pulse += delta
	if _badge.visible:
		_badge.modulate.a = 0.8 + 0.2 * sin(_pulse * 3.5)
	if _dirty:
		_dirty = false
		_check()
	if _badge.visible and remind_every > 0.0:
		_since_reminder += delta
		if _since_reminder >= remind_every:
			_since_reminder = 0.0
			_show_toast()


## Returns a list of upgrades that are visible and can be purchased right now.
func affordable_upgrades() -> Array:
	var list := []
	if tree == null or not "upgrades" in tree:
		return list
	for u in tree.upgrades:
		if tree._is_visible_in_tree(u) and not UpgradeManager.is_unlocked(u) and UpgradeManager.can_unlock(u, UpgradeManager.resources):
			list.append(u)
	return list


func _current_ids() -> Array:
	var ids := []
	for u in affordable_upgrades():
		ids.append(u.id)
	return ids


func _check() -> void:
	var ids := _current_ids()
	if tree != null and tree.visible:
		_known.clear()
		for id in ids:
			_known[id] = true
		_badge.visible = false
		_hide_toast()
		_since_reminder = 0.0
		return

	var fresh := []
	for id in ids:
		if not _known.has(id):
			fresh.append(id)
	for id in _known.keys():
		if not ids.has(id):
			_known.erase(id)
	for id in ids:
		_known[id] = true

	_badge.visible = not ids.is_empty()
	if ids.is_empty():
		_hide_toast()
		_since_reminder = 0.0
	elif not fresh.is_empty():
		_since_reminder = 0.0
		_show_toast()


# ---------------------------------------------------------------------- UI

func _build_ui() -> void:
	# 1. Top center toast (Larger and bolder)
	_toast = PanelContainer.new()
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.add_theme_stylebox_override("panel", _make_glass_style(32, 16))
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.offset_top = 36
	_toast.visible = false
	add_child(_toast)

	_toast_label = Label.new()
	_toast_label.text = "You have an upgrade available! "
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 32)
	_toast_label.add_theme_color_override("font_color", Color(0.96, 0.99, 0.94))
	if _ui_font:
		_toast_label.add_theme_font_override("font", _ui_font)
	_toast.add_child(_toast_label)

	# 2. Persistent bottom-left badge (Larger and clearer)
	_badge = PanelContainer.new()
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.add_theme_stylebox_override("panel", _make_glass_style(26, 12))
	_badge.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_badge.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_badge.offset_left = 40
	_badge.offset_bottom = -40
	_badge.visible = false
	add_child(_badge)

	var bl := Label.new()
	bl.text = " Upgrade Available [Tab]"
	bl.add_theme_font_size_override("font_size", 28)
	bl.add_theme_color_override("font_color", Color(0.96, 0.99, 0.94))
	if _ui_font:
		bl.add_theme_font_override("font", _ui_font)
	_badge.add_child(bl)


func _make_glass_style(h_margin: int, v_margin: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.07, 0.13, 0.11, 0.92)
	s.border_color = Color(accent_color.r, accent_color.g, accent_color.b, 0.5)
	s.set_border_width_all(3)
	s.border_width_top = 6
	s.set_corner_radius_all(18)
	s.content_margin_left = h_margin
	s.content_margin_right = h_margin
	s.content_margin_top = v_margin
	s.content_margin_bottom = v_margin
	s.shadow_color = Color(0, 0, 0, 0.5)
	s.shadow_size = 22
	s.shadow_offset = Vector2(0, 8)
	return s


func _show_toast() -> void:
	if notification_sound != null and _sfx_player != null:
		_sfx_player.stream = notification_sound
		_sfx_player.volume_db = sound_volume_db
		_sfx_player.play()
	else:
		AudioManager.play("upgrade_notification", sound_volume_db)

	_toast.visible = true
	_toast.modulate.a = 0.0
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.25)
	_toast_tween.tween_interval(toast_time)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.4)
	_toast_tween.tween_callback(_toast.hide)


func _hide_toast() -> void:
	if _toast_tween:
		_toast_tween.kill()
	_toast.visible = false
