extends Control

@export var upgrades: Array[UpgradeResource] = []
@export var debug_keys := true  # G = +5 sugar. Turn off when the game is done.

const BTN_SIZE := Vector2(260, 90)
const GAP := Vector2(80, 30)
const ORIGIN := Vector2(150, 150)

var _buttons := {}
var _pos := {}

func _ready() -> void:
	visible = false
	UpgradeManager.register_upgrades(upgrades)   # lets the save file find upgrades by id
	_compute_layout()
	for u in upgrades:
		var b := Button.new()
		b.text = "%s\n%s" % [u.title, _cost_text(u)]
		b.tooltip_text = u.description
		b.custom_minimum_size = BTN_SIZE
		b.size = BTN_SIZE
		b.position = _pos[u.id]
		b.clip_text = true
		b.focus_mode = Control.FOCUS_NONE  # otherwise Tab is eaten by the focused button
		b.add_theme_font_size_override("font_size", 22)
		b.pressed.connect(func(): UpgradeManager.purchase_upgrade(u, UpgradeManager.resources))
		add_child(b)
		_buttons[u.id] = b
	UpgradeManager.upgrade_unlocked.connect(func(_u): _refresh())
	UpgradeManager.resources_changed.connect(_refresh)
	_refresh()

# Column = how deep the upgrade is in the chain. Row = order within that column.
func _compute_layout() -> void:
	var depth := {}
	for u in upgrades:
		depth[u.id] = _depth_of(u)
	var rows_used := {}
	for u in upgrades:
		var col: int = depth[u.id]
		var row: int = rows_used.get(col, 0)
		rows_used[col] = row + 1
		_pos[u.id] = ORIGIN + Vector2(col * (BTN_SIZE.x + GAP.x), row * (BTN_SIZE.y + GAP.y))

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
		elif debug_keys and event.keycode == KEY_G:
			UpgradeManager.add_resource("sugar", 5)

func _refresh() -> void:
	for u in upgrades:
		var b: Button = _buttons[u.id]
		var owned := UpgradeManager.is_unlocked(u)
		b.disabled = owned or not UpgradeManager.can_unlock(u, UpgradeManager.resources)
		b.modulate = Color.LIME_GREEN if owned else Color.WHITE
	queue_redraw()

func _draw() -> void:
	for u in upgrades:
		for p in u.prerequisites:
			if _buttons.has(p.id) and _buttons.has(u.id):
				var from: Vector2 = _pos[p.id] + Vector2(BTN_SIZE.x, BTN_SIZE.y / 2)
				var to: Vector2 = _pos[u.id] + Vector2(0, BTN_SIZE.y / 2)
				var c := Color.LIME_GREEN if UpgradeManager.is_unlocked(p) else Color.GRAY
				draw_line(from, to, c, 4.0)
