extends Control

signal path_selected(index: int)

const ArrowTheme = preload("res://scripts/managers/arrow_theme_manager.gd")
const SLITHER_SPEED = 960.0
const LINE_COLORS = [Color("#b7a4ff"), Color("#84c1ed"), Color("#87c9b3"),
	Color("#dba3cd"), Color("#c0c784")]

var paths: Array = []
var arrow_theme := ArrowTheme.new()
var grid_dimensions := Vector2i(2, 2)
var obstacles: Dictionary = {}
var crystal_for_arrow: Dictionary = {}
var line_for_arrow: Dictionary = {}
var spacing: float
var cell_spacing: Vector2
var origin: Vector2
var magnify_enabled := false
var zoom := 1.0
var pan := Vector2.ZERO
var pointers: Dictionary = {}

var active: Array[int] = []
var highlighted := -1
var hint_progress := 0.0
var hint_tween: Tween
var animations: Dictionary = {}
func set_arrow_theme(value: ArrowTheme) -> void:
	if arrow_theme.changed.is_connected(queue_redraw):
		arrow_theme.changed.disconnect(queue_redraw)
	arrow_theme = value
	arrow_theme.changed.connect(queue_redraw)
	queue_redraw()

func configure(level: Dictionary) -> void:
	paths.clear()
	crystal_for_arrow.clear()
	line_for_arrow.clear()
	grid_dimensions = Vector2i(int(level["width"]), int(level["height"]))
	for point in level["obstacles"]:
		crystal_for_arrow[int(point[2])] = Vector2i(int(point[0]), int(point[1]))
	for line in level.get("line_blocks", []):
		var start := Vector2i(int(line[0][0]), int(line[0][1]))
		var end := Vector2i(int(line[1][0]), int(line[1][1]))
		var step := (end - start).sign()
		var line_cells: Array[Vector2i] = [start]
		while line_cells[-1] != end:
			line_cells.append(line_cells[-1] + step)
		line_for_arrow[int(line[2])] = {"cells": line_cells,
			"color": LINE_COLORS[line_for_arrow.size() % LINE_COLORS.size()]}
	for route in level["paths"]:
		var path: Array[Vector2i] = []
		for point in route:
			path.append(Vector2i(int(point[0]), int(point[1])))
		paths.append(path)
	update_grid_geometry()
	reset()

func update_grid_geometry() -> void:
	cell_spacing = (size - Vector2.ONE * 32.0) / (Vector2(grid_dimensions) - Vector2.ONE)
	spacing = minf(cell_spacing.x, cell_spacing.y)
	origin = Vector2.ONE * 16.0
	set_pan(pan)

func reset() -> void:
	for state in animations.values():
		state["tween"].kill()
	animations.clear()
	pointers.clear()
	obstacles.clear()
	for cell in crystal_for_arrow.values():
		obstacles[cell] = true
	for line in line_for_arrow.values():
		for cell in line["cells"]:
			obstacles[cell] = true
	active.assign(range(paths.size()))
	clear_hint()
	queue_redraw()

func direction(index: int) -> Vector2i:
	var path: Array = paths[index]
	return (path[-1] - path[-2]).sign()

func occupied() -> Dictionary:
	var cells := obstacles.duplicate()
	for index in active:
		if animations.has(index) and not animations[index]["blocked"]:
			clear_linked_obstacles(index, cells)
			continue
		var path: Array = paths[index]
		for segment in range(1, path.size()):
			var cell: Vector2i = path[segment - 1]
			var end: Vector2i = path[segment]
			var step := (end - cell).sign()
			while cell != end:
				cells[cell] = index
				if step.x != 0 and step.y != 0:
					cells[Vector2(cell) + Vector2(step) * 0.5] = index
				cell += step
			cells[end] = index
	return cells

func can_select(index: int) -> bool:
	return active.has(index) and not animations.has(index)

func can_exit(index: int) -> bool:
	return has_clear_exit(index, occupied())

