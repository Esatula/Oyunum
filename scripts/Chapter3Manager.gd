extends Node2D

# State Enums
enum GameState { 
	KS1_DISTANT,     # Distant view, Phone icon
	PHASE_1_CALL,    # Dialing 112
	KS2_APPROACH,    # Car door view
	KS3_EXTRACTION,  # Inside view (Extraction)
	KS4_CPR,         # Ground view (CPR)
	SUCCESS, 
	FAILURE 
}

# Global Systems
var current_state: GameState = GameState.KS1_DISTANT
var victim_health: float = 100.0
var time_left: float = 0.0 
var is_game_active: bool = true
var score: int = 0
var mistakes: Array = []
var mistake_count: int = 0

# Phase 1: Call Variables
var dialed_number: String = ""
var questions_answered: int = 0
var total_questions: int = 4
var current_question_index: int = 0

# Phase 2 UI (Extraction)
@onready var interactables = $Interactables

# Phase 2 State Tracking
var neck_stabilized: bool = false
var seatbelt_removed: bool = false
var extraction_hold_time: float = 0.0
var extraction_required_time: float = 2.0

# Phase 3: CPR Variables
var cpr_success_hits: int = 0
var cpr_required_hits: int = 15
var cpr_active_notes: Array = []
var cpr_spawn_timer: float = 0.0
var cpr_spawn_interval: float = 1.2
var cpr_note_speed: float = 350.0

# Nodes
@onready var bg_rect = $Background

# UI Nodes
@onready var intro_panel = $UI/IntroPanel
@onready var hud = $UI/HUD
@onready var health_bar = $UI/HUD/HealthLabel
@onready var timer_label = $UI/HUD/TimerLabel
@onready var feedback_label = $UI/HUD/FeedbackLabel
@onready var hud_phone_btn = $UI/HUD/PhoneButton

# Phase 1 UI
@onready var phone_panel = $UI/PhonePanel
@onready var dial_label = $UI/PhonePanel/DialDisplay/Label
@onready var question_panel = $UI/PhonePanel/QuestionPanel
@onready var question_text = $UI/PhonePanel/QuestionPanel/Label
@onready var answer_buttons = $UI/PhonePanel/QuestionPanel/Answers

# Phase 3 UI
@onready var cpr_panel = $UI/CPRPanel
@onready var rhythm_container = $UI/CPRPanel/RhythmContainer
@onready var target_zone = $UI/CPRPanel/RhythmContainer/TargetZone

# Background Textures
# Background Textures
# KS1: Distant accident
var bg_ks1 = preload("res://assets/chapter3/ks1.png") 
# KS2: Car Door Approach
var bg_ks2 = preload("res://assets/chapter3/ks2.png") 
# KS3: Inside (Extraction)
var bg_ks3 = preload("res://assets/chapter3/ks3.png") 
# KS4: CPR (Ground)
# KS4: CPR (Ground)
var bg_ks4 = preload("res://assets/chapter3/ks4.png")
var bg_cpr_idle = preload("res://assets/chapter3/ks4-kalpmasajı.png")
var bg_cpr_hit = preload("res://assets/chapter3/ks4-kalpmasajı-hit.png")

var note_texture = null

# Audio Streams
var sfx_door = preload("res://assets/chapter3/kapı-ac.mp3")
var sfx_seatbelt = preload("res://assets/chapter3/kemer.mp3")
var sfx_heartbeat = preload("res://assets/chapter3/kalp-atis.mp3")
var sfx_cpr_hit = preload("res://assets/chapter3/kalpmasajı.mp3")

# ... (Audio Players declarations same as before) ...
var player_door: AudioStreamPlayer
var player_seatbelt: AudioStreamPlayer
var player_heartbeat: AudioStreamPlayer
var player_cpr_hit: AudioStreamPlayer

func _ready():
	init_audio()
	init_level()
	GameManager.setup_ui_animations(self)

# ... (init_audio same as before) ...
func init_audio():
	player_door = create_sfx_player(sfx_door)
	player_seatbelt = create_sfx_player(sfx_seatbelt)
	player_heartbeat = create_sfx_player(sfx_heartbeat)
	player_cpr_hit = create_sfx_player(sfx_cpr_hit)
	
