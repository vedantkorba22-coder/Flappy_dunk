extends Control

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	$Panel/Retry.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	$Panel/Menu.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	$Panel/Retry.grab_focus()
	$Panel/FinalScore.text = "SCORE  " + str(ScoreManager.score)
	$Panel/BestScore.text = "BEST  " + str(ScoreManager.high_score)

func _on_button_pressed() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://node_2d.tscn")

func _on_menu_pressed() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://Main_Menu.tscn")
