


class_name UpgradeNodeUI
extends TextureButton

signal selected(upgrade: UpgradeResource)

@export var upgrade_data: UpgradeResource

@onready var icon_rect: TextureRect = $icon
@onready var lock_overlay: Panel = $locked_overlay
@onready var purchased_overlay: Panel = $purchased_overlay

func _ready() -> void:
	pressed.connect(_on_pressed)
	if upgrade_data:
		setup(upgrade_data)

func setup(data: UpgradeResource) -> void:
	upgrade_data = data
	if data.icon:
		icon_rect.texture = data.icon

func update_state(is_unlocked: bool, can_buy: bool) -> void:
	disabled = is_unlocked or not can_buy
	
	if purchased_overlay:
		purchased_overlay.visible = is_unlocked
	if lock_overlay:
		lock_overlay.visible = not is_unlocked and not can_buy

func _on_pressed() -> void:
	print("pressed")
	selected.emit(upgrade_data)

	var ok := UpgradeManager.purchase_upgrade(upgrade_data, UpgradeManager.resources)
	print("purchase result: ", ok)
	if ok:
		update_state(true, false)
