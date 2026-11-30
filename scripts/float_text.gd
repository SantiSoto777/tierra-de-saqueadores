extends Label
## Texto que sube y se desvanece sobre el mundo ("+2 Carne cruda").


static func spawn(where: Node2D, text: String, color: Color = Color(1, 0.95, 0.6)) -> void:
	if where == null or not where.is_inside_tree():
		return
	var l := Label.new()
	l.set_script(load("res://scripts/float_text.gd") as Script)
	l.text = text
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02))
	l.add_theme_constant_override("outline_size", 5)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(220, 24)
	l.z_index = 50
	var scene: Node = where.get_tree().current_scene
	scene.add_child(l)
	l.global_position = where.global_position + Vector2(-110, -64)


func _ready() -> void:
	var t := create_tween()
	t.tween_property(self, "position:y", position.y - 36.0, 1.1).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(self, "modulate:a", 0.0, 1.1).set_delay(0.4)
	t.tween_callback(queue_free)