func create_sfx_player(stream):
	var p = AudioStreamPlayer.new()
	p.stream = stream
	add_child(p)
	return p

func init_level():
	current_state = GameState.KS1_DISTANT
	victim_health = 100.0
	is_game_active = true
	time_left = 60.0
	
	setup_ui_for_state(GameState.KS1_DISTANT)
	update_hud()

func setup_ui_for_state(state: GameState):
	# Hide all main containers first
	intro_panel.visible = false
	phone_panel.visible = false
	if interactables: 
		interactables.visible = false
		for child in interactables.get_children():
			child.visible = false 
			
	cpr_panel.visible = false
	hud.visible = true
	hud_phone_btn.visible = false
	
	match state:
		GameState.KS1_DISTANT:
			# Intro / Distant View
			if bg_ks1: bg_rect.texture = bg_ks1
			feedback_label.text = "KAZA VAR! HEMEN ARA!"
			hud_phone_btn.visible = true
			start_phone_shake()
			
		GameState.PHASE_1_CALL:
			stop_phone_shake()
			phone_panel.visible = true
			dial_label.text = ""
			dialed_number = ""
			question_panel.visible = false
			feedback_label.text = "ACİL DURUM! 112'yi ARA!"
			if bg_ks1: bg_rect.texture = bg_ks1
			hud_phone_btn.visible = false
			
		GameState.KS2_APPROACH:
			# Car Door View
			if bg_ks2: bg_rect.texture = bg_ks2
			feedback_label.text = "KAPI SIKIŞMIŞ! AÇMAK İÇİN ZORLA!"
			door_click_count = 0 
			if interactables:
				interactables.visible = true
				if has_node("Interactables/DoorArea"):
					$Interactables/DoorArea.visible = true
					start_door_cursor_blink()
					
		GameState.KS3_EXTRACTION: # Formerly Phase 2
			if bg_ks3: bg_rect.texture = bg_ks3
			feedback_label.text = "1. BOYNU SABİTLE\n2. KEMERİ ÇÖZ\n3. HASTAYI ÇEK (Tıkla)"
			if interactables:
				interactables.visible = true
				for child in interactables.get_children():
					if child.name in ["NeckArea", "SeatbeltArea", "BodyArea"]:
						child.visible = true
						if child.name == "BodyArea" and child.has_node("Label"):
							child.get_node("Label").text = "ÇEK (Tıkla)"
						
			neck_stabilized = false
			seatbelt_removed = false
			extraction_hold_time = 0.0
			
		GameState.KS4_CPR: 
			if bg_ks4: bg_rect.texture = bg_ks4
			feedback_label.text = "Hazırlanıyor..." # Will be overridden by logic
			cpr_panel.visible = false # Logic turns it on
			hud.visible = true

func _process(delta):
	if !is_game_active: return
	
	if current_state != GameState.KS1_DISTANT and current_state != GameState.SUCCESS and current_state != GameState.FAILURE:
		time_left -= delta
		update_hud()
		
		# Only enforce time limit strictly in CPR or critical phases if desired
		# For now maintain existing logic
		if time_left <= 0:
			apply_damage(2 * delta)
			feedback_label.text = "ZAMAN DOLUYOR!"
	
	if victim_health <= 0:
		fail_level("Yaralı kaybedildi.")
		
	if current_state == GameState.KS4_CPR:
		process_cpr_logic(delta)
	
	# Phase 2 Extraction Logic (Click to Extract)
	# Logic handled in _on_body_pressed now
	pass
							
# --- KS1 & Call Logic ---
func _on_hud_phone_pressed():
	if current_state == GameState.KS1_DISTANT:
		current_state = GameState.PHASE_1_CALL
		setup_ui_for_state(GameState.PHASE_1_CALL)

func complete_phase_1():
	feedback_label.text = "Ambulans yolda! Şimdi müdahale zamanı."
	await get_tree().create_timer(1.0).timeout
	current_state = GameState.KS2_APPROACH
	setup_ui_for_state(GameState.KS2_APPROACH)

# --- KS2 Logic ---
var door_click_count: int = 0
var door_required_clicks: int = 12

