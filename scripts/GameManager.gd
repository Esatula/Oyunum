extends Node

# Global state variables
var current_step: int = 0
var has_examined_patient: bool = false
var is_bag_open: bool = false

# Signals to notify other parts of the game
signal tool_selected(tool_name: String)
signal game_over(reason: String)
signal level_completed

func _ready():
	print("GameManager Initialized")

func reset_state():
	current_step = 0
	has_examined_patient = false
	is_bag_open = false

var last_level_scene: String = ""
var current_score = {
	"stars": 0,
	"feedback": []
}

# Temporary tracking for multi-scene levels (like Ch1: Main -> Treatment)
var temp_mistakes: Array = []
var temp_mistake_count: int = 0

func reset_level_stats():
	temp_mistakes.clear()
	temp_mistake_count = 0

func check_victory_condition(selection: String):
	if selection == "wash_bandage":
		emit_signal("level_completed")
		return true
	else:
		return false

func complete_level(stars: int, feedback: Array):
	current_score["stars"] = stars
	current_score["feedback"] = feedback
	last_level_scene = get_tree().current_scene.scene_file_path
	
	# Save Progress
	# Determine Map Key based on scene path or manual mapping
	var map_key = "unknown"
	if "main.tscn" in last_level_scene or "Treatment.tscn" in last_level_scene:
		map_key = "chapter_1"
	elif "Chapter2.tscn" in last_level_scene:
		map_key = "chapter_2"
	elif "Chapter3.tscn" in last_level_scene:
		map_key = "chapter_3"
		
	if map_key != "unknown":
		SaveManager.save_level_stars(map_key, stars)
	
	
	# Load Result Scene
	get_tree().change_scene_to_file("res://scenes/LevelResult.tscn")

# UI Animation Helper
func setup_ui_animations(root_node: Node):
	# Recursively find all buttons
	var buttons = find_buttons_recursive(root_node)
	for btn in buttons:
		# Set pivot to center for nice scaling
		btn.pivot_offset = btn.size / 2
		
		# Connect Mouse Signals
		if not btn.mouse_entered.is_connected(_on_btn_mouse_entered.bind(btn)):
			btn.mouse_entered.connect(_on_btn_mouse_entered.bind(btn))
		
		if not btn.mouse_exited.is_connected(_on_btn_mouse_exited.bind(btn)):
			btn.mouse_exited.connect(_on_btn_mouse_exited.bind(btn))
			
		if not btn.button_down.is_connected(_on_btn_down.bind(btn)):
			btn.button_down.connect(_on_btn_down.bind(btn))
			
		if not btn.button_up.is_connected(_on_btn_up.bind(btn)):
			btn.button_up.connect(_on_btn_up.bind(btn))

func find_buttons_recursive(node: Node) -> Array:
	var list = []
	if node is Button or node is TextureButton:
		list.append(node)
	
	for child in node.get_children():
		list.append_array(find_buttons_recursive(child))
	return list

func _on_btn_mouse_entered(btn: Control):
	var tween = btn.create_tween()
	tween.tween_property(btn, "scale", Vector2(1.05, 1.05), 0.1)

func _on_btn_mouse_exited(btn: Control):
	var tween = btn.create_tween()
	tween.tween_property(btn, "scale", Vector2(1.0, 1.0), 0.1)

func _on_btn_down(btn: Control):
	var tween = btn.create_tween()
	tween.tween_property(btn, "scale", Vector2(0.95, 0.95), 0.05)

func _on_btn_up(btn: Control):
	var tween = btn.create_tween()
	tween.tween_property(btn, "scale", Vector2(1.05, 1.05), 0.05) # Return to hover scale
