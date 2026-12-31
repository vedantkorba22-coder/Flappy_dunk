extends Node2D

var text: String = "+1"
var color: Color = Color.WHITE
var font_size: int = 36
var age: float = 0.0
var duration: float = 0.85
var label: Label

func _ready() -> void:
	z_index = 30
	label = Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.1, 0.04, 0.02, 0.95))
	label.add_theme_constant_override("outline_size", 6)
	if ResourceLoader.exists("res://new folder/Modak-Regular.ttf"):
		label.add_theme_font_override("font", load("res://new folder/Modak-Regular.ttf"))
	label.position = Vector2(-140, -30)
	label.size = Vector2(280, 60)
	label.pivot_offset = Vector2(140, 30)
	add_child(label)

	scale = Vector2(0.5, 0.5)
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2(1.15, 1.15), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "scale", Vector2.ONE, 0.12)

func _process(delta: float) -> void:
	age += delta
	position.y -= 65.0 * delta
	if age > duration * 0.5:
		var fade_progress := (age - duration * 0.5) / (duration * 0.5)
		modulate.a = clampf(1.0 - fade_progress, 0.0, 1.0)
	if age >= duration:
		queue_free()