func _on_door_clicked():
	if current_state != GameState.KS2_APPROACH: return
	
	door_click_count += 1
	shake_camera()
	if player_door: player_door.play()
	
	# var remaining = door_required_clicks - door_click_count
	# feedback_label.text = "ZORLA! (%d Kere Daha)" % remaining
	
	if door_click_count >= door_required_clicks:
		feedback_label.text = "Kapı açılıyor..."
		if has_node("Interactables/DoorArea/ClickIcon"):
			$Interactables/DoorArea/ClickIcon.visible = false # Stop blinking
			
		await get_tree().create_timer(0.5).timeout
		current_state = GameState.KS3_EXTRACTION
		setup_ui_for_state(GameState.KS3_EXTRACTION)

# --- Visual Effects ---
# --- Visual Effects ---
func start_phone_shake():
	var tween = create_tween()
	tween.set_loops() # Infinite loop
	tween.tween_property(hud_phone_btn, "rotation_degrees", 5, 0.1)
	tween.tween_property(hud_phone_btn, "rotation_degrees", -5, 0.1)

func stop_phone_shake():
	hud_phone_btn.rotation_degrees = 0
	# Tween is killed automatically when node is freed or we can explicitly kill loops if we store reference, 
	# but simply resetting and letting state change hide the button is often enough. 
	# To be cleaner, we could kill active tweens on the button.
	# For now, visibility change usually handles user attention.

func start_door_cursor_blink():
	if has_node("Interactables/DoorArea/ClickIcon"):
		var icon = $Interactables/DoorArea/ClickIcon
		icon.visible = true
		var tween = create_tween()
		tween.set_loops()
		tween.tween_property(icon, "modulate:a", 0.2, 0.3)
		tween.tween_property(icon, "modulate:a", 1.0, 0.3)

# --- KS3 Extraction Logic ---
func _on_neck_clicked():
	if current_state != GameState.KS3_EXTRACTION: return
	if neck_stabilized: return
	neck_stabilized = true
	feedback_label.text = "BOYUN SABİTLENDİ."

func _on_seatbelt_clicked():
	if current_state != GameState.KS3_EXTRACTION: return
	if seatbelt_removed: return
	seatbelt_removed = true
	if player_seatbelt: player_seatbelt.play()
	feedback_label.text = "KEMER ÇÖZÜLDÜ."

func complete_ks3():
	feedback_label.text = "Yaralı çıkarıldı!"
	await get_tree().create_timer(1.0).timeout
	
	current_state = GameState.KS4_CPR
	setup_ui_for_state(GameState.KS4_CPR)
	
	# 1. Show Symptoms
	if bg_ks4: bg_rect.texture = bg_ks4
	feedback_label.text = "KONTROL: Bilinç Kapalı... Solunum Yok..."
	if player_heartbeat: player_heartbeat.play()
	
	await get_tree().create_timer(3.0).timeout
	
	# 2. Start CPR
	feedback_label.text = "KALP MASAJINA BAŞLA! (Ritmi Yakala)"
	if current_state == GameState.KS4_CPR:
		if bg_cpr_idle: bg_rect.texture = bg_cpr_idle
		cpr_panel.visible = true
		time_left = 40.0
		cpr_running = true

var cpr_running: bool = false

func trigger_cpr_animation():
	if bg_cpr_hit: bg_rect.texture = bg_cpr_hit
	await get_tree().create_timer(0.5).timeout
	if bg_cpr_idle and current_state == GameState.KS4_CPR: 
		bg_rect.texture = bg_cpr_idle

	
# --- KS4 CPR Logic ---
# (Existing CPR process_cpr_logic can handle KS4_CPR state check)
	
	# Legacy block removed

func update_hud():
	health_bar.text = "Sağlık: %d" % int(victim_health)
	timer_label.text = "Süre: %.1f" % max(0, time_left)
	if victim_health < 30:
		health_bar.modulate = Color(1, 0, 0)
	else:
		health_bar.modulate = Color(1, 1, 1)

func apply_damage(amount: float):
	victim_health -= amount
	shake_camera()

func shake_camera():
	var tween = get_tree().create_tween()
	tween.tween_property(self, "position", Vector2(randf_range(-5,5), randf_range(-5,5)), 0.05)
	tween.tween_property(self, "position", Vector2.ZERO, 0.05)

# --- PHASE 1: CALL 112 ---