func find_hint() -> int:
	var cells := occupied()
	for index in active:
		if not animations.has(index) and has_clear_exit(index, cells):
			return index
	return -1

func has_clear_exit(index: int, cells: Dictionary) -> bool:
	var step := direction(index)
	var cell: Vector2i = paths[index][-1] + step
	while Rect2i(Vector2i.ZERO, grid_dimensions).has_point(cell):
		if cells.has(cell):
			return false
		if step.x != 0 and step.y != 0 and cells.has(Vector2(cell) - Vector2(step) * 0.5):
			return false
		cell += step
	return true

func animate_path(index: int, is_blocked: bool) -> void:
	if not can_select(index):
		return
	if highlighted == index:
		clear_hint()
	var tween := create_tween()
	animations[index] = {"motion": 0.0, "blocked": is_blocked, "tween": tween}
	if is_blocked:
		tween.tween_method(_update_motion.bind(index), 0.0, 1.0, ArrowTheme.BLOCKED_DURATION)
	else:
		var path: Array = paths[index]
		var length := 0.0
		for i in range(1, path.size()):
			length += _point(path[i - 1]).distance_to(_point(path[i]))
		var heading := exit_heading(index)
		var exit_distance := distance_to_edge(_point(path[-1]), heading)
		var travel := length + exit_distance + 4.0
		animations[index]["travel"] = travel
		tween.tween_method(_update_motion.bind(index), 0.0, travel, travel / SLITHER_SPEED)
	await tween.finished
	animations.erase(index)
	if not is_blocked:
		remove_arrow(index)
	queue_redraw()

func remove_arrow(index: int) -> void:
	active.erase(index)
	clear_linked_obstacles(index, obstacles)

func clear_linked_obstacles(index: int, cells: Dictionary) -> void:
	if crystal_for_arrow.has(index):
		cells.erase(crystal_for_arrow[index])
	if line_for_arrow.has(index):
		for cell in line_for_arrow[index]["cells"]:
			cells.erase(cell)

func exit_heading(index: int) -> Vector2:
	return (Vector2(direction(index)) * cell_spacing).normalized()

func distance_to_edge(point: Vector2, heading: Vector2) -> float:
	var horizontal := INF
	var vertical := INF
	if heading.x != 0.0:
		var edge_x := size.x if heading.x > 0.0 else 0.0
		horizontal = (edge_x - point.x) / heading.x
	if heading.y != 0.0:
		var edge_y := size.y if heading.y > 0.0 else 0.0
		vertical = (edge_y - point.y) / heading.y
	return maxf(0.0, minf(horizontal, vertical))

func _update_motion(value: float, index: int) -> void:
	animations[index]["motion"] = value
	queue_redraw()

func toggle_zoom() -> void:
	magnify_enabled = not magnify_enabled
	zoom = 1.0
	pointers.clear()
	pan = Vector2.ZERO
	queue_redraw()

func magnified_scale() -> float:
	return maxf(2.5, float(maxi(grid_dimensions.x, grid_dimensions.y)) / 12.0)

func set_pan(value: Vector2) -> void:
	var limit := size * (zoom - 1.0) / 2.0
	pan = value.clamp(-limit, limit)
	queue_redraw()

func animate_hint(index: int) -> void:
	clear_hint()
	highlighted = index
	focus_hint()
	hint_tween = create_tween()
	hint_tween.tween_method(update_hint, 0.0, 1.0, ArrowTheme.HINT_DURATION)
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
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		if event.canceled:
			pointers.erase(event.index)
			queue_redraw()
		else:
			handle_pointer(event.index, event.position, event.pressed)
		accept_event()
	elif event is InputEventScreenDrag and pointers.has(event.index):
		drag_pointer(event.index, event.position, event.relative)
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		handle_pointer(-1, event.position, event.pressed)
		accept_event()
	elif event is InputEventMouseButton and event.pressed and magnify_enabled:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			var factor := 1.2 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.2
			set_zoom_around(zoom * factor, event.position, event.position)
			accept_event()
	elif event is InputEventMouseMotion and pointers.has(-1):
		drag_pointer(-1, event.position, event.relative)

