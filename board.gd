extends Control

signal path_selected(index: int)

const INK = Color("#ffe5ac")
const SLITHER_SPEED = 960.0

var paths: Array = []
var grid_size := 2
var playable_cells: Dictionary = {}
var obstacles: Dictionary = {}
var crystal_for_arrow: Dictionary = {}
var spacing: float
var cell_spacing: Vector2
var origin: Vector2
var zoom := 1.0
var pan := Vector2.ZERO
var pointer_start := Vector2.ZERO
var pointer_down := false
var panning := false

var active: Array[int] = []
var highlighted := -1
var hint_progress := 0.0
var hint_tween: Tween
var moving := -1
var motion := 0.0
var blocked := false
var animation: Tween
var pulse: Tween
var pulse_origin := Vector2.ZERO
var pulse_heading := Vector2.RIGHT
var pulse_progress := 1.0

func configure(level: Dictionary) -> void:
	paths.clear()
	playable_cells.clear()
	crystal_for_arrow.clear()
	grid_size = int(level["size"])
	update_grid_geometry()
	var shape: String = level["shape"]
	for y in range(grid_size):
		for x in range(grid_size):
			var cell := Vector2i(x, y)
			var offset := ((Vector2(cell) * 2.0 + Vector2.ONE) / grid_size - Vector2.ONE).abs()
			match shape:
				"round":
					if offset.length_squared() > 1.0:
						continue
				"diamond":
					if offset.x + offset.y > 1.05:
						continue
				"octagon":
					if offset.x + offset.y > 1.49:
						continue
			playable_cells[cell] = true
	for point in level["obstacles"]:
		crystal_for_arrow[int(point[2])] = Vector2i(int(point[0]), int(point[1]))
	for route in level["paths"]:
		var path: Array[Vector2i] = []
		for point in route:
			path.append(Vector2i(int(point[0]), int(point[1])))
		paths.append(path)
	reset()

func update_grid_geometry() -> void:
	cell_spacing = (size - Vector2.ONE * 32.0) / (grid_size - 1)
	spacing = minf(cell_spacing.x, cell_spacing.y)
	origin = Vector2.ONE * 16.0
	set_pan(pan)

func reset() -> void:
	if animation and animation.is_running():
		animation.kill()
	if pulse and pulse.is_running():
		pulse.kill()
	pulse_progress = 1.0
	obstacles.clear()
	for cell in crystal_for_arrow.values():
		obstacles[cell] = true
	active.assign(range(paths.size()))
	clear_hint()
	moving = -1
	queue_redraw()

func direction(index: int) -> Vector2i:
	var path: Array = paths[index]
	return (path[-1] - path[-2]).sign()

func occupied() -> Dictionary:
	var cells := obstacles.duplicate()
	for index in active:
		var path: Array = paths[index]
		for segment in range(1, path.size()):
			var cell: Vector2i = path[segment - 1]
			var end: Vector2i = path[segment]
			var step := (end - cell).sign()
			while cell != end:
				cells[cell] = index
				cell += step
			cells[end] = index
	return cells

func can_exit(index: int) -> bool:
	return has_clear_exit(index, occupied())

func find_hint() -> int:
	var cells := occupied()
	for index in active:
		if has_clear_exit(index, cells):
			return index
	return -1

func has_clear_exit(index: int, cells: Dictionary) -> bool:
	var step := direction(index)
	var cell: Vector2i = paths[index][-1] + step
	while playable_cells.has(cell):
		if cells.has(cell):
			return false
		cell += step
	return true

func animate_path(index: int, is_blocked: bool) -> void:
	moving = index
	blocked = is_blocked
	clear_hint()
	motion = 0.0
	animation = create_tween()
	if is_blocked:
		animation.tween_method(_update_motion, 0.0, 1.0, 0.28)
	else:
		var path: Array = paths[index]
		var length := 0.0
		for i in range(1, path.size()):
			length += _point(path[i - 1]).distance_to(_point(path[i]))
		var heading := Vector2(direction(index))
		var edge := maxf(0.0, heading.dot(size))
		var exit_distance := edge - heading.dot(_point(path[-1]))
		var travel := length + exit_distance + 4.0
		animation.tween_method(_update_motion, 0.0, travel, travel / SLITHER_SPEED)
	await animation.finished
	if not is_blocked:
		remove_arrow(index)
		release_light(index)
	moving = -1
	queue_redraw()

