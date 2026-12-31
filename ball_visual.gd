extends Node2D

var flap_time := 0.0
@onready var ball_radius: float = get_parent().get_node("CollisionShape2D").shape.radius

func _process(delta: float) -> void:
	flap_time += delta
	queue_redraw()

func _draw() -> void:
	# The collider owns the size, including wings and seam proportions.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * ball_radius / 20.0)
	var flap = sin(flap_time * 11.0) * 0.22

	# Continuous fire aura behind the ball on 2+ swish streak (ball remains clearly visible).
	if ScoreManager.swish_streak >= 2:
		var pulse := 1.0 + sin(flap_time * 18.0) * 0.08
		draw_circle(Vector2.ZERO, 27.0 * pulse, Color(1.0, 0.28, 0.02, 0.35))
		draw_circle(Vector2.ZERO, 23.5 * pulse, Color(1.0, 0.68, 0.1, 0.45))
		for i in 10:
			var angle := (TAU * float(i) / 10.0) + flap_time * 4.5
			var wobble := sin(flap_time * 15.0 + float(i) * 1.9) * 3.0
			var base := Vector2(cos(angle), sin(angle)) * (20.0 + wobble)
			var tip := base + Vector2(cos(angle) * 10.0, sin(angle) * 10.0 - 7.0)
			var tangent := Vector2(-sin(angle), cos(angle)) * 5.0
			var flame := PackedVector2Array([base - tangent, tip, base + tangent])
			draw_colored_polygon(flame, Color(1.0, 0.32, 0.02, 0.8))
			draw_circle(base * 1.05, 3.5, Color(1.0, 0.88, 0.2, 0.85))
	elif ScoreManager.swish_streak == 1:
		draw_circle(Vector2.ZERO, 23.0, Color(1.0, 0.55, 0.1, 0.25))

	# Wings are drawn behind the ball and flap independently.
	var left_wing = PackedVector2Array([
		Vector2(-10, -3),
		Vector2(-25, -13 - flap * 18.0),
		Vector2(-31, 0),
		Vector2(-22, 9 + flap * 12.0),
	])
	var right_wing = PackedVector2Array([
		Vector2(10, -3),
		Vector2(25, -13 - flap * 18.0),
		Vector2(31, 0),
		Vector2(22, 9 + flap * 12.0),
	])
	draw_colored_polygon(left_wing, Color("#b9d9ed"))
	draw_colored_polygon(right_wing, Color("#b9d9ed"))
	draw_polyline(left_wing, Color("#416681"), 1.5)
	draw_polyline(right_wing, Color("#416681"), 1.5)

	# Larger circular ball with highlight, outline, and seam.
	draw_circle(Vector2.ZERO, 20.0, Color("#f47b20"))
	draw_arc(Vector2.ZERO, 20.0, 0.0, TAU, 32, Color("#5a2418"), 2.0)
	draw_line(Vector2(-19, 0), Vector2(19, 0), Color("#77351d"), 1.5, true)
	draw_arc(Vector2(-17, 0), 22.0, -0.95, 0.95, 24, Color("#77351d"), 1.5, true)
	draw_arc(Vector2(0, 1), 13.0, -1.2, 1.2, 16, Color("#ffbd42"), 1.5)
	draw_circle(Vector2(-6, -8), 4.0, Color(1.0, 0.92, 0.65, 0.75))
