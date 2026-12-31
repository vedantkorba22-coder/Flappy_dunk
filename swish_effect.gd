extends Node2D

# 0 = regular score pulse, 1 = 1st swish small fire, 2+ = true fire burst
var intensity: int = 1
var age := 0.0
var duration := 0.8

func _ready() -> void:
	z_index = 20
	if intensity == 0:
		duration = 0.45
	elif intensity >= 2:
		duration = 0.9

func _process(delta: float) -> void:
	age += delta
	queue_redraw()
	if age >= duration:
		queue_free()

func _draw() -> void:
	var progress := clampf(age / duration, 0.0, 1.0)
	var alpha := 1.0 - progress

	if intensity == 0:
		# Clean golden-white ring pulse for regular rim-hit score
		var ring_radius := lerpf(16.0, 72.0, progress)
		draw_arc(Vector2.ZERO, ring_radius, 0.0, TAU, 36, Color(1.0, 0.92, 0.55, alpha * 0.85), 3.5 * (1.0 - progress * 0.5), true)
		return

	if intensity == 1:
		# Small fire & sparks around the ball/rim
		var scale_amount := lerpf(0.75, 1.15, progress)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(scale_amount, scale_amount))
		draw_arc(Vector2.ZERO, lerpf(18.0, 56.0, progress), 0.0, TAU, 32, Color(1.0, 0.55, 0.1, alpha * 0.7), 3.0, true)
		for i in 6:
			var angle := (TAU * float(i) / 6.0) + age * 2.4
			var radius := 20.0 + fmod(float(i) * 5.0, 12.0)
			var center := Vector2(cos(angle), sin(angle)) * radius - Vector2(0, progress * 14.0)
			draw_circle(center, 5.5, Color(1.0, 0.25, 0.02, alpha * 0.85))
			draw_circle(center - Vector2(0, 1.5), 2.5, Color(1.0, 0.85, 0.18, alpha))
		return

	# Intensity >= 2: True multi-layered fire burst + shockwave + rising embers
	var shock_radius := lerpf(22.0, 96.0, progress)
	draw_arc(Vector2.ZERO, shock_radius, 0.0, TAU, 40, Color(1.0, 0.42, 0.04, alpha * 0.8), 5.0 * (1.0 - progress * 0.6), true)
	draw_arc(Vector2.ZERO, shock_radius * 0.75, 0.0, TAU, 36, Color(1.0, 0.86, 0.2, alpha * 0.65), 3.0, true)

	var flame_count := 14
	for i in flame_count:
		var base_angle := (TAU * float(i) / float(flame_count)) + age * 2.6
		var radial := lerpf(18.0, 54.0, progress) + sin(age * 16.0 + float(i) * 1.7) * 5.0
		var center := Vector2(cos(base_angle), sin(base_angle)) * radial - Vector2(0, progress * 26.0)
		var flame_size := lerpf(11.0, 4.5, progress)
		# Outer crimson/orange flame tongue
		var tip := center + Vector2(sin(age * 14.0 + float(i)) * 4.0, -flame_size * 1.65)
		var tongue := PackedVector2Array([
			center + Vector2(-flame_size * 0.7, 2.0),
			tip,
			center + Vector2(flame_size * 0.7, 2.0),
		])
		draw_colored_polygon(tongue, Color(1.0, 0.22, 0.02, alpha * 0.85))
		draw_circle(center, flame_size * 0.75, Color(1.0, 0.45, 0.05, alpha * 0.9))
		draw_circle(center - Vector2(0, 2.0), flame_size * 0.4, Color(1.0, 0.9, 0.25, alpha))
