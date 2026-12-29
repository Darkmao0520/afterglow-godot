extends Control

signal path_selected(index: int)
signal pinch_zoomed(scale: float)

const ArrowVisual = preload("res://arrow_visual.gd")
const ArrowTheme = preload("res://scripts/managers/arrow_theme_manager.gd")
const SLITHER_SPEED = 960.0
const COMET_SLITHER_SPEED = 760.0
const COMET_MIN_DURATION = 0.50
const LINE_COLORS = [Color("#b7a4ff"), Color("#84c1ed"), Color("#87c9b3"),
	Color("#dba3cd"), Color("#c0c784")]

var paths: Array = []
var single_cell_directions: Dictionary = {}
var palette_indices := PackedInt32Array()
var arrow_theme := ArrowTheme.new()
var allow_universal_palette := true
var arrow_size_scale := 1.0
var enlarge_pressed_arrowhead := false
var grid_dimensions := Vector2i(2, 2)
var obstacles: Dictionary = {}
var countdown_cells: Array[Vector2i] = []
var countdown_start := 0
var countdown_remaining := 0
var crystal_for_arrow: Dictionary = {}
var line_for_arrow: Dictionary = {}
var spacing: float
var cell_spacing: Vector2
var origin: Vector2
var grid_guides: Dictionary = {}
var show_grid_lines := true:
	set(enabled):
		show_grid_lines = enabled
		queue_redraw()
var magnify_enabled := false
const DEFAULT_ZOOM := 0.8
const MIN_ZOOM := 0.6
const MAX_ZOOM := 2.0
var zoom := DEFAULT_ZOOM
var pan := Vector2.ZERO
var pointers: Dictionary = {}

var active: Array[int] = []
var highlighted := -1
var hint_progress := 0.0
var hint_tween: Tween
var hint_phrase := ""
var hint_callout := Node2D.new()
var hint_bubble_style := StyleBoxFlat.new()
var animations: Dictionary = {}
var arrow_layer := Node2D.new()
var arrow_visuals: Array[ArrowVisual] = []

func _ready() -> void:
	add_child(arrow_layer)
	add_child(hint_callout)
	hint_bubble_style.set_corner_radius_all(10)
	hint_callout.draw.connect(draw_hint_callout)

func set_arrow_theme(value: ArrowTheme) -> void:
	if arrow_theme.changed.is_connected(queue_redraw):
		arrow_theme.changed.disconnect(queue_redraw)
	arrow_theme = value
	arrow_theme.changed.connect(queue_redraw)
	queue_redraw()

func configure(level: Dictionary, assignments := PackedInt32Array()) -> void:
	active.clear()
	for visual in arrow_visuals:
		visual.hide()
		visual.queue_free()
	arrow_visuals.clear()
	paths.clear()
	single_cell_directions.clear()
	for entry in level.get("single_cell_directions", []):
		var heading := Vector2i(int(entry[1]), int(entry[2]))
		if absi(heading.x) + absi(heading.y) == 1:
			single_cell_directions[int(entry[0])] = heading
	var countdown: Array = level.get("countdown_block", [])
	countdown_cells.clear()
	countdown_start = 0
	if not countdown.is_empty():
		countdown_cells.append(Vector2i(int(countdown[0]), int(countdown[1])))
		countdown_start = int(countdown[2])
		for key in ["additional_countdown_block", "third_countdown_block", "fourth_countdown_block", "fifth_countdown_block", "sixth_countdown_block", "seventh_countdown_block"]:
			var extra: Array = level.get(key, [])
			if not extra.is_empty():
				countdown_cells.append(Vector2i(int(extra[0]), int(extra[1])))
		for cell in level.get("extra_countdown_cells", []):
			countdown_cells.append(Vector2i(int(cell[0]), int(cell[1])))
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
		var visual := ArrowVisual.new()
		arrow_layer.add_child(visual)
		arrow_visuals.append(visual)
	if assignments.size() == paths.size():
		palette_indices = assignments
	else:
		palette_indices.resize(paths.size())
		palette_indices.fill(-1)
	update_grid_geometry()
	reset()

