
extends TextureProgressBar

@export var target_lifetime_sugar := 1000
var _ended := false

func _ready() -> void:
	max_value = target_lifetime_sugar
	min_value = 0
	value = 0


func _process(_delta: float) -> void:
	var lifetime_sugar: int = UpgradeManager.sugar_earned()

	# The bar now shows lifetime progress, not spendable sugar.
	value = minf(lifetime_sugar, target_lifetime_sugar)

	if not _ended and lifetime_sugar >= target_lifetime_sugar:
		_ended = true
		GameFlow.end_game()
