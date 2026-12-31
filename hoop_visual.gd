@tool
extends Node2D

@export var foreground := false

func _draw() -> void:
	# Read the physical endpoints so rim art and collision share one geometry.
	var left := get_parent().get_node_or_null("RimBody/LeftRim") as CollisionShape2D
	var right := get_parent().get_node_or_null("RimBody/RightRim") as CollisionShape2D
	if not left or not right:
		return
	var half_width := (right.position.x - left.position.x) * 0.5
	var tube_radius: float = right.shape.radius
	var depth := 25.0
	if not foreground:
		draw_net(half_width, depth)

	# Perspective ring: the rear half sits behind the ball, the front over it.
	# Only the solid side tips collide; the mouth and decorative net stay open.
	var arc := PackedVector2Array()
	var start := 0.0 if foreground else PI
	for i in 65:
		var angle := start + PI * float(i) / 64.0
		arc.append(Vector2(cos(angle) * half_width, sin(angle) * depth))
	draw_polyline(arc, Color("#682b22"), tube_radius * 2.0, true)
	draw_polyline(arc, Color("#ff742a") if foreground else Color("#de5426"), tube_radius * 1.3, true)
	var highlight := PackedVector2Array()
	for point in arc:
		highlight.append(point - Vector2(0, 2.0))
	draw_polyline(highlight, Color("#ffd483"), 2.5, true)
	if foreground:
		for tip in [Vector2(-half_width, 0), Vector2(half_width, 0)]:
			draw_circle(tip, tube_radius, Color("#682b22"), true, -1.0, true)
			draw_circle(tip, tube_radius - 2.5, Color("#ff9a3c"), true, -1.0, true)

func draw_net(half_width: float, depth: float) -> void:
	var bottom_width := half_width * 0.65
	var bottom_y := 78.0
	var thread := Color(0.88, 0.96, 1.0, 0.7)
	# Open diamond mesh; no filled panel hides the ball inside the basket.
	for i in 9:
		var u := float(i) / 8.0
		var top := Vector2(lerpf(-half_width, half_width, u), sin(u * PI) * depth)
		var bottom := Vector2(lerpf(-bottom_width, bottom_width, u), bottom_y)
		draw_line(top, bottom, thread, 2.0, true)
	for row in 3:
		var v := float(row + 1) / 4.0
		var width := lerpf(half_width, bottom_width, v)
		var y := lerpf(depth, bottom_y, v)
		var mesh := PackedVector2Array()
		for i in 17:
			mesh.append(Vector2(lerpf(-width, width, float(i) / 16.0), y + (5.0 if i % 2 else -5.0)))
		draw_polyline(mesh, thread, 1.5, true)
	draw_line(Vector2(-bottom_width, bottom_y), Vector2(bottom_width, bottom_y), thread, 2.0, true)