func _on_numpad_pressed(num: String):
	if current_state != GameState.PHASE_1_CALL: return
	# ... (Keep existing dial logic)
	if question_panel.visible: return
	
	if dialed_number.length() < 3:
		dialed_number += num
		dial_label.text = dialed_number
		
	if dialed_number.length() == 3:
		if dialed_number == "112":
			start_call_questions()
		else:
			feedback_label.text = "YANLIŞ NUMARA! SADECE 112!"
			apply_damage(10)
			dialed_number = ""
			dial_label.text = ""
			await get_tree().create_timer(1.0).timeout
			feedback_label.text = "TEKRAR DENE (112)"

func _on_call_delete_pressed():
	dialed_number = ""
	dial_label.text = ""

func start_call_questions():
	question_panel.visible = true
	# Hide keypad and display
	if has_node("UI/PhonePanel/Numpad"):
		$UI/PhonePanel/Numpad.visible = false
	if has_node("UI/PhonePanel/DialDisplay"):
		$UI/PhonePanel/DialDisplay.visible = false
		
	current_question_index = 0
	show_next_question()

func show_next_question():
	# Simple predefined questions
	var questions = [
		{"q": "Olay Yeri neresi?", "a": ["Bilinmiyor", "Otoban 20.km", "Evimde"], "correct": 1},
		{"q": "Kaç yaralı var?", "a": ["1 Yaralı", "Çok kalabalık", "Bilmiyorum"], "correct": 0},
		{"q": "Yaralı bilinci açık mı?", "a": ["Evet konuşuyor", "Hayır, tepkisiz", "Uyuyor"], "correct": 1},
		{"q": "Yangın riski var mı?", "a": ["Araba dumanlı", "Yok", "Bilmiyorum"], "correct": 0}
	]
	
	if current_question_index >= questions.size():
		complete_phase_1()
		return
		
	var q_data = questions[current_question_index]
	question_text.text = q_data["q"]
	
	# Update buttons
	for i in range(answer_buttons.get_child_count()):
		var btn = answer_buttons.get_child(i)
		btn.text = q_data["a"][i]
		if btn.is_connected("pressed", _on_answer_pressed):
			btn.disconnect("pressed", _on_answer_pressed)
		btn.pressed.connect(_on_answer_pressed.bind(i == q_data["correct"]))

func _on_answer_pressed(is_correct: bool):
	if is_correct:
		feedback_label.text = "Doğru Bilgi Verildi."
		score += 10
	else:
		feedback_label.text = "Eksik/Yanlış Bilgi!"
		apply_damage(10)
		mistake_count += 1
		mistakes.append("Yanlış Çağrı Bilgisi")
	
	current_question_index += 1
	show_next_question()

# complete_phase_1 is already redefined above in the flow update
# but I need to make sure I don't leave the old one here.
# I will skip redefining complete_phase_1 here and assume the previous replacement handled the new function name logic or just keep it simple.
# Wait, I am replacing the existing logic block.
# I should ensure complete_phase_1 matches the new flow.


# Legacy Phase 2 blocks removed

func process_cpr_logic(delta):
	if !cpr_running: return
	
	cpr_spawn_timer -= delta
	if cpr_spawn_timer <= 0:
		spawn_cpr_note()
		cpr_spawn_timer = cpr_spawn_interval
	
	# Move notes LEFT
	for note in cpr_active_notes:
		if is_instance_valid(note):
			note.position.x -= cpr_note_speed * delta # Move LEFT
			if note.position.x + note.size.x < 0: # Off screen left
				note.queue_free()
				cpr_active_notes.erase(note)
				if has_node("UI/CPRPanel/RhythmContainer/CPRFeedback"):
					$"UI/CPRPanel/RhythmContainer/CPRFeedback".text = "Ritim Kaçtı!"
				apply_damage(5)
		else:
			cpr_active_notes.erase(note)

