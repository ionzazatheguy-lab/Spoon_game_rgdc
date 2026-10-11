extends Control


var upgrades_visible: bool = false

func _ready() -> void:
	# Start hidden
	set_upgrades_state(false)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("upgrade_tree"):
		upgrades_visible = !upgrades_visible
		set_upgrades_state(upgrades_visible)

func set_upgrades_state(show_nodes: bool) -> void:
	for child in get_children():
		if child.name.begins_with("upgrade_node_ui"):
			child.visible = show_nodes
			
			# Handle the child node if it's a button
			if child is BaseButton:
				child.disabled = !show_nodes
			
			if child is Control:
				child.mouse_filter = Control.MOUSE_FILTER_STOP if show_nodes else Control.MOUSE_FILTER_IGNORE
				
				# Handle any nested buttons inside sub-scenes
				for sub_child in child.find_children("*", "BaseButton", true, false):
					sub_child.disabled = !show_nodes
					sub_child.mouse_filter = Control.MOUSE_FILTER_STOP if show_nodes else Control.MOUSE_FILTER_IGNORE
