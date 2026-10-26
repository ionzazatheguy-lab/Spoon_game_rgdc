extends TextureProgressBar

var sugarcubes = 0

func _process(delta: float) -> void:
	if sugarcubes == UpgradeManager.resources["sugar"]:
		return
	sugarcubes = UpgradeManager.resources["sugar"]
	value = sugarcubes
