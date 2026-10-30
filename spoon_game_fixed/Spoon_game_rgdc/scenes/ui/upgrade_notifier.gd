class_name UpgradeNotifier
extends Control
## Tells the player when an upgrade can be bought.
##  - a toast slides in when a NEW upgrade becomes affordable
##  - a pulsing badge stays on screen while something is affordable and the tree is closed
##  - the toast repeats every `remind_every` seconds if the player keeps ignoring it
## Opening the upgrade tree (Tab) counts as "seen" and clears everything.

var tree = null                           # the UpgradeTree node (untyped on purpose: needs affordable_upgrades())
@export var remind_every := 45.0           # seconds between repeat reminders (0 = never repeat)
@export var toast_time := 3.5
@export var accent := Color(1.0, 0.9, 0.4)

var _known := {}                           # ids we've already announced and that are still affordable
var _dirty := true
var _since_reminder := 0.0
var _toast: PanelContainer
var _toast_label: Label
var _badge: PanelContainer
var _toast_tween: Tween
var _pulse := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()
	UpgradeManager.resources_changed.connect(_mark_dirty)
	UpgradeManager.upgrade_unlocked.connect(_mark_dirty)
	UpgradeManager.progress_reset.connect(_on_reset)
	if tree != null:
		tree.visibility_changed.connect(_mark_dirty)


func _mark_dirty(_arg = null) -> void:
	_dirty = true   # checked once per frame, so loading a save (many signals) can't spam toasts


func _on_reset() -> void:
	_known.clear()
	_since_reminder = 0.0
	_mark_dirty()


func _process(delta: float) -> void:
	_pulse += delta
	if _badge.visible:
		_badge.modulate.a = 0.75 + 0.25 * sin(_pulse * 4.0)
	if _dirty:
		_dirty = false
		_check()
	if _badge.visible and remind_every > 0.0:
		_since_reminder += delta
		if _since_reminder >= remind_every:
			_since_reminder = 0.0
			_show_toast(_message(_current_ids(), true))


func _current_ids() -> Array:
	var ids := []
	if tree == null:
		return ids
	for u in tree.affordable_upgrades():
		ids.append(u.id)
	return ids


func _check() -> void:
	var ids := _current_ids()
	if tree != null and tree.visible:
		# the player is looking at the tree: everything affordable counts as seen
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
	# forget upgrades that are no longer affordable, so they announce again when they come back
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
		_show_toast(_message(fresh, false))


func _message(ids: Array, reminder: bool) -> String:
	var titles := []
	if tree != null:
		for u in tree.affordable_upgrades():
			if ids.has(u.id):
				titles.append(u.title)
	var head := "You can still buy an upgrade!" if reminder else "Upgrade available!"
	if ids.size() > 1:
		head = "%d upgrades available!" % ids.size()
	elif titles.size() == 1:
		head += "  " + str(titles[0])
	return head + "\nPress [Tab] to open the upgrades"


# ---------------------------------------------------------------------- UI

func _build_ui() -> void:
	_toast = PanelContainer.new()
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.add_theme_stylebox_override("panel", _box(Color(0.07, 0.13, 0.11, 0.9), accent, 18))
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.offset_top = 40
	_toast.visible = false
	add_child(_toast)
	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 34)
	_toast_label.add_theme_color_override("font_color", accent)
	_toast_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_toast_label.add_theme_constant_override("outline_size", 8)
	_toast.add_child(_toast_label)

	_badge = PanelContainer.new()
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.add_theme_stylebox_override("panel", _box(Color(0.07, 0.13, 0.11, 0.85), accent, 14))
	_badge.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_badge.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_badge.offset_left = 40
	_badge.offset_bottom = -40
	_badge.visible = false
	add_child(_badge)
	var bl := Label.new()
	bl.text = "▲ Upgrade available  [Tab]"
	bl.add_theme_font_size_override("font_size", 28)
	bl.add_theme_color_override("font_color", accent)
	bl.add_theme_color_override("font_outline_color", Color.BLACK)
	bl.add_theme_constant_override("outline_size", 6)
	_badge.add_child(bl)


func _box(bg: Color, border: Color, margin: int) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.border_color = border
	b.set_border_width_all(3)
	b.set_corner_radius_all(16)
	b.content_margin_left = margin
	b.content_margin_right = margin
	b.content_margin_top = margin * 0.55
	b.content_margin_bottom = margin * 0.55
	return b


func _show_toast(text: String) -> void:
	_toast_label.text = text
	_toast.visible = true
	_toast.modulate.a = 0.0
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.25)
	_toast_tween.tween_interval(toast_time)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.5)
	_toast_tween.tween_callback(_toast.hide)


func _hide_toast() -> void:
	if _toast_tween:
		_toast_tween.kill()
	_toast.visible = false
