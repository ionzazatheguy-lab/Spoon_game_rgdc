class_name UpgradeResource

extends Resource



enum StatType { SPEED, HOLDING_CAPACITY, JUMP_HEIGHT, HARVEST_RATE }

@export var id: String
@export var title: String
@export_multiline var description: String
@export var icon: Texture2D

@export_group("Upgrade Logic")
@export var stat_to_upgrade: StatType
@export var increment_value: float = 10.0 # How much to add or multiply
@export var is_percentage: bool = false # Adds % or raw value

@export_group("Costs & Dependencies")
@export var resource_costs: Dictionary = { "gold": 10 }
@export var prerequisites: Array[UpgradeResource] = [] # Required prior upgrades

@export_group("Tree Layout")
@export var tree_position: Vector2