func spawn_cpr_note():
	# Create Spacebar Visual
	var note = Panel.new()
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.9, 0.9, 0.9)
	style.corner_radius_top_left = 5
	style.corner_radius_top_right = 5
	style.corner_radius_bottom_right = 5
	style.corner_radius_bottom_left = 5
	note.add_theme_stylebox_override("panel", style)
	
	note.custom_minimum_size = Vector2(120, 40)
	note.size = Vector2(120, 40)
	
	var lbl = Label.new()
	lbl.text = "" # User said just "spacebars will come", maybe text isn't needed or simple bar is enough. Let's keep it simple.
	# But maybe "SPACE" text helps? User: "space tuşuna basılınca".
	# Let's add a small line to look like a key.
	
	rhythm_container.add_child(note)
	
	# Start from Right Edge, Vertically Centered
	var spawn_y = (rhythm_container.size.y - note.size.y) / 2
	note.position = Vector2(rhythm_container.size.x, spawn_y) 
	cpr_active_notes.append(note)

func _input(event):
	if !is_game_active: return
	
	if current_state == GameState.KS4_CPR:
		if event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed):
			# Visual Feedback on Target Zone
			var style = target_zone.get_theme_stylebox("panel").duplicate()
			style.border_color = Color(1, 1, 1) # Flash White
			target_zone.add_theme_stylebox_override("panel", style)
			await get_tree().create_timer(0.1).timeout
			style.border_color = Color(0, 1, 0) # Back to Green
			target_zone.add_theme_stylebox_override("panel", style)
			
			check_cpr_hit()

func check_cpr_hit():
	var hit = false
	for note in cpr_active_notes:
		# Check HORIZONTAL distance to target zone
		var note_center = note.position.x + note.size.x / 2
		var target_center = target_zone.position.x + target_zone.size.x / 2
		var distance = abs(note_center - target_center)
		
		# Tolerance: Target is ~80px wide. Good hit is within +/- 50px?
		if distance < 50: 
			hit = true
			note.queue_free()
			cpr_active_notes.erase(note)
			
			if player_cpr_hit: player_cpr_hit.play()
			trigger_cpr_animation()
			
			handle_cpr_success()
			break
	
	if !hit:
		if has_node("UI/CPRPanel/RhythmContainer/CPRFeedback"):
			$"UI/CPRPanel/RhythmContainer/CPRFeedback".text = "BOŞA BASTIN!"
		apply_damage(2)

func handle_cpr_success():
	cpr_success_hits += 1
	if has_node("UI/CPRPanel/RhythmContainer/CPRFeedback"):
		$"UI/CPRPanel/RhythmContainer/CPRFeedback".text = "Güzel Ritim! (%d/%d)" % [cpr_success_hits, cpr_required_hits]
	
	victim_health = min(100, victim_health + 2) # Heal slightly
	
	if cpr_success_hits >= cpr_required_hits:
		win_level()

# --- KS3 Interaction Handlers ---

func _on_body_pressed():
	if current_state != GameState.KS3_EXTRACTION: return
	
	if neck_stabilized and seatbelt_removed:
		# Immediate completion
		if has_node("Interactables/BodyArea/Label"):
			$Interactables/BodyArea/Label.text = "ÇIKARILIYOR!"
		complete_ks3()
	else:
		# Warning if prerequisites not met
		if !neck_stabilized: feedback_label.text = "ÖNCE BOYNU SABİTLE!"
		elif !seatbelt_removed: feedback_label.text = "ÖNCE KEMERİ ÇÖZ!"
		apply_damage(5)

func _on_body_released():
	pass

# --- INTRO & OUTRO ---

func _on_intro_start_pressed():
	# If we have an intro panel with start button, it should lead to KS1 or start Phase 1.
	# Given KS1 is default state, maybe just hide intro panel.
	intro_panel.visible = false
	current_state = GameState.KS1_DISTANT
	setup_ui_for_state(GameState.KS1_DISTANT)

func fail_level(reason: String):
	is_game_active = false
	hud.visible = false
	current_state = GameState.FAILURE
	feedback_label.visible = true
	feedback_label.text = "BAŞARISIZ: " + reason
	
	await get_tree().create_timer(3.0).timeout
	get_tree().change_scene_to_file("res://scenes/ChapterSelection.tscn")

func win_level():
	is_game_active = false
	current_state = GameState.SUCCESS
	feedback_label.text = "YARALI HAYATA DÖNDÜ! TEBRİKLER!"
	
	await get_tree().create_timer(2.0).timeout
	
	var stars = 3
	if mistake_count > 1: stars = 2
	if mistake_count > 3: stars = 1
	if victim_health < 50: stars = max(1, stars - 1)
	
	GameManager.complete_level(stars, mistakes) 