func handle_pointer(id: int, position: Vector2, pressed: bool) -> void:
	if pressed:
		pointers[id] = {"start": position, "position": position, "dragging": false,
			"arrow": arrow_at(board_point(position))}
		queue_redraw()
		if magnify_enabled and id >= 0 and touch_ids().size() >= 2:
			for touch_id in touch_ids():
				pointers[touch_id]["dragging"] = true
		return
	if not pointers.has(id):
		return
	var dragging: bool = pointers[id]["dragging"]
	pointers.erase(id)
	queue_redraw()
	if not dragging and Rect2(Vector2.ZERO, size).has_point(position):
		select_at(board_point(position))

func touch_ids() -> Array[int]:
	var ids: Array[int] = []
	for id in pointers:
		if id >= 0:
			ids.append(id)
	return ids

func drag_pointer(id: int, position: Vector2, relative: Vector2) -> void:
	if not magnify_enabled:
		return
	var previous: Vector2 = pointers[id]["position"]
	pointers[id]["position"] = position
	var touches := touch_ids() if id >= 0 else []
	if touches.size() >= 2:
		var other_id: int
		if id == touches[0]:
			other_id = touches[1]
		elif id == touches[1]:
			other_id = touches[0]
		else:
			return
		pinch_and_pan(previous, position, pointers[other_id]["position"])
	elif zoom > 1.0 and (pointers[id]["dragging"] or position.distance_to(pointers[id]["start"]) > 8.0):
		pointers[id]["dragging"] = true
		set_pan(pan + relative)

func pinch_and_pan(previous: Vector2, position: Vector2, other: Vector2) -> void:
	var previous_midpoint := (previous + other) * 0.5
	var midpoint := (position + other) * 0.5
	var previous_distance := previous.distance_to(other)
	var scale_change := 1.0
	if previous_distance >= 8.0:
		scale_change = position.distance_to(other) / previous_distance
	set_zoom_around(zoom * scale_change, previous_midpoint, midpoint)

func set_zoom_around(target_zoom: float, origin_point: Vector2, destination_point: Vector2) -> void:
	var previous_zoom := zoom
	zoom = clampf(target_zoom, 1.0, magnified_scale() * 2.0)
	var center := size * 0.5
	set_pan(destination_point - center - (origin_point - center - pan) * zoom / previous_zoom)

func board_point(position: Vector2) -> Vector2:
	var center := size / 2.0
	return (position - center - pan) / zoom + center

func select_at(location: Vector2) -> void:
	var selected := arrow_at(location)
	if selected >= 0:
		path_selected.emit(selected)

func arrow_at(location: Vector2) -> int:
	var closest := spacing * 0.44
	var selected := -1
	for index in active:
		if animations.has(index):
			continue
		var path: Array = paths[index]
		for segment in range(1, path.size()):
			var a := _point(path[segment - 1])
			var b := _point(path[segment])
			var distance := Geometry2D.get_closest_point_to_segment(location, a, b).distance_to(location)
			if distance < closest:
				closest = distance
				selected = index
	return selected

func _point(cell: Vector2i) -> Vector2:
	return origin + Vector2(cell) * cell_spacing

func _draw() -> void:
	draw_set_transform(size / 2.0 * (1.0 - zoom) + pan, 0.0, Vector2.ONE * zoom)
	for cell: Vector2i in crystal_for_arrow.values():
		if not obstacles.has(cell):
			continue
		var point := _point(cell)
		var radius := spacing * 0.32
		var stone := PackedVector2Array([point + Vector2(0, -radius), point + Vector2(radius, 0),
			point + Vector2(0, radius), point + Vector2(-radius, 0)])
		draw_colored_polygon(stone, Color("#a4a3d4"))
		draw_line(stone[0], stone[2], Color("#55578f"), 1.5, true)
	for line in line_for_arrow.values():
		var cells: Array[Vector2i] = line["cells"]
		if obstacles.has(cells[0]):
			var start := _point(cells[0])
			var end := _point(cells[-1])
			var width := maxf(2.0, spacing * 0.3)
			draw_line(start, end, line["color"], width, true)
			draw_circle(start, width * 0.5, line["color"], true)
			draw_circle(end, width * 0.5, line["color"], true)
	for index in active:
		_draw_path(index)
	draw_set_transform(Vector2.ZERO)

