extends RefCounted
## Authoring helpers for ordered tail-to-head paths. Segment lengths count grid steps.

enum Shape { STRAIGHT, L, Z }

const MIN_LEVELS = [1, 3, 9]
const DIRECTIONS = [
	[Vector2i.RIGHT],
	[Vector2i.UP, Vector2i.RIGHT],
	[Vector2i.RIGHT, Vector2i.DOWN, Vector2i.RIGHT],
]

## Returns an empty path if placement or limits are invalid.
## A zero max_cells uses the board area as the cell budget.
static func build(shape: Shape, segment_lengths: PackedInt32Array, level: int, bounds: Rect2i,
		tail: Vector2i, quarter_turns := 0, reflected := false, occupied: Dictionary = {},
		max_cells := 0) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	if not is_unlocked(shape, level) or not bounds.has_point(tail):
		return path
	var directions: Array = DIRECTIONS[shape]
	if segment_lengths.size() != directions.size():
		return path
	var cell_limit := cell_budget(bounds, max_cells)
	var cell_count := 1
	var cursor := tail
	for i in range(directions.size()):
		var length := segment_lengths[i]
		if length < 1 or length > cell_limit - cell_count:
			return []
		var heading := orient(directions[i], quarter_turns, reflected)
		if not bounds.has_point(cursor + heading * length):
			return []
		cursor += heading * length
		cell_count += length

	cursor = tail
	path.append(cursor)
	for i in range(directions.size()):
		var heading := orient(directions[i], quarter_turns, reflected)
		for step in range(segment_lengths[i]):
			cursor += heading
			path.append(cursor)
	if not is_valid(path, shape, level, bounds, occupied, max_cells):
		return []
	return path

## Reflects across the local vertical axis first, then rotates clockwise around the
## tail and places it at the supplied position. Order and head direction are retained.
static func transformed(path: Array[Vector2i], tail: Vector2i, quarter_turns := 0,
		reflected := false) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if path.is_empty():
		return result
	for cell in path:
		result.append(tail + orient(cell - path[0], quarter_turns, reflected))
	return result

static func is_unlocked(shape: Shape, level: int) -> bool:
	return shape >= 0 and shape < MIN_LEVELS.size() and level >= MIN_LEVELS[shape]

static func is_valid(path: Array[Vector2i], shape: Shape, level: int, bounds: Rect2i,
		occupied: Dictionary = {}, max_cells := 0) -> bool:
	if not is_unlocked(shape, level):
		return false
	var segment_count: int = DIRECTIONS[shape].size()
	if path.size() < segment_count + 1 or path.size() > cell_budget(bounds, max_cells):
		return false

	var visited := {}
	var first_heading := Vector2i.ZERO
	var previous_heading := Vector2i.ZERO
	var turns := 0
	for i in range(path.size()):
		var cell := path[i]
		# Unit orthogonal edges can only intersect at lattice points or by sharing
		# an edge. Both cases repeat at least one cell.
		if not bounds.has_point(cell) or occupied.has(cell) or visited.has(cell):
			return false
		visited[cell] = true
		if i == 0:
			continue
		var heading := cell - path[i - 1]
		if absi(heading.x) + absi(heading.y) != 1:
			return false
		if i == 1:
			first_heading = heading
		elif heading != previous_heading:
			if heading == -previous_heading:
				return false
			turns += 1
		previous_heading = heading

	# With exactly two orthogonal turns, matching headings mean opposite turns.
	return turns == segment_count - 1 and (shape != Shape.Z or first_heading == previous_heading)

## The existing level loader accepts coordinate pairs.
static func to_level_path(path: Array[Vector2i]) -> Array:
	var result := []
	for cell in path:
		result.append([cell.x, cell.y])
	return result

static func orient(vector: Vector2i, quarter_turns: int, reflected: bool) -> Vector2i:
	if reflected:
		vector.x = -vector.x
	match posmod(quarter_turns, 4):
		1: return Vector2i(-vector.y, vector.x)
		2: return -vector
		3: return Vector2i(vector.y, -vector.x)
	return vector

static func cell_budget(bounds: Rect2i, max_cells: int) -> int:
	var area := bounds.size.x * bounds.size.y
	return area if max_cells == 0 else mini(area, max_cells)
