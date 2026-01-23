extends Node2D

# State Enums
enum ObstructionType { PARTIAL, FULL }
enum GameState { INTRO, DIAGNOSIS, ACTION, RESULT }

# Variables
var current_obstruction: ObstructionType
var current_state: GameState = GameState.INTRO
var time_left: float = 30.0
var success_hits: int = 0
var required_hits: int = 9
var is_game_active: bool = true
var is_qte_active: bool = false
var mistakes: Array = [] # Track string errors
var mistake_count: int = 0

# Rhyhm Game Variables
var note_speed: float = 300.0
var spawn_timer: float = 0.0
var spawn_interval: float = 1.5
var active_notes: Array = []

# Nodes
@onready var patient_sprite = $PatientSprite
@onready var timer_label = $UI/TimerLabel
@onready var feedback_label = $UI/FeedbackLabel
@onready var rhythm_container = $UI/RhythmContainer
@onready var target_zone = $UI/RhythmContainer/TargetZone
@onready var buttons_container = $UI/ButtonsContainer
@onready var intro_panel = $UI/IntroPanel
@onready var qte_button = $UI/QTEButton

# Preload Note Visual (Simple color rect for now)
# We will create this dynamically or resource
# Preload Note Visual (Simple color rect for now)
# We will create this dynamically or resource
var note_scene_resource = null 

# Textures
var tex_h0 = preload("res://assets/heimlich0.png")
var tex_h1 = preload("res://assets/heimlich1.png")
var tex_h2 = preload("res://assets/heimlich2.png")

func _ready():
	randomize()
	init_scenario()
	GameManager.setup_ui_animations(self)

func init_scenario():
	# Always Full Obstruction as per new design
	current_obstruction = ObstructionType.FULL
	feedback_label.text = "Hasta hiç nefes alamıyor! Elleri boğazında."
	
	# Initial UI State
	rhythm_container.visible = false
	buttons_container.visible = false
	intro_panel.visible = true
	patient_sprite.visible = false
	patient_sprite.texture = tex_h0 # Ensure initial texture is correct
	
	is_game_active = true
	time_left = 30.0

func _on_intro_investigate_pressed():
	# Transition from Intro to Diagnosis
	current_state = GameState.DIAGNOSIS
	intro_panel.visible = false
	patient_sprite.visible = true
	buttons_container.visible = true
	
	# Transition to heimlich1 (action ready state)? 
	# User said "heimlich0 hastayı gördüğümüz ilk an için".
	# Use h0 for diagnosis, then h1 for action?
	# Let's keep h0 for diagnosis, swap to h1 when Action starts if it's Heimlich.
	time_left = 30.0

func _process(delta):
	if !is_game_active: return
	
	# Time Management
	# Time Management
	if current_state != GameState.INTRO:
		time_left -= delta
	timer_label.text = "Süre: %.1f" % time_left
	
	# Patient Visuals (Turning Purple)
	# Modulate from White (1,1,1) to Purple (0.5, 0, 0.5) roughly
	var progress = 1.0 - (time_left / 30.0)
	var red = lerp(1.0, 0.5, progress)
	var green = lerp(1.0, 0.0, progress)
	var blue = lerp(1.0, 0.8, progress)
	if patient_sprite:
		patient_sprite.modulate = Color(red, green, blue)
	
	if time_left <= 0:
		game_over("Hasta bilincini kaybetti!")

	# Rhythm Game Logic (if active)
	if current_state == GameState.ACTION and current_obstruction == ObstructionType.FULL:
		process_rhythm_game(delta)

func process_rhythm_game(delta):
	# Don't process rhythm if QTE is active
	if is_qte_active: return 
	
	spawn_timer -= delta
	if spawn_timer <= 0:
		spawn_note()
		spawn_timer = spawn_interval
	
	# Move notes
	for note in active_notes:
		if is_instance_valid(note):
			note.position.y -= note_speed * delta
			# Remove if off screen
			if note.position.y < -50:
				note.queue_free()
				active_notes.erase(note)
				feedback_label.text = "Kaçırdın!"
				mistake_count += 1
		else:
			active_notes.erase(note)

func spawn_note():
	# Create Styled Note
	var note = Panel.new()
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.2, 0.9, 0.2) # Bright Green
	style.corner_radius_top_left = 5
	style.corner_radius_top_right = 5
	style.corner_radius_bottom_right = 5
	style.corner_radius_bottom_left = 5
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.border_color = Color(1, 1, 1)
	note.add_theme_stylebox_override("panel", style)
	
	note.custom_minimum_size = Vector2(80, 25)
	note.size = Vector2(80, 25)
	
	rhythm_container.add_child(note)
	# Start from bottom of container (Container Height is 400)
	var spawn_y = 400.0
	var center_x = (rhythm_container.size.x - note.size.x) / 2
	note.position = Vector2(center_x, spawn_y) 
	active_notes.append(note)

func _input(event):
	if !is_game_active: return
	if is_qte_active: return # Block rhythm input during QTE
	
	if current_state == GameState.ACTION and current_obstruction == ObstructionType.FULL:
		if event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed):
			check_hit()

func check_hit():
	var hit = false
	for note in active_notes:
		# Simple collision check: Y distance check
		var distance = abs(note.position.y - target_zone.position.y)
		if distance < 40: # Increased tolerance a bit for moving target
			hit = true
			note.queue_free()
			active_notes.erase(note)
			
			handle_success_hit()
			break
	
	if !hit:
		feedback_label.text = "Erken/Geç Bastın!"
		mistake_count += 1

