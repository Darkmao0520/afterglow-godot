extends Control

signal path_selected(index: int)

const INK = Color("#ffe5ac")
const SLITHER_SPEED = 960.0
const ACCENT_COLORS = [Color("#7bdcff"), Color("#ffaaee"), Color("#c8acff"), Color("#ffa980"),
	Color("#91efae"), Color("#f5a0a0"), Color("#a6bbff")]
const LINE_COLORS = [Color("#b7a4ff"), Color("#84c1ed"), Color("#87c9b3"),
	Color("#dba3cd"), Color("#c0c784")]

var paths: Array = []
var arrow_colors: Dictionary = {}
var grid_dimensions := Vector2i(2, 2)
var obstacles: Dictionary = {}
var crystal_for_arrow: Dictionary = {}
var line_for_arrow: Dictionary = {}
var spacing: float
var cell_spacing: Vector2
var origin: Vector2
var zoom := 1.0
var pan := Vector2.ZERO
var pointers: Dictionary = {}
var wormhole: Array[Vector2i] = []

var active: Array[int] = []
var highlighted := -1
var hint_progress := 0.0
var hint_tween: Tween
var animations: Dictionary = {}
var splashes: Array[Dictionary] = []

func configure(level: Dictionary) -> void:
	paths.clear()
	crystal_for_arrow.clear()
	line_for_arrow.clear()
	wormhole.clear()
	for point in level.get("wormhole", []):
		wormhole.append(Vector2i(int(point[0]), int(point[1])))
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
	arrow_colors.clear()
	var accent_count := mini(int(level.get("random_color_arrows", 0)), paths.size())
	if accent_count > 0:
		var indices: Array = range(paths.size())
		indices.shuffle()
		var palette := ACCENT_COLORS.duplicate()
		palette.shuffle()
		for i in range(mini(accent_count, palette.size())):
			arrow_colors[indices[i]] = palette[i]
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
	for splash in splashes:
		splash["tween"].kill()
		splash.erase("tween")
	splashes.clear()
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
	return not exit_route(index, cells).is_empty()

func exit_route(index: int, cells: Dictionary) -> Array[Vector2i]:
	var step := direction(index)
	var tip: Vector2i = paths[index][-1]
	var cell := tip + step
	var portal_route: Array[Vector2i] = [tip]
	while Rect2i(Vector2i.ZERO, grid_dimensions).has_point(cell):
		if cells.has(cell):
			return []
		var portal_index := wormhole.find(cell)
		if portal_index >= 0 and portal_route.size() == 1:
			var destination := wormhole[1 - portal_index]
			if cells.has(destination):
				return []
			portal_route.assign([cell, destination])
			cell = destination
		cell += step
	return portal_route

func animate_path(index: int, is_blocked: bool) -> void:
	if not can_select(index):
		return
	if highlighted == index:
		clear_hint()
	var route := exit_route(index, occupied()) if not is_blocked else []
	var tween := create_tween()
	animations[index] = {"motion": 0.0, "blocked": is_blocked, "tween": tween}
	if is_blocked:
		tween.tween_method(_update_motion.bind(index), 0.0, 1.0, 0.28)
	else:
		var path: Array = paths[index]
		var length := 0.0
		for i in range(1, path.size()):
			length += _point(path[i - 1]).distance_to(_point(path[i]))
		var heading := Vector2(direction(index))
		var exit_start := _point(route[-1])
		var edge := maxf(0.0, heading.dot(size))
		var travel := length + edge - heading.dot(exit_start) + 4.0
		if route.size() == 2:
			var entry := _point(route[0])
			var approach := _point(path[-1]).distance_to(entry)
			animations[index]["portal_entry"] = entry
			animations[index]["portal_exit"] = exit_start
			animations[index]["portal_approach"] = approach
			animations[index]["path_length"] = length
			travel += approach
		tween.tween_method(_update_motion.bind(index), 0.0, travel, travel / SLITHER_SPEED)
	await tween.finished
	animations.erase(index)
	if not is_blocked:
		remove_arrow(index)
		release_light(index, route[-1])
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

func release_light(index: int, exit_start: Vector2i) -> void:
	var heading := Vector2(direction(index))
	var midpoint := size / 2.0
	var tip := (_point(exit_start) - midpoint) * zoom + midpoint + pan
	var distance := maxf(0.0, heading.dot(size)) - heading.dot(tip)
	var edge := tip + heading * distance
	var tween := create_tween()
	var splash := {
		"origin": edge.clamp(Vector2.ONE * 26.0, size - Vector2.ONE * 26.0),
		"heading": heading,
		"progress": 0.0,
		"tween": tween,
	}
	splashes.append(splash)
	tween.tween_method(_update_splash.bind(splash), 0.0, 1.0, 0.72)
	tween.finished.connect(func():
		splash.erase("tween")
		splashes.erase(splash)
		queue_redraw()
	)