func update_grid_geometry(arrow_spacing := 0.0, grid_rect := Rect2()) -> void:
	if not grid_rect.has_area():
		grid_rect = Rect2(Vector2.ZERO, size)
	cell_spacing = (grid_rect.size - Vector2.ONE * 32.0) / (Vector2(grid_dimensions) - Vector2.ONE)
	spacing = minf(cell_spacing.x, cell_spacing.y)
	origin = grid_rect.position + Vector2.ONE * 16.0
	var style_spacing := arrow_spacing if arrow_spacing > 0.0 else spacing
	var stroke := clampf(style_spacing * 0.15, 1.6, 5.0) * arrow_size_scale
	var border_width := minf(ArrowTheme.OUTLINE_WIDTH, style_spacing * 0.05) * arrow_size_scale
	var head_radius := minf(8.0, style_spacing * 0.29) * arrow_size_scale
	for index in range(arrow_visuals.size()):
		var points := PackedVector2Array()
		for cell in paths[index]:
			points.append(_point(cell))
		if points.size() == 1:
			var center := points[0]
			var heading := Vector2(direction(index))
			points[0] = center - heading * minf(12.0, spacing * 0.22)
			points.append(center + heading * minf(5.0, spacing * 0.08))
		var crystal := crystal_for_arrow.has(index)
		var marker_radius := 0.0
		var marker_color := Color("#a4a3d4")
		if crystal:
			marker_radius = minf(6.0, spacing * 0.34)
		elif line_for_arrow.has(index):
			marker_radius = maxf(1.8, spacing * 0.26)
			marker_color = line_for_arrow[index]["color"]
		arrow_visuals[index].set_geometry(points, stroke, border_width, head_radius,
			marker_radius, marker_color, crystal)
	update_grid_guides()
	set_pan(pan)

func update_grid_guides() -> void:
	grid_guides.clear()
	if spacing <= 0.0:
		return
	for index in active:
		if animations.has(index) and not animations[index]["blocked"]:
			continue
		var step := direction(index)
		if step == Vector2i.ZERO:
			continue
		var cell: Vector2i = paths[index][-1]
		var key := Vector3i(step.x, step.y, step.x * cell.y - step.y * cell.x)
		var heading := exit_heading(index)
		var visual := arrow_visuals[index]
		var start := visual.resting_points[-1] + heading * visual.head_outline.polygon[0].x
		# Keep the furthest upstream start for collinear guides.
		if not grid_guides.has(key) or start.dot(heading) < grid_guides[key].dot(heading):
			grid_guides[key] = start

func draw_grid_guides(offset: Vector2) -> void:
	var dashes := PackedVector2Array()
	var dash := minf(5.0, spacing * 0.4) * zoom
	for key: Vector3i in grid_guides:
		var start: Vector2 = grid_guides[key] * zoom + offset
		var heading := (Vector2(key.x, key.y) * cell_spacing).normalized()
		var length := distance_to_edge(start, heading)
		if length <= 0.0:
			continue
		# Finish the last dash at the clip edge even if it falls in a gap.
		for index in range(ceili(length / (dash * 1.8))):
			var distance := index * dash * 1.8
			dashes.append(start + heading * distance)
			var end := length if distance + dash * 1.8 >= length else distance + dash
			dashes.append(start + heading * end)
	if not dashes.is_empty():
		draw_multiline(dashes, arrow_theme.grid_color(), 1.0)

func reset() -> void:
	for state in animations.values():
		state["tween"].kill()
	animations.clear()
	pointers.clear()
	obstacles.clear()
	countdown_remaining = countdown_start
	if countdown_remaining > 0:
		for cell in countdown_cells:
			obstacles[cell] = true
	for cell in crystal_for_arrow.values():
		obstacles[cell] = true
	for line in line_for_arrow.values():
		for cell in line["cells"]:
			obstacles[cell] = true
	active.assign(range(paths.size()))
	for visual in arrow_visuals:
		visual.clear_escape_trail()
		visual.show()
	update_grid_guides()
	clear_hint()
	queue_redraw()

func direction(index: int) -> Vector2i:
	var path: Array = paths[index]
	if path.size() == 1:
		return single_cell_directions.get(index, Vector2i.ZERO)
	return (path[-1] - path[-2]).sign()

func occupied() -> Dictionary:
	var cells := obstacles.duplicate()
	for index in active:
		if animations.has(index) and not animations[index]["blocked"]:
			clear_linked_obstacles(index, cells)
			continue
		var path: Array = paths[index]
		if path.size() == 1:
			cells[path[0]] = index
			continue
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
	if step == Vector2i.ZERO:
		return false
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
		update_grid_guides()
		queue_redraw()
		var length := arrow_visuals[index].path_length
		var heading := exit_heading(index)
		var exit_distance := distance_to_edge(arrow_visuals[index].resting_points[-1], heading)
		var travel := length + exit_distance + 4.0
		animations[index]["travel"] = travel
		var duration := maxf(0.22, travel / SLITHER_SPEED)
		if arrow_theme.visual_effects:
			duration = maxf(COMET_MIN_DURATION, travel / COMET_SLITHER_SPEED)
		tween.tween_method(_update_motion.bind(index), 0.0, travel, duration)
	await tween.finished
	animations.erase(index)
	if not is_blocked:
		remove_arrow(index)
	queue_redraw()

