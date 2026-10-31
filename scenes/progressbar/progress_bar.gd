extends TextureProgressBar

@export var target_lifetime_sugar := 1000
var _ended := false

@onready var label: Label = $Label

func _ready() -> void:
	max_value = target_lifetime_sugar
	min_value = 0
	value = 0


func _process(_delta: float) -> void:
	var lifetime_sugar: int = UpgradeManager.sugar_earned()

	value = minf(lifetime_sugar, target_lifetime_sugar)
	var ratio := (value - min_value) / maxf(max_value - min_value, 0.001)

	if label != null:
		label.modulate.a = clampf(ratio / 0.2, 0.0, 1.0)

	# Trigger the ending cinematic only once per run when reaching the goal.
	# `ending_seen` is saved, so loading a finished save keeps playing instead of replaying it.
	if not _ended and not UpgradeManager.ending_seen and lifetime_sugar >= target_lifetime_sugar:
		_ended = true
		GameFlow.end_game()
