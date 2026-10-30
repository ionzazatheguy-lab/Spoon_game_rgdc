extends Control

@export var upgrades: Array[UpgradeResource] = []
## If true, an upgrade with multiple prerequisites only needs ONE unlocked parent to be revealed.
## If false, ALL of its prerequisites must be unlocked before it appears.
@export var reveal_if_any_prereq_met := false

@export_group("Tabs")
## Names of the tabs, in order. An upgrade's "Tab" number picks which one it lives on.
@export var tab_names: PackedStringArray = ["Upgrades", "Advanced"]
## Every tab AFTER the first needs this much sugar gained in total (spending it doesn't count against you)...
@export var sugar_needed_for_extra_tabs := 1000
## ...and every upgrade on the earlier tabs bought.
@export var extra_tabs_need_all_previous := true

const BTN_SIZE := Vector2(240, 50)
const ICON_SIZE := 110                # max icon size, raise it for bigger art
const GAP := Vector2(70, 24)
const ORIGIN := Vector2(150, 200)   # leaves room for the HUD text at the top

var _buttons := {}
var _pos := {}
var _next_row := 0.0
var _tab := 0
var _tab_buttons: Array[Button] = []
var _lock_label: Label
var _content: Control   # holds all the upgrade buttons so the whole tree can shrink to fit the screen
var _seen_tabs := { 0: true }


func _ready() -> void:
	visible = false
	UpgradeManager.register_upgrades(upgrades)   # lets the save file find upgrades by id
	_compute_layout()
	_content = Control.new()
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.draw.connect(_draw_lines)
	add_child(_content)
	_build_tabs()
	resized.connect(_fit)

	for u in upgrades:
		var b := Button.new()
		b.text = "%s\n%s" % [u.title, _cost_text(u)]
		b.tooltip_text = u.description

		# Icon assignment and scaling
		if "icon" in u and u.icon != null:
			b.icon = u.icon
			b.expand_icon = true
			b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.add_theme_constant_override("h_separation", 16)
			b.add_theme_constant_override("icon_max_width", ICON_SIZE)

		b.custom_minimum_size = BTN_SIZE
		b.size = BTN_SIZE
		b.clip_text = true
		b.focus_mode = Control.FOCUS_NONE  # otherwise Tab is eaten by the focused button
		b.add_theme_font_size_override("font_size", 22)
		b.pressed.connect(func(): UpgradeManager.purchase_upgrade(u, UpgradeManager.resources))
		_content.add_child(b)
		_buttons[u.id] = b

	UpgradeManager.upgrade_unlocked.connect(func(_u): _refresh())
	UpgradeManager.resources_changed.connect(_refresh)
	_refresh()


# --------------------------------------------------------------------- tabs

func _build_tabs() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	row.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	row.offset_right = -60
	row.offset_top = 30
	add_child(row)
	for i in tab_names.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(420, 100)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 40)
		b.pressed.connect(_select_tab.bind(i))
		row.add_child(b)
		_tab_buttons.append(b)

	_lock_label = Label.new()
	_lock_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_lock_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_lock_label.grow_vertical = Control.GROW_DIRECTION_BOTH
	_lock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lock_label.add_theme_font_size_override("font_size", 56)
	_lock_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_lock_label.add_theme_constant_override("outline_size", 14)
	add_child(_lock_label)


func _select_tab(i: int) -> void:
	_tab = i
	if _tab_unlocked(i):
		_seen_tabs[i] = true
	_refresh()


## Tab 0 is always open. The others need enough cubes fed and (optionally) every
## upgrade on the earlier tabs bought.
func _tab_unlocked(i: int) -> bool:
	if i <= 0:
		return true
	if UpgradeManager.sugar_earned() < sugar_needed_for_extra_tabs:
		return false
	return not extra_tabs_need_all_previous or _owned_before(i) >= _total_before(i)


func _total_before(i: int) -> int:
	var n := 0
	for u in upgrades:
		if u.tab < i:
			n += 1
	return n


func _owned_before(i: int) -> int:
	var n := 0
	for u in upgrades:
		if u.tab < i and UpgradeManager.is_unlocked(u):
			n += 1
	return n


func _lock_text(i: int) -> String:
	var lines: Array[String] = ["\"%s\" is locked" % tab_names[i], ""]
	lines.append("Gain %d sugar in total:  %d / %d" % [sugar_needed_for_extra_tabs,
		mini(UpgradeManager.sugar_earned(), sugar_needed_for_extra_tabs), sugar_needed_for_extra_tabs])
	if extra_tabs_need_all_previous:
		lines.append("Buy every upgrade on \"%s\":  %d / %d" % [tab_names[0], _owned_before(i), _total_before(i)])
	return "\n".join(lines)


## Returns true if the upgrade should be visible in the tree right now.
func _is_visible_in_tree(u: UpgradeResource) -> bool:
	if UpgradeManager.is_unlocked(u):
		return true
	if u.prerequisites.is_empty():
		return true
	if reveal_if_any_prereq_met:
		for p in u.prerequisites:
			if UpgradeManager.is_unlocked(p):
				return true
		return false
	else:
		for p in u.prerequisites:
			if not UpgradeManager.is_unlocked(p):
				return false
		return true


# ------------------------------------------------------------------ layout

# Each tab is laid out on its own, once.
# Column = how deep the upgrade is in its chain (only counting parents on the SAME tab).
# Row = a parent sits level with its children, so the lines stay straight.
func _compute_layout() -> void:
	_pos.clear()
	for t in tab_names.size():
		var group: Array[UpgradeResource] = []
		for u in upgrades:
			if u.tab == t:
				group.append(u)
		_layout_group(group, t)


