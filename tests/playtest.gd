extends Node

# Run with: godot --path . --fixed-fps 60 --scene res://tests/playtest.tscn
# Uses the actual scenes, physics, and GUI input dispatch, not callback mocks.
var failures: Array[String] = []
var flap_count := 0
var impact_count := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	run.call_deferred()

func check(condition: bool, description: String) -> void:
	print("PASS " if condition else "FAIL ", description)
	if not condition:
		failures.append(description)

func frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame
		await get_tree().process_frame

func open_scene(path: String) -> Node:
	get_tree().paused = false
	var old = get_tree().current_scene
	if old and old != self:
		old.free()
	var scene = load(path).instantiate()
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	await frames(2)
	return scene

func key(pressed: bool, echo := false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_SPACE
	event.keycode = KEY_SPACE
	event.pressed = pressed
	event.echo = echo
	Input.parse_input_event(event)

func tap() -> void:
	key(true)
	key(false)

func click(control: Control) -> void:
	var point := control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	get_viewport().push_input(motion, true)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		get_viewport().push_input(event, true)
	await frames(3)

func screenshot(path: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(path)

func isolated_game() -> Node:
	var game = await open_scene("res://node_2d.tscn")
	game.start_run()
	game.get_node("Hoop_spawner").timer.stop()
	for hoop in get_tree().get_nodes_in_group("hoops"):
		hoop.free()
	var ball = game.get_node("CharacterBody2D")
	ball.gravity_scale = 0.0
	return game

func add_hoop(game: Node, center: Vector2) -> Node:
	var hoop = load("res://Hoop.tscn").instantiate()
	game.get_node("Hoop_spawner").add_child(hoop)
	hoop.speed = 0.0
	var actual_center: Vector2 = (hoop.left.global_position + hoop.right.global_position) * 0.5
	hoop.global_position += center - actual_center
	return hoop

func place_ball(ball: Node2D, point: Vector2) -> void:
	# Isolated fixtures may pick a lane; gameplay always uses its spawn lane.
	ball.global_position = point
	ball.lane_x = point.x

func plan_taps(ball: Node, hoop: Node) -> Array:
	# A short input-only playthrough planner. It does not move game objects.
	var center: Vector2 = (hoop.left.global_position + hoop.right.global_position) * 0.5
	var count := maxi(1, roundi((center.x - ball.global_position.x) / -hoop.world_velocity().x * 60.0))
	var states: Array = [{"y": ball.global_position.y, "v": ball.velocity.y, "taps": []}]
	var elapsed := 0
	while elapsed < count:
		var step := mini(3, count - elapsed)
		var buckets := {}
		for state in states:
			for flap in [false, true]:
				var y: float = state.y
				var v: float = -550.0 if flap else state.v
				for frame in step:
					v += 980.0 / 60.0
					y += v / 60.0
				if y < 130.0 or y > 1100.0:
					continue
				var taps: Array = state.taps.duplicate()
				if flap:
					taps.append(elapsed)
				var bucket := Vector2i(roundi(y / 4.0), roundi(v / 20.0))
				if not buckets.has(bucket) or buckets[bucket].taps.size() > taps.size():
					buckets[bucket] = {"y": y, "v": v, "taps": taps}
		states = buckets.values()
		elapsed += step
	var best: Array = []
	var cost := INF
	for state in states:
		var candidate: float = absf(state.y - center.y) + maxf(300.0 - state.v, 0.0) * 0.5 + state.taps.size() * 0.01
		if candidate < cost:
			cost = candidate
			best = state.taps
	return [count, best]

func play_round() -> void:
	seed(41)
	var game = await open_scene("res://node_2d.tscn")
	var ball = game.get_node("CharacterBody2D")
	tap()
	await frames(1)
	for basket in 3:
		var hoops := get_tree().get_nodes_in_group("hoops").filter(func(h): return not h.has_scored)
		if hoops.is_empty() or game.game_over_shown:
			check(false, "Input-only playthrough reaches basket %d" % (basket + 1))
			return
		var target = hoops[0]
		var plan := plan_taps(ball, target)
		for frame in int(plan[0]) + 12:
			if game.game_over_shown:
				break
			if frame in plan[1]:
				tap()
			await frames(1)
		check(is_instance_valid(target) and target.has_scored and not game.game_over_shown,
			"Input-only playthrough scores moving basket %d" % (basket + 1))
		if game.game_over_shown:
			return
	await screenshot("/tmp/opencode/flappy-playthrough.png")

func test_fixed_lane_and_scored_rims() -> void:
	var game = await isolated_game()
	var ball = game.get_node("CharacterBody2D")
	var hoop = add_hoop(game, Vector2(300, 650))
	place_ball(ball, Vector2(300, 560))
	ball.velocity = Vector2(0, 300)
	await frames(32)
	check(hoop.has_scored and hoop.left.disabled and hoop.right.disabled
		and hoop.get_node("RimBody").collision_layer == 0,
		"Completed basket disables both rim colliders before its visual fades")
	var score_before: int = ScoreManager.score
	place_ball(ball, hoop.right.global_position + Vector2(0, 45))
	ball.velocity = Vector2(0, -400)
	await frames(14)
	check(ball.global_position.y < hoop.right.global_position.y - 35.0 and ball.velocity.y < 0,
		"Ball can flap straight through a scored rim without bouncing")
	check(ScoreManager.score == score_before, "Re-entering a scored hoop cannot award more points")

	game = await isolated_game()
	ball = game.get_node("CharacterBody2D")
	hoop = add_hoop(game, Vector2(300, 650))
	place_ball(ball, hoop.right.global_position - Vector2(15, 70))
	ball.velocity = Vector2(0, 300)
	var locked_x: float = ball.global_position.x
	var stayed_in_lane := true
	for i in 25:
		await frames(1)
		stayed_in_lane = stayed_in_lane and is_equal_approx(ball.global_position.x, locked_x) and is_zero_approx(ball.velocity.x)
	check(hoop.hit_rim and stayed_in_lane, "Angled rim impact cannot displace the ball horizontally")

	game = await isolated_game()
	ball = game.get_node("CharacterBody2D")
	hoop = add_hoop(game, Vector2(504, 650))
	hoop.speed = 250.0
	place_ball(ball, Vector2(300, 650))
	ball.velocity = Vector2(800, 0) # Even incoming horizontal motion is rejected.
	await frames(40)
	check(is_equal_approx(ball.global_position.x, 300.0) and is_zero_approx(ball.velocity.x),
		"Incoming horizontal velocity and a moving rim cannot push the ball")
	check(hoop.blocked_by_ball and hoop.hit_rim and not hoop.has_scored,
		"Unscored hoop stops at side contact and records a rim hit")
	check(hoop.left.global_position.distance_to(ball.global_position) >= ball.radius + hoop.left.shape.radius,
		"Stopped hoop does not penetrate the ball")
	var stopped_x: float = hoop.global_position.x
	await frames(10)
	check(is_equal_approx(hoop.global_position.x, stopped_x),
		"Hoop stays stopped while the fixed-lane ball blocks it")
	ball.velocity.y = 300.0
	await frames(20)
	check(ball.global_position.y > 700 and is_equal_approx(ball.global_position.x, 300.0),
		"Ball keeps moving vertically while staying in its lane")
	check(not hoop.blocked_by_ball and hoop.global_position.x < stopped_x - 10.0
		and is_equal_approx(hoop.speed, 250.0),
		"Hoop resumes its original speed once the ball clears it")

func test_contact_recovery() -> void:
	for approach in [1.0, -1.0]:
		var game = await isolated_game()
		var ball = game.get_node("CharacterBody2D")
		var hoop = add_hoop(game, Vector2(300, 650))
		var tip: Vector2 = hoop.right.global_position
		place_ball(ball, tip - Vector2(33, approach * 70))
		ball.velocity = Vector2(0, approach * 300)
		await frames(80)
		check(hoop.hit_rim and absf(ball.global_position.y - tip.y) > 60.0,
			"Glancing %s contact releases instead of pinning the fixed-X ball" % ("top" if approach > 0 else "underside"))
	var game = await isolated_game()
	var ball = game.get_node("CharacterBody2D")
	# Add the other hoop first to verify pause does not depend on node order.
	var other = add_hoop(game, Vector2(900, 450))
	other.speed = 250.0
	var active = add_hoop(game, Vector2(504, 650))
	active.speed = 250.0
	place_ball(ball, Vector2(300, 650))
	ball.velocity = Vector2.ZERO
	var timer: Timer = game.get_node("Hoop_spawner").timer
	timer.start()
	await frames(40)
	check(game.contact_hoop == active and not game.is_hoop_waiting(active) and game.is_hoop_waiting(other),
		"Only other hoops pause; contacted hoop remains active")
	var other_position: Vector2 = other.global_position
	var remaining := timer.time_left
	await frames(30)
	check(other.global_position.is_equal_approx(other_position) and is_equal_approx(timer.time_left, remaining),
		"Waiting hoops and spawning countdown stay frozen throughout contact")
	var active_x: float = active.global_position.x
	ball.velocity.y = 60
	await frames(5)
	check(ball.global_position.y > 650 and active.global_position.x < active_x
		and other.global_position.is_equal_approx(other_position),
		"Ball and contacted hoop still move while other hoops wait")
	tap()
	await frames(20)
	check(game.contact_hoop == null and not timer.paused and other.global_position.x < other_position.x - 10,
		"Flap releases rim contact and resumes other hoops and spawning")
	check(is_equal_approx(ball.global_position.x, 300)
		and absf(ball.global_position.y - active.left.global_position.y) > 40,
		"Player can escape a side contact without leaving the fixed X lane")

	game = await isolated_game()
	ball = game.get_node("CharacterBody2D")
	active = add_hoop(game, Vector2(300, 650))
	# Reproduce penetration recovery after X correction, not just clean impacts.
	place_ball(ball, active.right.global_position - Vector2(35, 1))
	ball.velocity = Vector2(0, 120)
	await frames(40)
	check(active.hit_rim and absf(ball.global_position.y - active.right.global_position.y) > 40
		and is_equal_approx(ball.global_position.x, ball.lane_x),
		"Slightly embedded rim contact separates vertically without sticking")

func run() -> void:
	var menu = await open_scene("res://Main_Menu.tscn")
	await click(menu.get_node("Button"))
	var game = get_tree().current_scene
	check(game.scene_file_path == "res://node_2d.tscn", "Start button opens gameplay")
	var ball = game.get_node("CharacterBody2D")
	ball.flapped.connect(func(): flap_count += 1)
	var start_position: Vector2 = ball.global_position
	var first = get_tree().get_nodes_in_group("hoops")[0]
	var hoop_position: Vector2 = first.global_position
	var spawner = game.get_node("Hoop_spawner")
	check(spawner.max_y >= 980.0, "Rims can spawn lower in the arena")
	var opening: float = first.right.global_position.x - first.left.global_position.x \
		- first.left.shape.radius - first.right.shape.radius
	check(is_equal_approx(ball.radius, 28.0) and is_equal_approx(opening, 192.0),
		"Larger ball and hoop have a 56px diameter and a 192px clear opening")
	check(first.global_scale.is_equal_approx(Vector2.ONE),
		"Custom rim art and colliders use identical, unstretched geometry")
	await frames(90)
	check(not game.started and ball.global_position == start_position, "No automatic jump/fall before first input")
	check(first.global_position == hoop_position, "Hoops wait for first input")
	check(is_equal_approx(first.speed, 250.0), "Original hoop speed restored")
	key(true)
	await frames(1)
	for i in 4:
		key(true, true)
		await frames(15)
	key(false)
	await frames(15)
	check(flap_count == 1, "Held key, repeat and release produce exactly one flap")
	check(ball.velocity.y > 0.0, "Single flap returns to falling normally")
	await screenshot("/tmp/opencode/flappy-playing.png")
	# Let a normal fall trigger death, then exercise real GUI events while paused.
	await frames(100)
	check(game.game_over_shown and get_tree().paused, "Death freezes gameplay with an overlay")
	var retry = game.find_child("Retry", true, false)
	check(retry != null and retry.can_process(), "Retry is active while paused")
	await screenshot("/tmp/opencode/flappy-death.png")
	await click(retry)
	game = get_tree().current_scene
	check(not get_tree().paused and not game.started, "Retry unpauses into a fresh waiting round")
	ball = game.get_node("CharacterBody2D")
	flap_count = 0
	ball.flapped.connect(func(): flap_count += 1)
	# Real mouse and touch each get one press; emulated duplicates are ignored.
	var mouse := InputEventMouseButton.new()
	mouse.position = Vector2(350, 600)
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	get_viewport().push_input(mouse, true)
	mouse = mouse.duplicate()
	mouse.pressed = false
	get_viewport().push_input(mouse, true)
	var touch := InputEventScreenTouch.new()
	touch.position = Vector2(350, 600)
	touch.pressed = true
	touch.device = InputEvent.DEVICE_ID_EMULATION
	get_viewport().push_input(touch, true)
	await frames(1)
	check(flap_count == 1, "Mouse press flaps once; emulated touch does not flap again")
	touch.device = 0
	get_viewport().push_input(touch, true)
	touch = touch.duplicate()
	touch.pressed = false
	get_viewport().push_input(touch, true)
	await frames(1)
	check(flap_count == 2, "Native touch press flaps once; release does not")
	ball.die()
	await frames(2)
	await click(game.find_child("Menu", true, false))
	check(get_tree().current_scene.scene_file_path == "res://Main_Menu.tscn" and not get_tree().paused,
		"Death Menu button returns to a working menu")

	game = await isolated_game()
	ball = game.get_node("CharacterBody2D")
	# Actual trajectories through four separate hoops, not direct score calls.
	for expected in [2, 5, 9, 13]:
		var hoop = add_hoop(game, Vector2(300, 650))
		place_ball(ball, Vector2(300, 560))
		ball.velocity = Vector2(0, 300)
		await frames(30)
		check(hoop.has_scored and not hoop.hit_rim and ScoreManager.score == expected,
			"Clean physical passage scores once; cumulative score %d" % expected)
		if is_instance_valid(hoop):
			hoop.free()
	check(game.score_label.text.contains("13"), "HUD updates from actual baskets")
	var upward = add_hoop(game, Vector2(300, 650))
	place_ball(ball, Vector2(300, 740))
	ball.velocity = Vector2(0, -300)
	await frames(35)
	check(not upward.has_scored and ScoreManager.score == 13, "Upward passage does not score")
	upward.free()

	var impact = add_hoop(game, Vector2(300, 650))
	place_ball(ball, impact.left.global_position - Vector2(0, 70))
	ball.velocity = Vector2(0, 300)
	ball.rim_hit.connect(func(): impact_count += 1)
	await frames(20)
	check(impact.hit_rim and impact_count > 0 and ball.velocity.y < 0,
		"Actual rim contact rebounds using incoming velocity")
	check(ball.rotation == 0 and absf(ball.visual.rotation) > 0,
		"Rim spin affects visuals only, not the physics body")
	check(ball.get_node("CollisionShape2D").global_scale.is_equal_approx(Vector2.ONE),
		"Ball collider remains circular during spin")
	place_ball(ball, Vector2(300, 560))
	ball.velocity = Vector2(0, 300)
	await frames(30)
	check(impact.has_scored and ScoreManager.score == 14 and ScoreManager.swish_streak == 0,
		"Rim-touched basket gives +1 and resets streak")
	impact.free()

	var miss = add_hoop(game, Vector2(300, 650))
	place_ball(ball, Vector2(300, 500))
	ball.velocity = Vector2.ZERO
	miss.global_position.x = ball.global_position.x - 30.0
	await frames(3)
	check(not game.game_over_shown, "Offset hoop origin cannot trigger premature death")
	miss.global_position.x = ball.global_position.x - 160.0
	await frames(3)
	check(game.game_over_shown, "Miss triggers only when trailing rim clears the ball")
	game = await isolated_game()
	ball = game.get_node("CharacterBody2D")
	var moving = add_hoop(game, Vector2(346.79, 650))
	moving.speed = 250.0
	place_ball(ball, Vector2(300, 560))
	ball.velocity = Vector2(0, 300)
	await frames(32)
	check(moving.has_scored and ScoreManager.score == 2 and not game.game_over_shown,
		"Ball scores through a hoop scrolling at the original speed")
	check(moving.speed > 250.0 and ScoreManager.get_hoop_speed() > 250.0,
		"Each swish increases hoop speed slightly")
	var popups := game.get_children().filter(func(n): return n.get_script() and n.get_script().resource_path.ends_with("score_popup.gd"))
	check(not popups.is_empty(), "Score/swish popup effect spawns on basket")
	# The old opening only allowed roughly +/-10px of center error.
	for offset in [-60.0, 60.0]:
		game = await isolated_game()
		ball = game.get_node("CharacterBody2D")
		var wide = add_hoop(game, Vector2(300, 650))
		place_ball(ball, Vector2(300 + offset, 560))
		ball.velocity = Vector2(0, 300)
		await frames(32)
		check(wide.has_scored and not wide.hit_rim and ScoreManager.score == 2,
			"Clean pass %dpx off-center through the widened opening" % int(offset))
	for offset in [-40.0, 40.0]:
		game = await isolated_game()
		ball = game.get_node("CharacterBody2D")
		var wide = add_hoop(game, Vector2(346.79, 650))
		wide.speed = 250.0
		place_ball(ball, Vector2(300 + offset, 560))
		ball.velocity = Vector2(0, 300)
		await frames(32)
		check(wide.has_scored and not wide.hit_rim and ScoreManager.score == 2,
			"Moving swish tolerates %dpx timing error" % int(offset))
	await test_fixed_lane_and_scored_rims()
	await test_contact_recovery()
	await play_round()
	get_tree().paused = false
	print("PLAYTEST RESULT: ", failures.size(), " failures")
	get_tree().quit(0 if failures.is_empty() else 1)
