extends Control

signal path_selected(index: int)

const SPACING = 60.0
const ORIGIN = Vector2(36, 36)
const INK = Color("#43284f")
const GRID = Color("#dfc5af")
const SLITHER_SPEED = 960.0

# Each path lists its corners from tail to tip.
const LEVEL = [
	[Vector2i(0, 1), Vector2i(0, 0), Vector2i(2, 0)],
	[Vector2i(4, 1), Vector2i(4, 0), Vector2i(6, 0)],
	[Vector2i(2, 3), Vector2i(2, 1), Vector2i(1, 1)],
	[Vector2i(5, 1), Vector2i(6, 1), Vector2i(6, 3)],
	[Vector2i(5, 4), Vector2i(5, 2), Vector2i(3, 2), Vector2i(3, 0)],
	[Vector2i(1, 3), Vector2i(1, 2), Vector2i(0, 2), Vector2i(0, 4)],
	[Vector2i(4, 3), Vector2i(4, 4), Vector2i(2, 4)],
	[Vector2i(2, 5), Vector2i(0, 5), Vector2i(0, 6)],
	[Vector2i(1, 6), Vector2i(3, 6), Vector2i(3, 5)],
	[Vector2i(6, 4), Vector2i(6, 6), Vector2i(4, 6), Vector2i(4, 5)]
]

const LEVEL_TWO = [
	[Vector2i(0, 2), Vector2i(0, 0), Vector2i(3, 0)],
	[Vector2i(5, 0), Vector2i(6, 0), Vector2i(6, 2)],
	[Vector2i(1, 1), Vector2i(3, 1), Vector2i(3, 2)],
	[Vector2i(4, 2), Vector2i(4, 1)],
	[Vector2i(1, 2), Vector2i(1, 3), Vector2i(0, 3)],
	[Vector2i(2, 2), Vector2i(2, 3), Vector2i(4, 3)],
	[Vector2i(5, 1), Vector2i(5, 4), Vector2i(3, 4)],
	[Vector2i(6, 4), Vector2i(6, 6)],
	[Vector2i(2, 4), Vector2i(2, 6), Vector2i(0, 6)],
	[Vector2i(0, 4), Vector2i(0, 5), Vector2i(1, 5)],
	[Vector2i(3, 6), Vector2i(3, 5), Vector2i(5, 5)]
]

const LEVEL_THREE = [
	[Vector2i(0, 3), Vector2i(0, 0), Vector2i(2, 0)],
	[Vector2i(3, 0), Vector2i(6, 0), Vector2i(6, 1)],
	[Vector2i(6, 2), Vector2i(6, 4), Vector2i(5, 4)],
	[Vector2i(4, 4), Vector2i(4, 5), Vector2i(6, 5)],
	[Vector2i(1, 1), Vector2i(2, 1)],
	[Vector2i(3, 1), Vector2i(4, 1), Vector2i(4, 2)],
	[Vector2i(4, 3), Vector2i(2, 3), Vector2i(2, 2), Vector2i(1, 2)],
	[Vector2i(3, 4), Vector2i(0, 4)],
	[Vector2i(0, 5), Vector2i(0, 6), Vector2i(2, 6)],
	[Vector2i(3, 6), Vector2i(6, 6)],
	[Vector2i(1, 5), Vector2i(3, 5)],
	[Vector2i(5, 1), Vector2i(5, 3)]
]

const LEVELS = [LEVEL, LEVEL_TWO, LEVEL_THREE]

var paths: Array = LEVEL

var active: Array[int] = []
var highlighted := -1
var moving := -1
var motion := 0.0
var blocked := false
var animation: Tween

func reset() -> void:
	if animation and animation.is_running():
		animation.kill()
	active.assign(range(paths.size()))
	highlighted = -1
	moving = -1
	queue_redraw()

func direction(index: int) -> Vector2i:
	var path: Array = paths[index]
	return (path[-1] - path[-2]).sign()

func occupied() -> Dictionary:
	var cells := {}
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
	var step := direction(index)
	var cell: Vector2i = paths[index][-1] + step
	var cells := occupied()
	while Rect2i(0, 0, 7, 7).has_point(cell):
		if cells.has(cell):
			return false
		cell += step
	return true

func animate_path(index: int, is_blocked: bool) -> void:
	moving = index
	blocked = is_blocked
	highlighted = -1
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
		active.erase(index)
	moving = -1
	queue_redraw()

func _update_motion(value: float) -> void:
	motion = value
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if moving != -1:
		return
	var click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
	if not (click or event is InputEventScreenTouch):
		return
	if not event.pressed:
		return
	var closest := SPACING * 0.4
	var selected := -1
	for index in active:
		var path: Array = paths[index]
		for segment in range(1, path.size()):
			var a := _point(path[segment - 1])
			var b := _point(path[segment])
			var distance: float = Geometry2D.get_closest_point_to_segment(event.position, a, b).distance_to(event.position)
			if distance < closest:
				closest = distance
				selected = index
	if selected >= 0:
		accept_event()
		path_selected.emit(selected)

func _point(cell: Vector2i) -> Vector2:
	return ORIGIN + Vector2(cell) * SPACING

func _draw() -> void:
	for y in range(7):
		for x in range(7):
			draw_circle(_point(Vector2i(x, y)), 2.5, GRID, true, -1.0, true)
	for index in active:
		_draw_path(index)

func _draw_path(index: int) -> void:
	var color := INK
	var offset := Vector2.ZERO
	var heading := Vector2(direction(index))
	if index == highlighted:
		color = Color("#32785e")
	if index == moving:
		if blocked:
			color = Color("#b74236")
			offset = heading * sin(motion * PI) * 10.0
	var points := PackedVector2Array()
	for cell in paths[index]:
		points.append(_point(cell) + offset)
	if index == moving and not blocked and motion > 0.0:
		points = _slither_points(points, heading, motion)
	draw_polyline(points, color, 5.0, true)
	for point in points:
		draw_circle(point, 2.5, color, true, -1.0, true)
	var tip := points[-1] + heading * 8.0
	var wing := heading.orthogonal() * 8.0
	draw_colored_polygon(PackedVector2Array([tip, points[-1] - heading * 6.0 + wing, points[-1] - heading * 6.0 - wing]), color)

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
