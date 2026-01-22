extends Node

const SAVE_PATH = "user://savegame.save"

var save_data = {
	"chapter_stars": {} # Format: { "chapter_1": 3, "chapter_2": 1 }
}

func _ready():
	load_game()

func save_game():
	var file = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		var json_string = JSON.stringify(save_data)
		file.store_string(json_string)
		file.close()
		print("Game Saved")

func load_game():
	if not FileAccess.file_exists(SAVE_PATH):
		print("No save file found. Created new.")
		return # Use default data

	var file = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file:
		var json_string = file.get_as_text()
		var json = JSON.new()
		var parse_result = json.parse(json_string)
		
		if parse_result == OK:
			var loaded_data = json.get_data()
			# Merge loaded data carefully to avoid overwriting new fields if schema changes
			if loaded_data.has("chapter_stars"):
				save_data["chapter_stars"] = loaded_data["chapter_stars"]
			print("Game Loaded")
		else:
			print("JSON Parse Error: ", json.get_error_message())
		
		file.close()

func save_level_stars(level_key: String, stars: int):
	# Only overwrite if new score is better or equal (optional, usually users want best score)
	# For now, let's keep the HIGH SCORE logic
	# Check if existing score is higher
	if save_data["chapter_stars"].has(level_key):
		var current_best = save_data["chapter_stars"][level_key]
		if stars > current_best:
			save_data["chapter_stars"][level_key] = stars
			save_game()
	else:
		save_data["chapter_stars"][level_key] = stars
		save_game()

func get_level_stars(level_key: String) -> int:
	if save_data["chapter_stars"].has(level_key):
		return save_data["chapter_stars"][level_key]
	return 0 # Default to 0 stars if not played
