class_name Pond
extends Area2D


@export var lines: Array[DialogueItem_step_1] = []
@export var start_line := 0
@export_group("Triggers")
@export var auto_talk_delay := -1.0
@export var talk_on_body_enter := false
@export var talk_on_click := false

@export_group("Behaviors")
@export var talk_once := true
@export var pause_game := false

var _dialog: Control
var _talking := false
var _has_talked := false

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	input_event.connect(_on_input_event)
	if auto_talk_delay >= 0.0:
		await get_tree().create_timer(auto_talk_delay,false).timeout
		talk()




func talk() ->void:
	if _talking or (talk_once and _has_talked):
		return
	_dialog = get_tree().get_first_node_in_group("dialog")
	if _dialog == null or _dialog.visible:
		return
	_talking = true
	_has_talked = true
	if pause_game:
		get_tree().paused = true
		
	_dialog.dialog_finished.connect(_on_dialog_finished, CONNECT_ONE_SHOT)
	_dialog.start(lines, start_line)
	
	
func _on_dialog_finished() ->void:
	_talking = false
	if pause_game:
		get_tree().paused = false
func _on_body_entered(_body: Node2D) -> void:
	if talk_on_body_enter:
		talk()
		
		
func _on_input_event(_vp: Node, event: InputEvent, _shape: int) -> void:
	if talk_on_click and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		talk()
