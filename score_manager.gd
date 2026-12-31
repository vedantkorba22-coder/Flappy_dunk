extends Node

signal score_changed(score: int, streak: int)

const BASE_HOOP_SPEED: float = 250.0
const SWISH_SPEED_STEP: float = 15.0
const MAX_HOOP_SPEED: float = 460.0

var score: int = 0
var high_score: int = 0
var swish_streak: int = 0
var swish_count: int = 0

func reset_score() -> void:
	score = 0
	swish_streak = 0
	swish_count = 0
	score_changed.emit(score, swish_streak)

func get_hoop_speed() -> float:
	return minf(BASE_HOOP_SPEED + float(swish_count) * SWISH_SPEED_STEP, MAX_HOOP_SPEED)

func add_score(amount: int) -> void:
	score += amount
	if score > high_score:
		high_score = score
	score_changed.emit(score, swish_streak)

func register_score(is_swish: bool) -> int:
	var points_awarded = 0
	if is_swish:
		swish_streak += 1
		swish_count += 1
		if swish_streak == 1:
			points_awarded = 2
		elif swish_streak == 2:
			points_awarded = 3
		else:
			points_awarded = 4 # 3rd+ continuous swish: +4 points (capped at +4)
	else:
		swish_streak = 0
		points_awarded = 1 # Regular score off rim
		
	add_score(points_awarded)
	return points_awarded
