extends Control

@onready var stars_container = $StarsContainer
@onready var feedback_label = $FeedbackLabel
@onready var score_label = $ScoreLabel

func _ready():
	GameManager.setup_ui_animations(self)
	display_result()

func display_result():
	var stars = GameManager.current_score["stars"]
	var feedback_list = GameManager.current_score["feedback"]
	
	# Update Feedback Text
	var fb_text = ""
	for item in feedback_list:
		fb_text += "- " + item + "\n"
	
	if feedback_list.is_empty():
		fb_text = "Hata Yok! Mükemmel!"
		
	feedback_label.text = fb_text
	
	# Update Header based on stars
	match stars:
		1: score_label.text = "Tamamlandı"
		2: score_label.text = "İyi İş!"
		3: score_label.text = "MÜKEMMEL!"
		_: score_label.text = "Sonuç"
	
	# Update Stars
	# Assuming children 0,1,2 are TextureRects
	for i in range(3):
		var star_node = stars_container.get_child(i)
		if i < stars:
			star_node.modulate = Color(1, 1, 0) # Yellow for full
		else:
			star_node.modulate = Color(0.2, 0.2, 0.2) # Dark/Grey for empty

func _on_retry_pressed():
	if GameManager.last_level_scene != "":
		get_tree().change_scene_to_file(GameManager.last_level_scene)
	else:
		get_tree().change_scene_to_file("res://scenes/ChapterSelection.tscn")

func _on_menu_pressed():
	get_tree().change_scene_to_file("res://scenes/ChapterSelection.tscn")