func handle_success_hit():
	success_hits += 1
	feedback_label.text = "Başarılı! (%d/%d)" % [success_hits, required_hits]
	
	shake_camera()
	play_heimlich_anim()
	
	if success_hits >= required_hits:
		win_game()
	else:
		# Advanced Mechanics
		move_target_zone()
		
		# Every 3 hits -> QTE
		if success_hits % 3 == 0:
			trigger_qte()

func move_target_zone():
	# Random Y position within RhythmContainer (height approx 400 total, -200 to 200 relative to center)
	# Container is Anchor Right, so local Y is 0 to 400 roughly? 
	# Let's check scene structure. TargetZone is ColorRect inside Panel.
	# Random Y position within RhythmContainer 
	# Keep in upper 3/4 to allow reaction time from bottom spawn (400)
	# Range: 50 to 300
	var new_y = randf_range(50.0, 300.0)
	target_zone.position.y = new_y

func trigger_qte():
	is_qte_active = true
	is_game_active = false # Pause main game/timer/notes?
	# Or keep timer running but pause notes? User said "Time Pressure: Patient turns purple...".
	# If we pause game_active, timer stops. We probably want timer to continue.
	# Let's keep is_game_active true but prevent note spawning or clicking?
	# "Ritim barı üzerinde değişecek" -> notes keep flowing? No, usually Pause flow for QTE.
	
	current_state = GameState.DIAGNOSIS # Temporary state switch or just flag?
	# Let's use flag to block rhythm input.
	
	rhythm_container.visible = false # Hide rhythm temporaily
	qte_button.visible = true
	
	# Random Position
	var viewport_size = get_viewport_rect().size
	var qte_x = randf_range(50, viewport_size.x - 300)
	var qte_y = randf_range(50, viewport_size.y - 150)
	qte_button.position = Vector2(qte_x, qte_y)
	
	feedback_label.text = "HIZLI! ÖKSÜRMESİNİ SAĞLA!"

func _on_qte_cough_pressed():
	if !is_qte_active: return
	
	is_qte_active = false
	is_game_active = true # RESUME GAME
	qte_button.visible = false
	rhythm_container.visible = true
	current_state = GameState.ACTION
	
	feedback_label.text = "DEVAM ET!"

func shake_camera():
	# Simple visual feedback
	var original_pos = position
	var tween = get_tree().create_tween()
	tween.tween_property(self, "position", original_pos + Vector2(5, 0), 0.05)
	tween.tween_property(self, "position", original_pos - Vector2(5, 0), 0.05)
	tween.tween_property(self, "position", original_pos, 0.05)

func play_heimlich_anim():
	if patient_sprite:
		patient_sprite.texture = tex_h2 # Swap to Success Heimlich
		
		# Simulate squeeze by scaling/squashing
		var tween = get_tree().create_tween()
		tween.tween_property(patient_sprite, "scale", Vector2(0.65, 0.55), 0.1) # Squeeze (assuming base scale 0.6)
		tween.tween_property(patient_sprite, "scale", Vector2(0.6, 0.6), 0.1) # Return
		
		# Wait a bit then swap back to h1
		await get_tree().create_timer(0.3).timeout
		if current_state == GameState.ACTION: # Ensure we are still in game
			patient_sprite.texture = tex_h1

# Button Handlers
func _on_heimlich_pressed():
	# Correct choice (Always Full Obstruction now)
	start_rhythm_game()

func _on_water_pressed():
	# Wrong choice
	feedback_label.text = "HAYIR! Tıkanma durumunda su içirilmez!"
	mistake_count += 1
	mistakes.append("Yanlış Müdahale: Su İçirme")
	time_left -= 5.0

func _on_back_slap_pressed():
	# Wrong choice (in this context/myth)
	feedback_label.text = "Bu durumda yetersiz! Heimlich gerekli!"
	mistake_count += 1
	mistakes.append("Yanlış Müdahale: Sırta Vurma")
	time_left -= 5.0

func start_rhythm_game():
	current_state = GameState.ACTION
	buttons_container.visible = false
	rhythm_container.visible = true
	feedback_label.text = "Bar hedefteyken TIKLA!"
	if patient_sprite:
		patient_sprite.texture = tex_h1 # Swap to Idle Heimlich

func game_over(reason: String):
	is_game_active = false
	feedback_label.text = "KAYBETTİN: " + reason
	await get_tree().create_timer(3.0).timeout
	get_tree().change_scene_to_file("res://scenes/ChapterSelection.tscn")

func win_game():
	is_game_active = false
	feedback_label.text = "BAŞARDIN! Hasta kurtuldu."
	if patient_sprite:
		patient_sprite.modulate = Color(1, 1, 1) # Restore color
	
	await get_tree().create_timer(2.0).timeout
	
	# Calculate Stars
	var stars = 3
	var final_feedback = []
	
	if mistake_count > 0:
		stars -= 1
		final_feedback.append("Hatalı Basış/Seçim: " + str(mistake_count))
	
	if mistake_count > 3:
		stars = 1
		
	# Add any existing tracked string mistakes
	final_feedback.append_array(mistakes)
	
	GameManager.complete_level(stars, final_feedback)