func _update_splash(value: float, splash: Dictionary) -> void:
	splash["progress"] = value
	queue_redraw()

func _update_motion(value: float, index: int) -> void:
	animations[index]["motion"] = value
	queue_redraw()

func toggle_zoom() -> void:
	zoom = maxf(2.5, float(maxi(grid_dimensions.x, grid_dimensions.y)) / 12.0) if zoom == 1.0 else 1.0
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
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		if event.canceled:
			pointers.erase(event.index)
		else:
			handle_pointer(event.index, event.position, event.pressed)
		accept_event()
	elif event is InputEventScreenDrag and pointers.has(event.index):
		drag_pointer(event.index, event.position, event.relative)
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		handle_pointer(-1, event.position, event.pressed)
		accept_event()
	elif event is InputEventMouseMotion and pointers.has(-1):
		drag_pointer(-1, event.position, event.relative)

func handle_pointer(id: int, position: Vector2, pressed: bool) -> void:
	if pressed:
		pointers[id] = {"start": position, "dragging": false}
		return
	if not pointers.has(id):
		return
	var dragging: bool = pointers[id]["dragging"]
	pointers.erase(id)
	if not dragging and Rect2(Vector2.ZERO, size).has_point(position):
		var center := size / 2.0
		select_at((position - center - pan) / zoom + center)

func drag_pointer(id: int, position: Vector2, relative: Vector2) -> void:
	if zoom > 1.0 and (pointers[id]["dragging"] or position.distance_to(pointers[id]["start"]) > 8.0):
		pointers[id]["dragging"] = true
		set_pan(pan + relative)

func select_at(location: Vector2) -> void:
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
	if selected >= 0:
		path_selected.emit(selected)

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
	for cell in wormhole:
		var point := _point(cell)
		var radius := minf(13.0, spacing * 0.4)
		draw_circle(point, radius, Color("#211641"), true, -1.0, true)
		draw_circle(point, radius, Color("#78f4d9"), false, 2.0, true)
		draw_arc(point, radius * 0.56, 0.3, TAU - 1.0, 20, Color("#bda5ff"), 2.0, true)
	for index in active:
		_draw_path(index)
	draw_set_transform(Vector2.ZERO)
	for splash in splashes:
		draw_light_splash(splash["origin"], splash["heading"], splash["progress"])

func draw_light_splash(pulse_origin: Vector2, pulse_heading: Vector2, progress: float) -> void:
	var fade := 1.0 - progress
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
	var color: Color = arrow_colors.get(index, INK)
	var offset := Vector2.ZERO
	var heading := Vector2(direction(index))
	if index == highlighted:
		var strength := 1.0 - smoothstep(0.25, 1.0, hint_progress)
		color = color.lerp(Color("#88f1cb"), strength)
		var wiggle := sin(hint_progress * TAU * 4.0) * strength * minf(5.0, spacing * 0.24)
		offset = heading.orthogonal() * wiggle
	var state: Dictionary = animations.get(index, {})
	var motion: float = state.get("motion", 0.0)
	var blocked: bool = state.get("blocked", false)
	if blocked:
		color = Color("#ff9685")
		offset = heading * sin(motion * PI) * minf(10.0, spacing * 0.18)
	var points := PackedVector2Array()
	for cell in paths[index]:
		points.append(_point(cell) + offset)
	var stroke := clampf(spacing * 0.15, 1.6, 5.0)
	if not blocked and motion > 0.0:
		points = _slither_points(points, heading, motion)
		if state.has("portal_entry") and motion >= state["portal_approach"]:
			var beyond: float = motion - state["portal_approach"]
			var path_length: float = state["path_length"]
			if beyond < path_length:
				points[points.size() - 1] = state["portal_entry"]
				draw_polyline(points, color, stroke, true)
			var arrival: Vector2 = state["portal_exit"]
			points = PackedVector2Array([
				arrival + heading * maxf(0.0, beyond - path_length),
				arrival + heading * beyond,
			])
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
	if line_for_arrow.has(index):
		draw_circle(points[0], maxf(1.8, spacing * 0.26), line_for_arrow[index]["color"], true)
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
