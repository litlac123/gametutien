extends Node2D
## Chữ sát thương / chí mạng / hồi máu bay lên mượt mà (FloatingText).

var _label: Label
var _vel: Vector2 = Vector2(0.0, -58.0)
var _age: float = 0.0
var _duration: float = 0.9

func setup(text: String, color: Color, is_big: bool) -> void:
	z_index = 50
	_label = Label.new()
	_label.text = text
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 23 if is_big else 15)
	_label.add_theme_color_override("font_color", color)
	_label.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.08, 0.95))
	_label.add_theme_constant_override("outline_size", 5 if is_big else 4)
	_label.position = Vector2(-70.0, -14.0)
	_label.custom_minimum_size = Vector2(140.0, 28.0)
	add_child(_label)
	_vel = Vector2(randf_range(-24.0, 24.0), -76.0 if is_big else -54.0)
	_duration = 1.05 if is_big else 0.82
	if is_big:
		scale = Vector2(1.25, 1.25)

func _process(delta: float) -> void:
	_age += delta
	position += _vel * delta
	_vel *= 0.94
	var t := _age / _duration
	if t > 0.65:
		modulate.a = clampf((1.0 - t) / 0.35, 0.0, 1.0)
	if _age >= _duration:
		queue_free()
