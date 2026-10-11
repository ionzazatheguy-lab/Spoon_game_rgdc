class_name UpgradeResource

extends Resource

enum StatType { SPEED, HOLDING_CAPACITY , DASH}

@export var id: String
@export var title: String
@export_multiline var description: String
@export var icon: Texture2D

@export_group("Upgrade Logic")
@export var stat_to_upgrade: StatType
@export var increment_value: float = 10.0 # How much to add or multiply
@export var is_percentage: bool = false # Adds % or raw value
@export var dash_speed_increment: float = 0.0
@export var dash_duration_increment: float = 0.0
@export var dash_cooldown_increment: float = 0.0


@export_group("Costs & Dependencies")
@export var resource_costs: Dictionary = { "gold": 10 }
@export var prerequisites: Array[UpgradeResource] = [] # Required prior upgrades

@export_group("Tree Layout")
@export var tree_position: Vector2

@export_group("Tree Position")
## Tier level (0 = base upgrade, 1 = requires tier 0, etc.)
@export var tier: int = 0
## Grid position inside the UI tree layout (X = column, Y = row)
@export var grid_position: Vector2i = Vector2i.ZERO