func remove_arrow(index: int) -> void:
	active.erase(index)
	arrow_visuals[index].clear_escape_trail()
	arrow_visuals[index].hide()
	clear_linked_obstacles(index, obstacles)
	if countdown_remaining > 0:
		countdown_remaining -= 1
		if countdown_remaining == 0:
			for cell in countdown_cells:
				obstacles.erase(cell)
			update_grid_guides()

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
	_draw_path(index)

func toggle_zoom() -> void:
	magnify_enabled = not magnify_enabled
	reset_view()

func reset_view() -> void:
	zoom = DEFAULT_ZOOM
	pointers.clear()
	pan = Vector2.ZERO
	queue_redraw()

func set_pan(value: Vector2, keep_zoom_focus := false) -> void:
	if zoom <= 1.0 and not keep_zoom_focus:
		queue_redraw()
		return
	var edge_padding := Vector2.ONE * 16.0
	var grid_end := origin + cell_spacing * (Vector2(grid_dimensions) - Vector2.ONE)
	var zoom_offset := size * 0.5 * (1.0 - zoom)
	var padded_start := (origin - edge_padding) * zoom + zoom_offset
	var padded_end := (grid_end + edge_padding) * zoom + zoom_offset
	var lower := (size - edge_padding - padded_end).min(Vector2.ZERO)
	var upper := (edge_padding - padded_start).max(Vector2.ZERO)
	if keep_zoom_focus:
		# Allow the pinch anchor to move the grid beyond the usual drag bounds.
		# Keep part of the grid visible so it can always be reached again.
		lower = lower.min(edge_padding - padded_end)
		upper = upper.max(size - edge_padding - padded_start)
	else:
		# A drag can return from a pinch offset without snapping on its first frame.
		lower = lower.min(pan)
		upper = upper.max(pan)
	pan = value.clamp(lower, upper)
	queue_redraw()

func animate_hint(index: int, phrase := "") -> void:
	clear_hint()
	highlighted = index
	hint_phrase = phrase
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
	elif pointers[id]["dragging"] or position.distance_to(pointers[id]["start"]) > 8.0:
		pointers[id]["dragging"] = true
		if zoom > 1.0 or pan != Vector2.ZERO:
			set_pan(pan + relative, zoom <= 1.0)

func pinch_and_pan(previous: Vector2, position: Vector2, other: Vector2) -> void:
	var previous_midpoint := (previous + other) * 0.5
	var midpoint := (position + other) * 0.5
	var previous_distance := previous.distance_to(other)
	var scale_change := 1.0
	if previous_distance >= 8.0:
		scale_change = position.distance_to(other) / previous_distance
	var previous_zoom := zoom
	set_zoom_around(zoom * scale_change, previous_midpoint, midpoint)
	if not is_equal_approx(zoom, previous_zoom):
		pinch_zoomed.emit(zoom)

func set_zoom_around(target_zoom: float, origin_point: Vector2, destination_point: Vector2) -> void:
	var previous_zoom := zoom
	zoom = clampf(target_zoom, MIN_ZOOM, MAX_ZOOM)
	var center := size * 0.5
	set_pan(destination_point - center - (origin_point - center - pan) * zoom / previous_zoom, true)

func view_offset() -> Vector2:
	return size * 0.5 * (1.0 - zoom) + pan

func board_point(position: Vector2) -> Vector2:
	return (position - view_offset()) / zoom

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
		var points := arrow_visuals[index].resting_points
		for segment in range(1, points.size()):
			var a := points[segment - 1]
			var b := points[segment]
			var distance := Geometry2D.get_closest_point_to_segment(location, a, b).distance_to(location)
			if distance < closest:
				closest = distance
				selected = index
	return selected

func _point(cell: Vector2i) -> Vector2:
	return origin + Vector2(cell) * cell_spacing

