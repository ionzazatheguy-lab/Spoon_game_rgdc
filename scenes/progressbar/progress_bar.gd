extends TextureProgressBar

var lifetime_sugarcubes = 0

func _process(delta: float) -> void:
	if lifetime_sugarcubes == UpgradeManager.lifetime_resources["sugar"]:
		return
	lifetime_sugarcubes = UpgradeManager.lifetime_resources["sugar"]
	value = lifetime_sugarcubes
