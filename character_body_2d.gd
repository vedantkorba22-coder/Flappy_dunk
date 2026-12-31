extends CharacterBody2D

signal flapped
signal rim_hit

@export var jump_velocity: float = -550.0
@export var gravity_scale: float = 1.0
var is_alive := true
var has_died := false
var spin_tween: Tween
var lane_x: float
@onready var game = get_parent()
@onready var visual: Node2D = $BallVisual
@onready var radius: float = $CollisionShape2D.shape.radius

func _ready() -> void:
	add_to_group("player")
	# The arena artwork is stretched; physics and ball visuals must not be.
	global_scale = Vector2.ONE
	lane_x = global_position.x
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING

func _physics_process(delta: float) -> void:
	if not is_alive or not game.started:
		return
	global_position.x = lane_x
	velocity += get_gravity() * gravity_scale * delta
	velocity.x = 0.0
	var incoming_y := velocity.y
	var collision := move_and_collide(velocity * delta)
	if collision:
		var collider = collision.get_collider()
		if collider is Node and collider.is_in_group("rim"):
			var hoop = collider.get_parent()
			hoop.register_rim_hit()
			resolve_rim_contact(hoop, incoming_y)
			spin_from_rim(collision.get_normal())
			rim_hit.emit()
		else:
			die()
			return
	# Collision recovery can otherwise move a CharacterBody sideways even
	# when its requested motion has no horizontal component.
	global_position.x = lane_x
	velocity.x = 0.0
	var top: float = game.get_node("Marker2D").global_position.y
	var bottom: float = game.get_node("Marker2D2").global_position.y
	if global_position.y - radius <= top or global_position.y + radius >= bottom:
		die()

func resolve_rim_contact(hoop: Node2D, incoming_y: float) -> void:
	# A fixed-X ball needs a one-dimensional response. Reflecting a 2D normal
	# and discarding X can leave Y pointing INTO the same surface indefinitely.
	global_position.x = lane_x
	var tip: CollisionShape2D = hoop.left
	if global_position.distance_squared_to(hoop.right.global_position) < global_position.distance_squared_to(tip.global_position):
		tip = hoop.right
	var dy := global_position.y - tip.global_position.y
	var side := signf(dy)
	if is_zero_approx(side):
		side = -signf(incoming_y) if not is_zero_approx(incoming_y) else -1.0
	var separation: float = radius + tip.shape.radius + 0.2
	var dx := lane_x - tip.global_position.x
	if absf(dx) < separation:
		var vertical_clearance := sqrt(separation * separation - dx * dx)
		if absf(dy) < vertical_clearance:
			global_position.y = tip.global_position.y + side * vertical_clearance
	if incoming_y * side < 0.0:
		velocity.y = side * maxf(absf(incoming_y) * 0.65, 120.0)
	velocity.x = 0.0

func jump() -> void:
	if not is_alive or game.game_over_shown:
		return
	game.start_run()
	velocity.y = jump_velocity
	flapped.emit()

func _unhandled_input(event: InputEvent) -> void:
	# Only unhandled press events can flap. GUI clicks, held keys, releases,
	# and synthesized duplicate pointer events never produce another impulse.
	var pressed := event.is_action_pressed("jump") and not event.is_echo()
	if event is InputEventMouseButton:
		pressed = event.button_index == MOUSE_BUTTON_LEFT and event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION
	elif event is InputEventScreenTouch:
		pressed = event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION
	if pressed:
		jump()
		get_viewport().set_input_as_handled()

func die() -> void:
	if has_died:
		return
	has_died = true
	is_alive = false
	game.show_game_over()

func spin_from_rim(normal: Vector2) -> void:
	if spin_tween and spin_tween.is_running():
		spin_tween.kill()
	var direction := -1.0 if normal.x < 0.0 else 1.0
	spin_tween = create_tween()
	spin_tween.tween_property(visual, "rotation", visual.rotation + direction * TAU * 0.75, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
