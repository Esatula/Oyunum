extends Node2D

# Visual Progression Textures
@export var tex_cleaned: Texture2D
@export var tex_creamed: Texture2D
@export var tex_bandaged: Texture2D
@export var tex_full_bandaged: Texture2D

@onready var injured_sprite = $InjuredPerson

# Sequence: Gel -> Cream -> Bandage
# Identifiers must match the 'id' (item name converted to lower case or specific ID)
var sequence = ["gel", "cream", "bandage"]
var current_step_index = 0

@onready var instruction_label = $CanvasLayer/InstructionLabel
@onready var drop_zone = $DropZone
@onready var items_container = $ItemsContainer
@onready var dialogue_ui = $CanvasLayer/UI

# Scratch Mechanic Variables
@onready var mask_viewport = $MaskViewport
@onready var injured_overlay = $InjuredOverlay
@onready var arm_base = $ArmBase
var brush_scene = preload("res://assets/brush.tres")
var painted_pixels = 0
var required_pixels = 200 # Threshold to finish step
var is_painting = false
var brush_texture = preload("res://assets/brush.tres")

func _ready():
	# Initial Setup
	# Clear Mask
	# Clear Mask setup
	mask_viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE
	mask_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	
	injured_overlay.visible = false # Hide initially
	
	# User requested only Arm visible
	if injured_sprite:
		injured_sprite.visible = false
		
	for child in items_container.get_children():
		# Setup tooltips/names
		if child.name.to_lower() == "gel":
			child.setup("Temizleme Jeli", child.get_node("Sprite2D").texture)
		elif child.name.to_lower() == "cream":
			child.setup("Yanık Kremi", child.get_node("Sprite2D").texture)
		elif child.name.to_lower() == "bandage":
			child.setup("Sargı Bezi", child.get_node("Sprite2D").texture)
			
		child.initial_position = child.position
		
		# Connect signal
		if !child.is_connected("item_dropped", _on_item_dropped):
			child.connect("item_dropped", _on_item_dropped.bind(child))
		
		if !child.is_connected("dragging", _on_item_dragging):
			child.connect("dragging", _on_item_dragging.bind(child))
				
	update_instruction()
	
	# Initial Visual: Base is already set in scene. Overlay hidden.
	# We start clean. Wait for Gel.
	current_step_index = 0

func update_instruction():
	if current_step_index >= sequence.size():
		instruction_label.visible = false
		run_outro_sequence()
		return
		
	var next_hint = ""
	var current_id = sequence[current_step_index]
	
	match current_id:
		"gel": next_hint = "Adım 1: Temizleme. \nEnfeksiyonu önlemek için yara çevresindeki bakterileri yok etmeliyiz. Antiseptik solüsyon veya jel kullanmalıyız."
		"cream": next_hint = "Adım 2: İyileştirme. \nDeri dokusunun yenilenmesini hızlandırmak ve acıyı azaltmak için yanık kremi uygulamalıyız."
		"bandage": next_hint = "Adım 3: Koruma. \nYaranın dış etkenlerle temasını kesmek ve steril kalması için sargı bezi ile kapatmalıyız."
	
	instruction_label.text = next_hint

func run_outro_sequence():
	# Hide gameplay elements
	items_container.visible = false
	drop_zone.monitoring = false
	
	# Visual Swap for Outro
	if injured_sprite and tex_full_bandaged:
		injured_sprite.texture = tex_full_bandaged
		injured_sprite.visible = true # Show full body
		
	if arm_base:
		arm_base.visible = false # Hide arm detail
		
	if injured_overlay:
		injured_overlay.visible = false
	
	# Dialogue 1: Injured Person
	dialogue_ui.show_dialogue("Yaralı: \"Çok teşekkür ederim! Elim daha iyi hissediyor, acım dindi.\"")
	await dialogue_ui.dialogue_advanced
	AudioManager.play_click()
	
	# Dialogue 2: Doctor (Player)
	dialogue_ui.show_dialogue("Ben: \"Rica ederim. Ben sadece görevimi yaptım. Sakin olmanız önemliydi.\"")
	await dialogue_ui.dialogue_advanced
	AudioManager.play_click()
	
	# Dialogue 3: Injured Person
	dialogue_ui.show_dialogue("Yaralı: \"Sen gerçekten harika bir doktor olacaksın. Bu soğukkanlılığını hiç kaybetme.\"")
	await dialogue_ui.dialogue_advanced
	AudioManager.play_click()
	
	# Demo End
	dialogue_ui.show_dialogue("[DEMO SONU] Oynadığınız için teşekkürler!")
	await dialogue_ui.dialogue_advanced
	AudioManager.play_click()
	
	# Calculate Stars
	var total_mistakes = GameManager.temp_mistake_count
	var stars = 3
	if total_mistakes == 1:
		stars = 2
	elif total_mistakes >= 2:
		stars = 1
	
	var feedback = GameManager.temp_mistakes
	if total_mistakes > 0:
		feedback.append("Toplam Hata: " + str(total_mistakes))
		
	GameManager.complete_level(stars, feedback)