func _draw() -> void:
	var offset := view_offset()
	arrow_layer.position = offset
	arrow_layer.scale = Vector2.ONE * zoom
	if show_grid_lines:
		draw_grid_guides(offset)
	draw_set_transform(offset, 0.0, Vector2.ONE * zoom)
	if countdown_remaining > 0:
		for cell in countdown_cells:
			var center := _point(cell)
			var radius := spacing * 0.48
			draw_circle(center, radius, Color("#433478"), true, -1.0, true)
			draw_arc(center, radius, 0.0, TAU, 24, Color("#d9cbff"), 1.0, true)
			var font := get_theme_default_font()
			var font_size := maxi(8, roundi(radius * 1.55))
			var label := str(countdown_remaining)
			var label_width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			var baseline := (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
			draw_string(font, center + Vector2(-label_width * 0.5, baseline), label,
				HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.WHITE)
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
	hint_callout.queue_redraw()

func draw_hint_callout() -> void:
	if highlighted < 0 or hint_phrase.is_empty():
		return
	var tip := arrow_layer.transform * _point(paths[highlighted][-1])
	var bounds := Rect2(Vector2.ONE * 3.0, size - Vector2.ONE * 6.0)
	if not bounds.grow(3.0).has_point(tip):
		return
	var font := get_theme_default_font()
	var font_size := 18
	var text_width := font.get_string_size(hint_phrase, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var bubble_size := Vector2(ceilf(text_width) + 20.0, 30.0)
	var side := Vector2.RIGHT if tip.x + bubble_size.x + 16.0 <= bounds.end.x else Vector2.LEFT
	var start := tip + Vector2(side.x * (16.0 + bubble_size.x * 0.5), -18.0) - bubble_size * 0.5
	var bubble := Rect2(start.clamp(bounds.position, (bounds.end - bubble_size).max(bounds.position)),
		bubble_size)
	var edge_x := bubble.position.x if side.x > 0 else bubble.end.x
	var edge_y := clampf(tip.y, bubble.position.y + 8.0, bubble.end.y - 8.0)
	var fill := Color("#191970") if arrow_theme.light_background else Color("#FFD166")
	var ink := Color.WHITE if arrow_theme.light_background else Color("#191970")
	hint_bubble_style.bg_color = fill
	hint_callout.draw_colored_polygon(PackedVector2Array([
		tip + side * 4.0, Vector2(edge_x + side.x, edge_y - 5.0),
		Vector2(edge_x + side.x, edge_y + 5.0)]), fill)
	hint_callout.draw_style_box(hint_bubble_style, bubble)
	var baseline := (bubble.size.y - font.get_height(font_size)) * 0.5 + font.get_ascent(font_size)
	hint_callout.draw_string(font, bubble.position + Vector2(10.0, baseline), hint_phrase,
		HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)

func _draw_path(index: int) -> void:
	var visual := arrow_visuals[index]
	var heading := exit_heading(index)
	var travel := 0.0
	var opacity := 1.0
	var offset := Vector2.ZERO
	var color_override := Color.TRANSPARENT
	var selected := false
	if index == highlighted:
		var pulse := sin(hint_progress * PI) * 0.8
		var hint_color := Color("#A15C00") if arrow_theme.light_background else Color("#FFD166")
		color_override = Color(hint_color, pulse)
	for id in pointers:
		var pointer: Dictionary = pointers[id]
		if pointer.arrow == index and not pointer.dragging:
			selected = true
			break
	if animations.has(index):
		var state: Dictionary = animations[index]
		var motion: float = state["motion"]
		if state["blocked"]:
			var flash := sin(motion * PI) * 0.85
			var blocked_color := Color("#B91C1C") if arrow_theme.light_background else Color("#FF8A80")
			color_override = Color(blocked_color, flash)
			if arrow_theme.visual_effects:
				offset = heading * sin(motion * TAU) * flash * minf(5.0, spacing * 0.10)
		else:
			travel = motion
			opacity = 1.0 - smoothstep(ArrowTheme.ESCAPE_FADE_START, 1.0, motion / float(state["travel"]))

	visual.position = offset
	visual.modulate.a = opacity
	visual.set_motion(heading, travel)
	var head_scale := Vector2.ONE * 1.35 if enlarge_pressed_arrowhead and selected else Vector2.ONE
	visual.head_outline.scale = head_scale
	visual.head_fill.scale = head_scale
	visual.set_selection_pulse(enlarge_pressed_arrowhead and selected, arrow_theme.visual_effects)
	var trail_gradient := arrow_theme.escape_trail_gradient() if arrow_theme.visual_effects else null
	visual.update_escape_trail(clampf(spacing * 2.0, 44.0, 88.0), trail_gradient)
	var palette_index := palette_indices[index]
	var texture := arrow_theme.gradient_texture(palette_index, allow_universal_palette)
	if visual.body.texture != texture:
		visual.body.texture = texture
	visual.body.self_modulate = Color(1.10, 1.10, 1.10) if selected else Color.WHITE
	var outline_color := arrow_theme.outline_color()
	if visual.outline.default_color != outline_color:
		visual.outline.default_color = outline_color
		visual.head_outline.color = outline_color
	var head_color := arrow_theme.arrowhead_color(palette_index, visual.head_color)
	if visual.head_fill.color != head_color:
		visual.head_fill.color = head_color
	var has_feedback := color_override.a > 0.0 and color_override.a < 1.0
	visual.accent.visible = selected or has_feedback or arrow_theme.light_background or arrow_theme.visual_effects
	var accent_color := ArrowTheme.LIGHT_HIGHLIGHT if arrow_theme.light_background else ArrowTheme.DARK_GLOW
	if has_feedback:
		accent_color = color_override
	elif selected:
		accent_color = Color(ArrowTheme.LIGHT_SELECTED, 0.85) if arrow_theme.light_background else Color("#DBEAFE", 0.45)
	if visual.accent.default_color != accent_color:
		visual.accent.default_color = accent_color
