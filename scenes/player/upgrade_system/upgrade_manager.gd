class_name UpgradeManagerScript
extends Node

signal upgrade_unlocked(upgrade: UpgradeResource)
signal resources_changed
## Emitted when everything earned is wiped or reloaded (new game, load). Anything that
## shows progress (the spoon's skin, HUD...) should refresh itself from this.
signal progress_reset

const SAVE_PATH := "user://savegame.json"   # works on desktop AND in the itch.io web build
const SAVE_VERSION := 1

var player_stats: PlayerStats
var unlocked_upgrade_ids: Dictionary = {}
var resources: Dictionary = { "sugar": 0 }
## Everything ever gained. Spending doesn't lower it. The second upgrade tab unlocks from this.
var lifetime_resources: Dictionary = { "sugar": 0 }
## True once this run has reached the ending. It is stored in the save file, so the ending plays
## ONCE and "Continue" afterwards puts you back in the game instead of replaying it.
var ending_seen := false
## Saves written before `ending_seen` existed: if they are already past this much sugar, the
## player did finish the game, so they count as "seen" too (otherwise they'd be stuck in a loop).
const LEGACY_GOAL_SUGAR := 1000
var _catalog: Dictionary = {}   # id -> UpgradeResource, filled by the upgrade tree


func add_resource(res: String, amount: int) -> void:
	resources[res] = resources.get(res, 0) + amount
	if amount > 0:
		lifetime_resources[res] = lifetime_resources.get(res, 0) + amount
	resources_changed.emit()


## Total sugar gained so far (what the second tab checks).
func sugar_earned() -> int:
	return int(lifetime_resources.get("sugar", 0))


func is_unlocked(upgrade: UpgradeResource) -> bool:
	return unlocked_upgrade_ids.has(upgrade.id)


func can_unlock(upgrade: UpgradeResource, player_resources: Dictionary) -> bool:
	if is_unlocked(upgrade):
		return false
	for prereq in upgrade.prerequisites:
		if not is_unlocked(prereq):
			return false
	for res in upgrade.resource_costs:
		if player_resources.get(res, 0) < upgrade.resource_costs[res]:
			return false
	return true


func purchase_upgrade(upgrade: UpgradeResource, player_resources: Dictionary) -> bool:
	if player_stats == null or not can_unlock(upgrade, player_resources):
		return false
	for res in upgrade.resource_costs:
		player_resources[res] -= upgrade.resource_costs[res]
	unlocked_upgrade_ids[upgrade.id] = true
	player_stats.apply_upgrade(upgrade)
	upgrade_unlocked.emit(upgrade)
	resources_changed.emit()
	return true


# ------------------------------------------------------------------ saving

## The upgrade tree calls this so we can turn saved ids back into upgrades.
func register_upgrades(list: Array[UpgradeResource]) -> void:
	for u in list:
		_catalog[u.id] = u


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


## Wipes the save file (New Game).
func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(SAVE_PATH)


## Forgets everything earned so far, so a new run starts from zero.
func reset_progress() -> void:
	resources = { "sugar": 0 }
	lifetime_resources = { "sugar": 0 }
	ending_seen = false
	unlocked_upgrade_ids.clear()
	resources_changed.emit()
	progress_reset.emit()


## The upgrade ids stored in the save file on disk (empty if there is no save).
## The main menu uses this so its spoon matches what Continue would load.
func saved_upgrade_ids() -> Dictionary:
	var ids := {}
	if not has_save():
		return ids
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return ids
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		for id in parsed.get("upgrades", []):
			ids[str(id)] = true
	return ids


func save_game() -> bool:
	var data := {
		"version": SAVE_VERSION,
		"resources": resources,
		"lifetime_resources": lifetime_resources,
		"ending_seen": ending_seen,
		"upgrades": unlocked_upgrade_ids.keys(),   # keeps purchase order
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_error("Save failed: %s" % error_string(FileAccess.get_open_error()))
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()   # on the web, closing the file is what writes it to the browser's storage
	return true


## Call once at the start of the game, after the player and upgrade tree exist.
func load_game() -> bool:
	if not has_save():
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("Save file is damaged, starting fresh.")
		return false

	resources = { "sugar": 0 }
	var saved_res: Dictionary = parsed.get("resources", {})
	for k in saved_res:
		resources[k] = int(saved_res[k])   # JSON stores numbers as floats

	lifetime_resources = { "sugar": 0 }
	var saved_lifetime: Dictionary = parsed.get("lifetime_resources", {})
	for k in saved_lifetime:
		lifetime_resources[k] = int(saved_lifetime[k])

	ending_seen = bool(parsed.get("ending_seen", false))
	if not parsed.has("ending_seen") and sugar_earned() >= LEGACY_GOAL_SUGAR:
		ending_seen = true   # an old save from after the finish: don't replay the ending

	unlocked_upgrade_ids.clear()
	progress_reset.emit()   # drops anything left over from a previous run before the save is applied
	for id in parsed.get("upgrades", []):
		var u: UpgradeResource = _catalog.get(id)
		if u == null:
			push_warning("Saved upgrade '%s' no longer exists, skipping." % id)
			continue
		unlocked_upgrade_ids[u.id] = true
		if player_stats != null:
			player_stats.apply_upgrade(u)
		upgrade_unlocked.emit(u)
	resources_changed.emit()
	return true