func _draw_path(index: int) -> void:
	var color := arrow_theme.arrow_color(index)
	var outline := arrow_theme.outline_color()
	var heading := exit_heading(index)
	if index == highlighted:
		var pulse := sin(hint_progress * PI)
		var hint_color := Color("#A15C00") if arrow_theme.light_background else Color("#FFD166")
		color = color.lerp(hint_color, 0.8 * pulse)
	for pointer in pointers.values():
		if pointer.arrow == index and not pointer.dragging:
			color = color.lightened(0.14)
			break
	var state: Dictionary = animations.get(index, {})
	var motion: float = state.get("motion", 0.0)
	var blocked: bool = state.get("blocked", false)
	var offset := Vector2.ZERO
	var opacity := 1.0
	if blocked:
		var flash := sin(motion * PI)
		var blocked_color := Color("#B91C1C") if arrow_theme.light_background else Color("#FF8A80")
		color = color.lerp(blocked_color, flash)
		if arrow_theme.visual_effects:
			offset = heading * flash * minf(6.0, spacing * 0.12)
	elif motion > 0.0:
		opacity = 1.0 - smoothstep(ArrowTheme.ESCAPE_FADE_START, 1.0, motion / float(state["travel"]))
	var points := PackedVector2Array()
	for cell in paths[index]:
		points.append(_point(cell) + offset)
	if not blocked and motion > 0.0:
		points = _slither_points(points, heading, motion)
	var stroke := clampf(spacing * 0.15, 1.6, 5.0)
	var outline_width := minf(ArrowTheme.OUTLINE_WIDTH, spacing * 0.05)
	var outer_stroke := stroke + outline_width * 2.0
	var head_size := minf(8.0, spacing * 0.29)
	if not arrow_theme.light_background and arrow_theme.visual_effects:
		draw_polyline(points, Color(color, opacity * ArrowTheme.GLOW_OPACITY),
			outer_stroke + minf(3.0, spacing * 0.10), true)
	draw_polyline(points, Color(outline, opacity), outer_stroke, true)
	for point in points:
		draw_circle(point, outer_stroke * 0.5, Color(outline, opacity), true, -1.0, true)
	draw_polyline(points, Color(color, opacity), stroke, true)
	for point in points:
		draw_circle(point, stroke * 0.5, Color(color, opacity), true, -1.0, true)
	var head := points[-1]
	draw_arrowhead(head, heading, head_size + outline_width, Color(outline, opacity))
	draw_arrowhead(head, heading, head_size, Color(color, opacity))
	if crystal_for_arrow.has(index):
		var tail := points[0]
		var radius := minf(6.0, spacing * 0.34)
		draw_colored_polygon(PackedVector2Array([tail + Vector2(0, -radius),
			tail + Vector2(radius, 0), tail + Vector2(0, radius), tail + Vector2(-radius, 0)]),
			Color(Color("#a4a3d4"), opacity))
	if line_for_arrow.has(index):
		draw_circle(points[0], maxf(1.8, spacing * 0.26), Color(line_for_arrow[index]["color"], opacity), true, -1.0, true)

func draw_arrowhead(head: Vector2, heading: Vector2, radius: float, color: Color) -> void:
	var wing := heading.orthogonal() * radius
	var base := head - heading * radius * 0.75
	draw_colored_polygon(PackedVector2Array([head + heading * radius, base + wing, base - wing]), color)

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
