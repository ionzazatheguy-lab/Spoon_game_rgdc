# upgrade_manager.gd
class_name upgrade_manager
extends Node

signal upgrade_unlocked(upgrade: UpgradeResource)

var player_stats: PlayerStats 
var sugar_speed = 250.0

var resources: Dictionary = {
	"gold": 10
	
}

var unlocked_upgrade_ids: Dictionary = {}
var current_sugarcubes = []
var sugarcubes_rejected = []

func _ready() -> void:
	_start_condition_checker()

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
	print("purchase called: ", upgrade.id, " can_unlock: ", can_unlock(upgrade, player_resources))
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
	
	
func add_suagarcube(sugarcube:Node2D):
	if player_stats.holding_capacity > len(current_sugarcubes):
		current_sugarcubes.append(sugarcube)
		return true
	else:
		return false
	
func inventory_checker() -> void:
	# FIX: Prevent crash if player_stats hasn't been registered yet
	if not player_stats:
		return
		
	while current_sugarcubes.size() > player_stats.holding_capacity:
		var rejected_cube: Node2D = current_sugarcubes.pop_back()
		if is_instance_valid(rejected_cube):
			sugarcubes_rejected.append(rejected_cube)
			if rejected_cube.get_parent():
				rejected_cube.get_parent().remove_child(rejected_cube)
		
		
func _start_condition_checker() -> void:
	while is_inside_tree():
		inventory_checker()
		await get_tree().create_timer(0.1).timeout

func register_player_stats(stats: PlayerStats) -> void:
	player_stats = stats