func _layout_group(group: Array[UpgradeResource], t: int) -> void:
	var children := {}
	for u in group:
		children[u.id] = []
	for u in group:
		for p in u.prerequisites:
			if children.has(p.id):
				children[p.id].append(u)

	var rows := {}
	_next_row = 0.0
	for u in group:
		if _same_tab_prereqs(u, t).is_empty():
			_assign_row(u, children, rows)
	for u in group:
		_assign_row(u, children, rows)

	# Two parents that share a child get the same row, so they'd sit on top of each other.
	# Push anything that overlaps in its column down to the next free row.
	var by_col := {}
	for u in group:
		var c := _depth_of(u, t)
		if not by_col.has(c):
			by_col[c] = []
		by_col[c].append(u)
	for c in by_col:
		var list: Array = by_col[c]
		list.sort_custom(func(a, b): return rows[a.id] < rows[b.id])
		var last := -INF
		for u in list:
			if rows[u.id] < last + 1.0:
				rows[u.id] = last + 1.0
			last = rows[u.id]

	for u in group:
		_pos[u.id] = ORIGIN + Vector2(_depth_of(u, t) * (BTN_SIZE.x + GAP.x), rows[u.id] * (BTN_SIZE.y + GAP.y))


func _same_tab_prereqs(u: UpgradeResource, t: int) -> Array:
	return u.prerequisites.filter(func(p): return p.tab == t)


func _assign_row(u: UpgradeResource, children: Dictionary, rows: Dictionary) -> float:
	if rows.has(u.id):
		return rows[u.id]
	rows[u.id] = 0.0   # guards against a prerequisite loop
	var kids: Array = children[u.id]
	var r := 0.0
	if kids.is_empty():
		r = _next_row
		_next_row += 1.0
	else:
		var total := 0.0
		for k in kids:
			total += _assign_row(k, children, rows)
		r = total / kids.size()
	rows[u.id] = r
	return r


func _depth_of(u: UpgradeResource, t: int) -> int:
	var d := 0
	for p in _same_tab_prereqs(u, t):
		d = maxi(d, _depth_of(p, t) + 1)
	return d


func _cost_text(u: UpgradeResource) -> String:
	var parts: Array[String] = []
	for res in u.resource_costs:
		parts.append("%s %s" % [u.resource_costs[res], res])
	return "Cost: " + ", ".join(parts)


## Every upgrade the player could buy right now (enough sugar, prerequisites owned, its tab open).
## The upgrade notifier uses this to tell the player something is waiting.
func affordable_upgrades() -> Array[UpgradeResource]:
	var out: Array[UpgradeResource] = []
	for u in upgrades:
		if _tab_unlocked(u.tab) and _is_visible_in_tree(u) \
				and UpgradeManager.can_unlock(u, UpgradeManager.resources):
			out.append(u)
	return out


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_TAB:
			visible = not visible


# ----------------------------------------------------------------- refresh

func _refresh() -> void:
	var tab_open := _tab_unlocked(_tab)

	for i in _tab_buttons.size():
		var open := _tab_unlocked(i)
		var b := _tab_buttons[i]
		b.text = tab_names[i] if open else "%s  (locked)" % tab_names[i]
		if open and not _seen_tabs.get(i, false):
			b.text += "  NEW!"
		b.modulate = Color.WHITE if i == _tab else Color(1, 1, 1, 0.6)
		if open and not _seen_tabs.get(i, false):
			b.modulate = Color(1.0, 0.9, 0.4)

	_lock_label.visible = not tab_open
	if not tab_open:
		_lock_label.text = _lock_text(_tab)

	for u in upgrades:
		var b: Button = _buttons[u.id]
		var show_btn := tab_open and u.tab == _tab and _is_visible_in_tree(u)
		b.visible = show_btn
		if show_btn:
			b.position = _pos[u.id]
			var owned: bool = UpgradeManager.is_unlocked(u)
			b.disabled = owned or not UpgradeManager.can_unlock(u, UpgradeManager.resources)
			b.modulate = Color.LIME_GREEN if owned else Color.WHITE
	_fit()
	queue_redraw()
	_content.queue_redraw()


## Shrinks the whole tree (never enlarges it) so the current tab always fits on screen.
func _fit() -> void:
	if _content == null:
		return
	var right := ORIGIN.x + BTN_SIZE.x
	var bottom := ORIGIN.y + BTN_SIZE.y
	for u in upgrades:
		if u.tab == _tab and _pos.has(u.id):
			right = maxf(right, _pos[u.id].x + BTN_SIZE.x)
			bottom = maxf(bottom, _pos[u.id].y + BTN_SIZE.y)
	var fit_w := (size.x - ORIGIN.x - 60.0) / (right - ORIGIN.x)
	var fit_h := (size.y - ORIGIN.y - 40.0) / (bottom - ORIGIN.y)
	var s := clampf(minf(fit_w, fit_h), 0.3, 1.0)
	_content.pivot_offset = ORIGIN   # scale around the top-left of the tree
	_content.scale = Vector2(s, s)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.55))   # dims the game so the tree is readable


## The lines between upgrades (drawn on the scaled content so they match the buttons).
func _draw_lines() -> void:
	for u in upgrades:
		if not _buttons[u.id].visible:
			continue
		for p in u.prerequisites:
			if _buttons[p.id].visible:
				var from: Vector2 = _pos[p.id] + Vector2(BTN_SIZE.x, BTN_SIZE.y / 2)
				var to: Vector2 = _pos[u.id] + Vector2(0, BTN_SIZE.y / 2)
				var c := Color.LIME_GREEN if UpgradeManager.is_unlocked(p) else Color.GRAY
				_content.draw_line(from, to, c, 4.0)
