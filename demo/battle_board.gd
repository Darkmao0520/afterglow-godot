extends "res://board.gd"

var damage_values: Array[int] = []

func _draw() -> void:
	super._draw()
	draw_set_transform(size / 2.0 * (1.0 - zoom) + pan, 0.0, Vector2.ONE * zoom)
	var font := get_theme_default_font()
	var font_size := clampi(roundi(spacing * 0.48), 9, 15)
	for index in active:
		if animations.has(index):
			continue
		var path: Array = paths[index]
		var value := str(damage_values[index])
		var text_width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var stem := _point(path[0])
		var tangent := Vector2(path[1] - path[0]).normalized()
		var point := stem + tangent.orthogonal() * (font_size * 0.57) + Vector2(-text_width / 2, font_size * 0.32)
		draw_string_outline(font, point, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color("#241737"))
		draw_string(font, point, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("#fff3df"))
	draw_set_transform(Vector2.ZERO)
