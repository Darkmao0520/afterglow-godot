extends "res://board.gd"

var damage_values: Array[int] = []
var show_damage := true

func _draw() -> void:
	draw_set_transform(size / 2.0 * (1.0 - zoom) + pan, 0.0, Vector2.ONE * zoom)
	var lattice := Color("#303d78")
	for column in range(grid_dimensions.x):
		var x := origin.x + cell_spacing.x * column
		draw_line(Vector2(x, 5), Vector2(x, size.y - 5), lattice)
	for row in range(grid_dimensions.y):
		var y := origin.y + cell_spacing.y * row
		draw_line(Vector2(5, y), Vector2(size.x - 5, y), lattice)
	super._draw()
	if not show_damage:
		return
	draw_set_transform(size / 2.0 * (1.0 - zoom) + pan, 0.0, Vector2.ONE * zoom)
	var font := get_theme_default_font()
	var font_size := clampi(roundi(spacing * 0.48), 9, 15)
	for index in active:
		if animations.has(index):
			continue
		var path: Array = paths[index]
		var value := str(damage_values[index])
		var text_width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var center := damage_badge_center(path)
		var badge_size := Vector2(text_width + 5.0, font_size + 2.0)
		var badge := Rect2(center - badge_size / 2.0, badge_size)
		draw_rect(badge, Color("#14132e"))
		draw_rect(badge, Color(arrow_colors[index], 0.72), false, 1.0)
		var point := center + Vector2(-text_width / 2.0, font_size * 0.32)
		draw_string(font, point, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("#fff3df"))
	draw_set_transform(Vector2.ZERO)

func damage_badge_center(path: Array) -> Vector2:
	var start := _point(path[0])
	var best_center := start
	var best_length := 0.0
	for i in range(1, path.size()):
		var heading: Vector2i = (path[i] - path[i - 1]).sign()
		var is_tip := i == path.size() - 1
		if not is_tip and (path[i + 1] - path[i]).sign() == heading:
			continue
		var end := _point(path[i])
		var run := end - start
		if is_tip:
			# The arrowhead extends backward onto the last straight run.
			run -= run.normalized() * minf(8.0, spacing * 0.36) * 0.75
		if run.length_squared() > best_length:
			best_length = run.length_squared()
			best_center = start + run * 0.5
		start = end
	return best_center

func _draw_path(index: int) -> void:
	if not animations.has(index):
		var points := PackedVector2Array()
		for cell in paths[index]:
			points.append(_point(cell))
		draw_polyline(points, Color(arrow_colors.get(index, INK), 0.22),
			clampf(spacing * 0.32, 3.5, 9.0), true)
	super._draw_path(index)