func remove_arrow(index: int) -> void:
	active.erase(index)
	if crystal_for_arrow.has(index):
		obstacles.erase(crystal_for_arrow[index])

func release_light(index: int) -> void:
	if pulse and pulse.is_running():
		pulse.kill()
	pulse_heading = Vector2(direction(index))
	var midpoint := size / 2.0
	var tip := (_point(paths[index][-1]) - midpoint) * zoom + midpoint + pan
	var distance := maxf(0.0, pulse_heading.dot(size)) - pulse_heading.dot(tip)
	var edge := tip + pulse_heading * distance
	pulse_origin = edge.clamp(Vector2.ONE * 26.0, size - Vector2.ONE * 26.0)
	pulse_progress = 0.0
	pulse = create_tween()
	pulse.tween_method(_update_pulse, 0.0, 1.0, 0.72)

func _update_pulse(value: float) -> void:
	pulse_progress = value
	queue_redraw()

func _update_motion(value: float) -> void:
	motion = value
	queue_redraw()

func toggle_zoom() -> void:
	zoom = 2.5 if zoom == 1.0 else 1.0
	pan = Vector2.ZERO
	queue_redraw()

func set_pan(value: Vector2) -> void:
	var limit := size * (zoom - 1.0) / 2.0
	pan = value.clamp(-limit, limit)
	queue_redraw()

func animate_hint(index: int) -> void:
	clear_hint()
	highlighted = index
	focus_hint()
	hint_tween = create_tween()
	hint_tween.tween_method(update_hint, 0.0, 1.0, 1.35)
	hint_tween.finished.connect(func():
		highlighted = -1
		queue_redraw()
	)

func update_hint(value: float) -> void:
	hint_progress = value
	queue_redraw()

func clear_hint() -> void:
	if hint_tween and hint_tween.is_running():
		hint_tween.kill()
	highlighted = -1
	hint_progress = 0.0
	queue_redraw()

func focus_hint() -> void:
	if zoom > 1.0:
		var target := _point(paths[highlighted][-1])
		set_pan((size / 2.0 - target) * zoom)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and pointer_down:
		if zoom > 1.0 and (panning or event.position.distance_to(pointer_start) > 8.0):
			panning = true
			set_pan(pan + event.relative)
			accept_event()
		return
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if event.pressed:
		pointer_start = event.position
		pointer_down = true
		panning = false
		accept_event()
		return
	if not pointer_down:
		return
	pointer_down = false
	accept_event()
	if moving == -1 and not panning and Rect2(Vector2.ZERO, size).has_point(event.position):
		var center := size / 2.0
		select_at((event.position - center - pan) / zoom + center)

func select_at(location: Vector2) -> void:
	var closest := spacing * 0.44
	var selected := -1
	for index in active:
		var path: Array = paths[index]
		for segment in range(1, path.size()):
			var a := _point(path[segment - 1])
			var b := _point(path[segment])
			var distance := Geometry2D.get_closest_point_to_segment(location, a, b).distance_to(location)
			if distance < closest:
				closest = distance
				selected = index
	if selected >= 0:
		path_selected.emit(selected)

func _point(cell: Vector2i) -> Vector2:
	return origin + Vector2(cell) * cell_spacing

func _draw() -> void:
	draw_set_transform(size / 2.0 * (1.0 - zoom) + pan, 0.0, Vector2.ONE * zoom)
	for cell: Vector2i in obstacles:
		var point := _point(cell)
		var radius := spacing * 0.32
		var stone := PackedVector2Array([point + Vector2(0, -radius), point + Vector2(radius, 0),
			point + Vector2(0, radius), point + Vector2(-radius, 0)])
		draw_colored_polygon(stone, Color("#a4a3d4"))
		draw_line(stone[0], stone[2], Color("#55578f"), 1.5, true)
	for index in active:
		_draw_path(index)
	if pulse_progress < 1.0:
		draw_set_transform(Vector2.ZERO)
		draw_light_splash()

