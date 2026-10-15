extends Control

@export var upgrades: Array[UpgradeResource] = []
## If true, an upgrade with multiple prerequisites only needs ONE unlocked parent to be revealed.
## If false, ALL of its prerequisites must be unlocked before it appears.
@export var reveal_if_any_prereq_met := false

@export var icon_size := 74.0   # Change this to make the icon bigger or smaller!

const BTN_SIZE := Vector2(280, 90)
const GAP := Vector2(80, 30)
const ORIGIN := Vector2(150, 200)   # leaves room for the HUD text at the top

var _buttons := {}
var _pos := {}
var _next_row := 0.0


func _ready() -> void:
	visible = false
	UpgradeManager.register_upgrades(upgrades)   # lets the save file find upgrades by id
	_compute_layout()
	
	for u in upgrades:
		var b := Button.new()
		b.text = "%s\n%s" % [u.title, _cost_text(u)]
		b.tooltip_text = u.description
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = BTN_SIZE
		b.size = BTN_SIZE
		b.position = _pos[u.id]
		b.clip_text = true
		b.focus_mode = Control.FOCUS_NONE  # otherwise Tab is eaten by the focused button
		b.add_theme_font_size_override("font_size", 20)

		# Place a dedicated TextureRect at the exact pixel size you want
		if "icon" in u and u.icon != null:
			var icon_rect := TextureRect.new()
			icon_rect.texture = u.icon
			icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon_rect.size = Vector2(icon_size, icon_size)
			icon_rect.position = Vector2(8, (BTN_SIZE.y - icon_size) * 0.5)
			icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(icon_rect)

			# Push the button's text to the right of the icon so they don't overlap
			for style_name in ["normal", "hover", "pressed", "disabled"]:
				var sb := b.get_theme_stylebox(style_name).duplicate() as StyleBox
				sb.content_margin_left = icon_size + 18.0
				b.add_theme_stylebox_override(style_name, sb)

		b.pressed.connect(func(): UpgradeManager.purchase_upgrade(u, UpgradeManager.resources))
		add_child(b)
		_buttons[u.id] = b
		
	UpgradeManager.upgrade_unlocked.connect(func(_u): _refresh())
	UpgradeManager.resources_changed.connect(_refresh)
	_refresh()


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


# Column = how deep the upgrade is in its chain.
# Row = a parent sits level with its child, or centred between several children,
# so the lines stay straight even with lots of upgrades.
func _compute_layout() -> void:
	var children := {}
	for u in upgrades:
		children[u.id] = []
	for u in upgrades:
		for p in u.prerequisites:
			if children.has(p.id):
				children[p.id].append(u)

	var rows := {}
	_next_row = 0.0
	for u in upgrades:
		_assign_row(u, children, rows)

	for u in upgrades:
		var col := _depth_of(u)
		_pos[u.id] = ORIGIN + Vector2(col * (BTN_SIZE.x + GAP.x), rows[u.id] * (BTN_SIZE.y + GAP.y))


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


func _depth_of(u: UpgradeResource) -> int:
	var d := 0
	for p in u.prerequisites:
		d = maxi(d, _depth_of(p) + 1)
	return d


func _cost_text(u: UpgradeResource) -> String:
	var parts: Array[String] = []
	for res in u.resource_costs:
		parts.append("%s %s" % [u.resource_costs[res], res])
	return "Cost: " + ", ".join(parts)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_TAB:
			visible = not visible


func _refresh() -> void:
	for u in upgrades:
		var b: Button = _buttons[u.id]
		b.visible = _is_visible_in_tree(u)
		var owned: bool = UpgradeManager.is_unlocked(u)
		b.disabled = owned or not UpgradeManager.can_unlock(u, UpgradeManager.resources)
		b.modulate = Color.LIME_GREEN if owned else Color.WHITE
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.55))   # dims the game so the tree is readable
	for u in upgrades:
		if not _buttons.has(u.id) or not _buttons[u.id].visible:
			continue
		for p in u.prerequisites:
			if _buttons.has(p.id) and _buttons[p.id].visible:
				var from: Vector2 = _pos[p.id] + Vector2(BTN_SIZE.x, BTN_SIZE.y / 2)
				var to: Vector2 = _pos[u.id] + Vector2(0, BTN_SIZE.y / 2)
				var c := Color.LIME_GREEN if UpgradeManager.is_unlocked(p) else Color.GRAY
				draw_line(from, to, c, 4.0)
