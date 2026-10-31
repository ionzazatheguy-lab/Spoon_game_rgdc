class_name PlayerStats
extends Resource

signal stats_changed

@export var move_speed: float = 200.0
@export var holding_capacity: int = 10
@export var dash_speed: float = 800.0
@export var dash_duration: float = 0.2
@export var dash_cooldown: float = 1.0

@export_category("Abilities Unlocked")
@export var has_unlocked_dash: bool = false

@export_group("Cube catching")
@export var pickup_range_bonus: float = 0.0       # Long Reach: added to the player's pickup range
@export var scare_radius_reduction: float = 0.0   # Tiptoe: subtracted from the cubes' panic radius
@export var cube_speed_mult: float = 1.0          # Sweet Talk: 0.8 = cubes move 20% slower

@export_group("Economy")
@export var sugar_per_cube_bonus: int = 0         # Sweet Tooth: extra sugar for every cube fed
@export var spawn_rate_mult: float = 1.0          # Sugar Bloom: 1.5 = cubes appear 50% faster
@export var magnet_radius: float = 0.0            # Magnetic Field: cubes this close to the spoon are pulled in (0 = off)
@export var golden_cube_chance: float = 0.0       # Golden Sugar: 0.15 = 15% of new cubes spawn golden


func apply_upgrade(upgrade: UpgradeResource) -> void:
	print("apply_upgrade: ", upgrade.stat_to_upgrade, " +", upgrade.increment_value)
	var value = upgrade.increment_value

	match upgrade.stat_to_upgrade:
		UpgradeResource.StatType.SPEED:
			if upgrade.is_percentage:
				move_speed += move_speed * (value / 100.0)
			else:
				move_speed += value
		UpgradeResource.StatType.HOLDING_CAPACITY:
			if upgrade.is_percentage:
				holding_capacity += int(holding_capacity * (value / 100.0))
			else:
				holding_capacity += int(value)
		UpgradeResource.StatType.DASH:
			if has_unlocked_dash == false:
				has_unlocked_dash = true
			dash_speed += upgrade.dash_speed_increment
			dash_duration += upgrade.dash_duration_increment
			dash_cooldown += upgrade.dash_cooldown_increment
		UpgradeResource.StatType.PICKUP_RANGE:
			pickup_range_bonus += value
		UpgradeResource.StatType.SCARE_RADIUS:
			scare_radius_reduction += value
		UpgradeResource.StatType.CUBE_SPEED:
			# percentage, stacks multiplicatively: -20 twice = 0.8 * 0.8. Never below 30%.
			cube_speed_mult = maxf(cube_speed_mult * (1.0 + value / 100.0), 0.3)
		UpgradeResource.StatType.HARVEST_RATE:
			sugar_per_cube_bonus += int(value)
		UpgradeResource.StatType.SPAWN_RATE:
			spawn_rate_mult *= 1.0 + value / 100.0
		UpgradeResource.StatType.MAGNETIC_FIELD:
			magnet_radius += value
		UpgradeResource.StatType.GOLDEN_SUGAR:
			golden_cube_chance = clampf(golden_cube_chance + value / 100.0, 0.0, 1.0)

	stats_changed.emit()
