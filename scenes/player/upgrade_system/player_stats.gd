class_name PlayerStats
extends Resource


@export var move_speed: float = 200.0
@export var holding_capacity: int = 10
@export var dash_speed: float = 800.0
@export var dash_duration: float = 0.2
@export var dash_cooldown: float = 1.0

@export_category("Abilities Unlocked")
@export var has_unlocked_dash: bool = false

signal stats_changed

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
	stats_changed.emit()