func draw_light_splash() -> void:
	var fade := 1.0 - pulse_progress
	var expansion := 1.0 - pow(fade, 2.5)
	var radius := lerpf(12.0, 86.0, expansion)
	var gold := Color("#fcca8b")
	var pale_gold := Color("#fff2c4")
	for layer in range(4, 0, -1):
		draw_circle(pulse_origin, radius * float(layer) / 4.0,
			Color(gold, fade * 0.065), true, -1.0, true)
	draw_arc(pulse_origin, radius * 0.75, 0.0, TAU, 48, Color(gold, fade * 0.5), 2.0, true)
	draw_circle(pulse_origin, 10.0 * fade + 2.0, Color(pale_gold, fade), true, -1.0, true)
	for spark in range(22):
		var angle := spark * 2.399963
		var drift := Vector2.from_angle(angle)
		var speed := 0.42 + float((spark * 7) % 13) / 14.0
		var point := pulse_origin + (drift * speed - pulse_heading * 0.28) * radius
		var spark_size := (1.4 + float(spark % 4) * 0.85) * (0.4 + 0.6 * fade)
		draw_circle(point, spark_size * 2.3, Color(gold, fade * 0.22), true, -1.0, true)
		draw_circle(point, spark_size, Color(pale_gold, fade * 0.94), true, -1.0, true)
		if spark % 5 == 0:
			draw_line(point - drift * spark_size * 3.0, point,
				Color(gold, fade * 0.72), 1.6, true)

func _draw_path(index: int) -> void:
	var color := INK
	var offset := Vector2.ZERO
	var heading := Vector2(direction(index))
	if index == highlighted:
		var strength := 1.0 - smoothstep(0.25, 1.0, hint_progress)
		color = INK.lerp(Color("#88f1cb"), strength)
		var wiggle := sin(hint_progress * TAU * 4.0) * strength * minf(5.0, spacing * 0.24)
		offset = heading.orthogonal() * wiggle
	if index == moving:
		if blocked:
			color = Color("#ff9685")
			offset = heading * sin(motion * PI) * minf(10.0, spacing * 0.18)
	var points := PackedVector2Array()
	for cell in paths[index]:
		points.append(_point(cell) + offset)
	if index == moving and not blocked and motion > 0.0:
		points = _slither_points(points, heading, motion)
	var stroke := clampf(spacing * 0.15, 1.6, 5.0)
	var head_size := minf(8.0, spacing * 0.36)
	draw_polyline(points, color, stroke, true)
	for point in points:
		draw_circle(point, stroke / 2.0, color, true, -1.0, true)
	if crystal_for_arrow.has(index):
		var tail := points[0]
		var radius := minf(6.0, spacing * 0.34)
		draw_colored_polygon(PackedVector2Array([tail + Vector2(0, -radius),
			tail + Vector2(radius, 0), tail + Vector2(0, radius), tail + Vector2(-radius, 0)]),
			Color("#a4a3d4"))
	var tip := points[-1] + heading * head_size
	var wing := heading.orthogonal() * head_size
	draw_colored_polygon(PackedVector2Array([tip, points[-1] - heading * head_size * 0.75 + wing, points[-1] - heading * head_size * 0.75 - wing]), color)

func _slither_points(path: PackedVector2Array, heading: Vector2, travel: float) -> PackedVector2Array:
	# Advance the tail by the same distance as the head, retaining the bends between them.
	var remaining := travel
	var head := path[-1] + heading * travel
	for i in range(1, path.size()):
		var segment_length := path[i - 1].distance_to(path[i])
		if remaining < segment_length:
			var tail := path[i - 1].move_toward(path[i], remaining)
			var points := PackedVector2Array([tail])
			points.append_array(path.slice(i))
			points.append(head)
			return points
		remaining -= segment_length
	return PackedVector2Array([path[-1] + heading * remaining, head])