func _on_item_dragging(item_name_str: String, drag_pos: Vector2, item_node):
	# Check if inside DropZone (or specifically over the arm) to paint
	if drop_zone.overlaps_area(item_node):
		var dropped_id = item_node.name.to_lower()
		var needed_id = sequence[current_step_index]
		
		if dropped_id == needed_id:
			paint_on_mask(drag_pos)

func paint_on_mask(world_pos: Vector2):
	# Convert world_pos to local pos relative to injured person?
	# MaskViewport covers entire screen (1280x720) so world_pos connects directly if viewport is same size.
	# But MaskViewport needs to know where to draw.
	
	# Instantiate Brush
	var brush = TextureRect.new()
	brush.texture = brush_texture
	brush.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	brush.size = Vector2(40, 40) # Brush Size
	brush.position = world_pos - (brush.size / 2) # Center brush
	
	# Add to Viewport
	mask_viewport.add_child(brush)
	
	# Count pixels (proxy: count brushes)
	painted_pixels += 1
	# print("Painting... ", painted_pixels) # Debug
	
	# If NOT visible, make it visible to start showing effect
	if !injured_overlay.visible:
		injured_overlay.visible = true
		
	# Check completion
	if painted_pixels > required_pixels:
		step_complete()

func step_complete():
	# Reset pixels
	painted_pixels = 0
	
	# Apply final texture of current step to BASE
	var completed_id = sequence[current_step_index]
	update_visuals(completed_id) # Sets Base to completed state
	
	# Clear Mask (Prepare for next step)
	# Free all children of viewport
	for child in mask_viewport.get_children():
		if child is TextureRect:
			child.queue_free()
			
	# Force Clear Buffer to erase previous paint
	mask_viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE
	
	# Hide overlay temporarily until next drag starts
	injured_overlay.visible = false
	
	# Set Overlay Texture for NEXT step
	if current_step_index + 1 < sequence.size():
		var next_id = sequence[current_step_index + 1]
		# Pre-set overlay for next step
		match next_id:
			"gel": injured_overlay.texture = tex_cleaned # Shouldn't happen if order is gel->cream
			"cream": injured_overlay.texture = tex_creamed
			"bandage": injured_overlay.texture = tex_bandaged
	
	# Advance Step Logic	
	current_step_index += 1
	
	# Audio
	AudioManager.play_click() # Generic success sound
	
	# Feedback
	update_instruction()
	
	# Clean up item
	# We need to find the item node... 
	# Let's handle this in _process or signal? 
	# Actually, usually step completes on DROP. But here it completes on PAINT.
	# We should force the item to drop or reset?
	# Let user keep holding, but update UI?
	# Better to let them finish the stroke or just snap back?
	# Let's leave item as is, user will drop it eventually.

func _on_item_dropped(item_name: String, drop_pos: Vector2, item_node):
	# check if dropped inside DropZone
	var is_in_zone = false
	if drop_zone.overlaps_area(item_node):
		is_in_zone = true
	
	# If we already completed the step via painting, we just return to start
	# The step index has already incremented in step_complete()
	
	# Check if we are still on the SAME step (incomplete paint)
	# Or if we finished it.
	
	# If painting was used, we disable the old logic of "Instant Complete on Drop".
	# Or we make drop useless unless painting didn't finish?
	# User wants "scratch card". So Drop shouldn't auto-complete.
	
	item_node.return_to_start()

func update_visuals(step_id: String):
	if arm_base == null: return
	
	match step_id:
		"gel":
			if tex_cleaned: arm_base.texture = tex_cleaned
		"cream":
			if tex_creamed: arm_base.texture = tex_creamed
		"bandage":
			if tex_bandaged: arm_base.texture = tex_bandaged

func status_feedback(text: String):
	# Temporarily show error message then revert
	var old_text = instruction_label.text
	instruction_label.text = text
	instruction_label.modulate = Color(1, 0, 0) # Red
	await get_tree().create_timer(2.0).timeout
	if current_step_index < sequence.size():
		instruction_label.modulate = Color(1, 1, 1) # White
		update_instruction()
