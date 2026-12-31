extends Node2D

@export var hoop_scene : PackedScene 
@export var spawn_interval: float = 2.5
@export var min_y: float = 380.0
@export var max_y: float = 980.0
@export var spawn_x: float = 660.0

var timer: Timer
var previous_y := 666.0

func _ready() -> void:
	# Reset score when starting main game
	ScoreManager.reset_score()
	
	timer = Timer.new()
	timer.wait_time = spawn_interval
	timer.autostart = false
	timer.timeout.connect(_on_spawn_timer_timeout)
	add_child(timer)
	
	# Spawn first hoop immediately
	_spawn_random_hoop(true)

func _on_spawn_timer_timeout() -> void:
	_spawn_random_hoop()

func _spawn_random_hoop(first := false) -> void:
	if hoop_scene == null:
		return
	var instance = hoop_scene.instantiate()
	instance.speed = ScoreManager.get_hoop_speed()
	add_child(instance)
	# Keep successive targets reachable at the original scrolling speed.
	# The custom hoop origin is its mouth center (the old sprite was offset).
	var random_y := 666.0 if first else clampf(previous_y + randf_range(-120.0, 120.0), min_y, max_y)
	previous_y = random_y
	instance.global_position = Vector2(spawn_x, random_y)
