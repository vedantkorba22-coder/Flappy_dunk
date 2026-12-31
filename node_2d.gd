extends Node2D

var score_label: Label
var game_over_shown := false
var started := false
var start_hint: Label
var contact_hoop: Node2D

func _ready() -> void:
	process_physics_priority = 5 # Ball moves first; coordinate before ANY hoop moves.
	var canvas_layer = CanvasLayer.new()
	add_child(canvas_layer)
	
	score_label = Label.new()
	score_label.position = Vector2(50, 50)
	score_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	score_label.add_theme_font_size_override("font_size", 64)
	score_label.text = "SCORE  " + str(ScoreManager.score)
	canvas_layer.add_child(score_label)
	ScoreManager.score_changed.connect(_on_score_changed)
	start_hint = Label.new()
	start_hint.position = Vector2(80, 950)
	start_hint.add_theme_font_size_override("font_size", 30)
	start_hint.text = "TAP / SPACE TO START\nTap again to flap"
	start_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas_layer.add_child(start_hint)

func _physics_process(delta: float) -> void:
	if not started or game_over_shown:
		return
	var player = $CharacterBody2D
	if not is_instance_valid(contact_hoop) or not contact_hoop.contacts_ball(player, 0.0, 2.0):
		contact_hoop = null
		for hoop in get_tree().get_nodes_in_group("hoops"):
			if hoop.contacts_ball(player, delta):
				contact_hoop = hoop
				break
	# Freeze the spawning countdown too, so waiting hoops cannot pile up.
	$Hoop_spawner.timer.paused = is_instance_valid(contact_hoop)

func is_hoop_waiting(hoop: Node2D) -> bool:
	return is_instance_valid(contact_hoop) and contact_hoop != hoop

func start_run() -> void:
	if started or game_over_shown:
		return
	started = true
	start_hint.hide()
	$Hoop_spawner.timer.start()

func show_game_over() -> void:
	if game_over_shown:
		return
	game_over_shown = true
	$CharacterBody2D.is_alive = false
	var overlay_layer := CanvasLayer.new()
	overlay_layer.layer = 100
	overlay_layer.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	add_child(overlay_layer)
	var overlay = load("res://new folder/Dead.tscn").instantiate()
	overlay.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	overlay_layer.add_child(overlay)
	get_tree().paused = true

func _on_score_changed(new_score: int, streak: int) -> void:
	if score_label:
		score_label.text = "SCORE  " + str(new_score)
		if streak > 0:
			score_label.text += "\nSWISH x" + str(streak)
		if new_score > 0:
			score_label.scale = Vector2(1.22, 1.22)
			var target_color := Color.WHITE
			if streak >= 2:
				target_color = Color(1.0, 0.55, 0.15, 1.0)
			elif streak == 1:
				target_color = Color(1.0, 0.9, 0.3, 1.0)
			score_label.modulate = target_color
			var tween := create_tween()
			tween.set_parallel(true)
			tween.tween_property(score_label, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tween.tween_property(score_label, "modulate", Color.WHITE, 0.35)
