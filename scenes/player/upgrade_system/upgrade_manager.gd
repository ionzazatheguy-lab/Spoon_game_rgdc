# upgrade_manager.gd
class_name upgrade_manager
extends Node

signal upgrade_unlocked(upgrade: UpgradeResource)

@export var player_stats: PlayerStats

# Track unlocked IDs using a Dictionary or Set
var unlocked_upgrade_ids: Dictionary = {}

func is_unlocked(upgrade: UpgradeResource) -> bool:
	return unlocked_upgrade_ids.has(upgrade.id)

func can_unlock(upgrade: UpgradeResource, player_resources: Dictionary) -> bool:
	if is_unlocked(upgrade):
		return false
		
	# Check prerequisites
	for prereq in upgrade.prerequisites:
		if not is_unlocked(prereq):
			return false
			
	# Check resource costs
	for res in upgrade.resource_costs:
		var required_amount = upgrade.resource_costs[res]
		var current_amount = player_resources.get(res, 0)
		if current_amount < required_amount:
			return false
			
	return true

func purchase_upgrade(upgrade: UpgradeResource, player_resources: Dictionary) -> bool:
	if not can_unlock(upgrade, player_resources):
		return false
		
	# Deduct resources
	for res in upgrade.resource_costs:
		player_resources[res] -= upgrade.resource_costs[res]
		
	# Mark unlocked and apply stats
	unlocked_upgrade_ids[upgrade.id] = true
	player_stats.apply_upgrade(upgrade)
	
	upgrade_unlocked.emit(upgrade)
	return true
