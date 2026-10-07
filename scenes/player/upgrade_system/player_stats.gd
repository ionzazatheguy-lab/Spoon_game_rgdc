class_name PlayerStats
extends Resource


@export var move_speed: float = 200.0
@export var holding_capacity: int = 10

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
	stats_changed.emit()
