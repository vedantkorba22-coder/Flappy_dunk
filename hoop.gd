extends Node2D

signal scored
signal swished

# Original local scroll speed (about 156 screen pixels/s in this arena).
@export var speed: float = 250.0
@export var despawn_x: float = -200.0
var has_scored := false
var hit_rim := false
var entered_from_above := false
var previous_ball_position := Vector2.ZERO
var have_previous_position := false
var blocked_by_ball := false
@onready var left: CollisionShape2D = $RimBody/LeftRim
@onready var right: CollisionShape2D = $RimBody/RightRim
@onready var game = get_tree().get_first_node_in_group("game")

func _ready() -> void:
	process_physics_priority = 10 # Evaluate crossing after the ball has moved.
	# Author the entire hoop in screen pixels, independent of arena stretching.
	global_scale = Vector2.ONE

func world_velocity() -> Vector2:
	if blocked_by_ball or (game and game.is_hoop_waiting(self)):
		return Vector2.ZERO
	return scroll_velocity()

func contacts_ball(player: Node2D, delta: float, margin: float = 0.2) -> bool:
	if has_scored:
		return false
	var motion := scroll_velocity() * delta
	for tip in [left, right]:
		if tip.disabled:
			continue
		var nearest := Geometry2D.get_closest_point_to_segment(
			player.global_position, tip.global_position, tip.global_position + motion)
		var separation: float = player.radius + tip.shape.radius + margin
		if nearest.distance_squared_to(player.global_position) <= separation * separation:
			return true
	return false

func scroll_velocity() -> Vector2:
	return get_parent().global_transform.basis_xform(Vector2(-speed, 0))

func scroll_past_ball(delta: float, player: Node2D) -> void:
	var motion := scroll_velocity() * delta
	var was_blocked := blocked_by_ball
	blocked_by_ball = false
	if player and not has_scored and motion.x < 0.0:
		# Sweep each circular tip against the fixed-lane ball. Clamp the hoop
		# at contact instead of teleporting a StaticBody through the player.
		var travel := -motion.x
		for tip in [left, right]:
			var separation: float = player.radius + tip.shape.radius + 0.1
			var dy: float = tip.global_position.y - player.global_position.y
			if absf(dy) >= separation or tip.global_position.x < player.global_position.x:
				continue
			var clearance := sqrt(separation * separation - dy * dy)
			var available: float = maxf(0.0, tip.global_position.x - player.global_position.x - clearance)
			travel = minf(travel, available)
		blocked_by_ball = travel < -motion.x - 0.001
		motion.x = -travel
		if blocked_by_ball:
			register_rim_hit()
			if not was_blocked:
				player.spin_from_rim(Vector2.LEFT)
				player.rim_hit.emit()
	global_position += motion

func register_rim_hit() -> void:
	if not has_scored:
		hit_rim = true

func _physics_process(delta: float) -> void:
	if not game or not game.started or game.game_over_shown:
		return
	if game.is_hoop_waiting(self):
		return
	var player = get_tree().get_first_node_in_group("player")
	scroll_past_ball(delta, player)
	if position.x < despawn_x:
		queue_free()
		return
	if not player or has_scored:
		return
	var center := (left.global_position + right.global_position) * 0.5
	var relative: Vector2 = player.global_position - center
	var radius: float = player.radius
	var rim_radius: float = right.shape.radius
	var fits: bool = player.global_position.x - radius >= left.global_position.x + rim_radius \
		and player.global_position.x + radius <= right.global_position.x - rim_radius
	# An overlap alone is not a basket: enter from above, then clear the rim.
	if have_previous_position and player.velocity.y > 0.0:
		if previous_ball_position.y < 0.0 and relative.y >= 0.0 and fits:
			entered_from_above = true
		if entered_from_above and relative.y > radius + rim_radius:
			# Once the top clears the rim, the opening may have moved sideways.
			# Requiring horizontal overlap here rejects valid diagonal exits.
			award_score(player)
			entered_from_above = false
	elif player.velocity.y < 0.0:
		entered_from_above = false
	previous_ball_position = relative
	have_previous_position = true
	# The entire trailing edge must pass the ball, not the offset scene origin.
	if not has_scored and right.global_position.x + rim_radius < player.global_position.x - radius:
		player.die()

func award_score(player: Node2D) -> void:
	if has_scored:
		return
	has_scored = true
	blocked_by_ball = false
	# Keep the visual celebration, but make the scored basket non-solid before
	# the next physics step. A subsequent flap must never hit the old rim.
	left.set_deferred("disabled", true)
	right.set_deferred("disabled", true)
	$RimBody.set_deferred("collision_layer", 0)
	$RimBody.set_deferred("collision_mask", 0)
	var is_swish := not hit_rim
	var points := ScoreManager.register_score(is_swish)
	if is_swish:
		var updated_speed := ScoreManager.get_hoop_speed()
		for hoop in get_tree().get_nodes_in_group("hoops"):
			if hoop.speed > 0.0:
				hoop.speed = updated_speed
		swished.emit()
		spawn_swish_effect(player, 1 if ScoreManager.swish_streak == 1 else 2)
		spawn_score_popup(points, true)
	else:
		scored.emit()
		spawn_swish_effect(player, 0)
		spawn_score_popup(points, false)
	var tween := create_tween()
	tween.tween_interval(0.4)
	tween.tween_property(self, "modulate:a", 0.0, 0.3)
	tween.tween_callback(queue_free)

func spawn_swish_effect(body: Node2D, intensity: int) -> void:
	var effect_script = load("res://swish_effect.gd")
	var positions: Array[Vector2] = [(left.global_position + right.global_position) * 0.5]
	if intensity >= 1:
		positions.insert(0, body.global_position)
	for effect_position in positions:
		var effect := Node2D.new()
		effect.set_script(effect_script)
		effect.intensity = intensity
		game.add_child(effect)
		effect.global_position = effect_position
		effect.global_scale = Vector2.ONE

func spawn_score_popup(points: int, is_swish: bool) -> void:
	var popup_script = load("res://score_popup.gd")
	var popup := Node2D.new()
	popup.set_script(popup_script)
	if is_swish:
		if ScoreManager.swish_streak >= 2:
			popup.text = "ON FIRE! +%d" % points if ScoreManager.swish_streak >= 3 else "SWISH x2! +%d" % points
			popup.color = Color(1.0, 0.55, 0.12, 1.0)
			popup.font_size = 44
		else:
			popup.text = "SWISH! +%d" % points
			popup.color = Color(1.0, 0.88, 0.25, 1.0)
			popup.font_size = 40
	else:
		popup.text = "+%d" % points
		popup.color = Color(0.95, 0.98, 1.0, 1.0)
		popup.font_size = 34
	game.add_child(popup)
	popup.global_position = (left.global_position + right.global_position) * 0.5 + Vector2(0, -30)
	popup.global_scale = Vector2.ONE
