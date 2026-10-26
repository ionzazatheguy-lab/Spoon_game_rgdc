extends TextureProgressBar

@export var target_lifetime_sugar := 500 #win condition
var sugarcubes = 0
var _ended := false

func _process(delta: float) -> void:
	var current_sugar = UpgradeManager.resources.get("sugar", 0)
	if sugarcubes != current_sugar:
		sugarcubes = current_sugar
		value = sugarcubes

	# Check if lifetime sugar has reached the win condition
	if not _ended:
		var lifetime_sugar = UpgradeManager.lifetime_resources.get("sugar", 0)
		if lifetime_sugar >= target_lifetime_sugar:
			_ended = true
			GameFlow.end_game()
