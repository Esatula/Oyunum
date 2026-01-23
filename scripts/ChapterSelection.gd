extends Control
	
@onready var chapter1_stars = $VBoxContainer/GridContainer/Chapter1Button/StarsContainer
@onready var chapter2_stars = $VBoxContainer/GridContainer/Chapter2Button/StarsContainer

@onready var chapter3_stars = $VBoxContainer/GridContainer/Chapter3Button/StarsContainer

# Use Star Texture from resources or load it
var star_texture = preload("res://assets/star.png")

func _ready():
	GameManager.setup_ui_animations(self)
	update_star_display("chapter_1", chapter1_stars)
	update_star_display("chapter_2", chapter2_stars)
	update_star_display("chapter_3", chapter3_stars)

func update_star_display(chapter_key: String, container: HBoxContainer):
	var stars_earned = SaveManager.get_level_stars(chapter_key)
	
	for i in range(container.get_child_count()):
		var star_node = container.get_child(i)
		star_node.texture = star_texture # Ensure texture is assigned
		
		# Assuming children 0,1,2 map to star 1,2,3
		# 0 < stars (if stars=1, i=0 is true. if stars=0, i=0 is false)
		if i < stars_earned:
			star_node.modulate = Color(1, 1, 0) # Yellow
		else:
			star_node.modulate = Color(0.2, 0.2, 0.2) # Dark/Grey

func _on_chapter_1_pressed():
	# Explicitly accessing AudioManager singleton since it's an autoload
	if AudioManager:
		AudioManager.play_click()
	get_tree().change_scene_to_file("res://scenes/main.tscn")

func _on_chapter_2_pressed():
	if AudioManager:
		AudioManager.play_click()
	get_tree().change_scene_to_file("res://scenes/Chapter2.tscn")

func _on_chapter_3_pressed():
	if AudioManager:
		AudioManager.play_click()
	get_tree().change_scene_to_file("res://scenes/Chapter3.tscn")

func _on_back_pressed():
	if AudioManager:
		AudioManager.play_click()
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
