extends RefCounted

const BATTLES = [
	{"name": "Shadow Slime", "type": "Normal", "grid": 10, "arrows": 14, "timer": 0, "factor": 0.45, "reward": 10},
	{"name": "Shadow Guardian", "type": "Boss", "grid": 15, "arrows": 28, "timer": 0, "factor": 0.75, "reward": 30},
	{"name": "Eclipse Dragon", "type": "God", "grid": 20, "arrows": 48, "timer": 180, "factor": 0.9, "reward": 50},
]
const DIRECTIONS = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

# Insert only paths that can escape the existing pieces. Reverse insertion order solves the board.
static func generate(level: int) -> Dictionary:
	var battle: Dictionary = BATTLES[level]
	var bounds := Rect2i(0, 0, battle.grid, battle.grid)
	var rng := RandomNumberGenerator.new()
	rng.seed = 526081 + level
	var occupied := {}
	var paths := []
	for attempt in range(6000):
		if paths.size() == battle.arrows:
			break
		var head := Vector2i(rng.randi_range(0, battle.grid - 1), rng.randi_range(0, battle.grid - 1))
		var heading: Vector2i = DIRECTIONS[rng.randi_range(0, 3)]
		var tail := head - heading
		if not bounds.has_point(tail) or occupied.has(head) or occupied.has(tail):
			continue
		var ray := head + heading
		while bounds.has_point(ray) and not occupied.has(ray):
			ray += heading
		if bounds.has_point(ray):
			continue
		var route := [head, tail]
		for segment in range(rng.randi_range(0, 4)):
			var choices: Array[Vector2i] = []
			for direction: Vector2i in DIRECTIONS:
				var next := tail + direction
				if bounds.has_point(next) and not occupied.has(next) and not route.has(next):
					choices.append(next)
			if choices.is_empty():
				break
			tail = choices[rng.randi_range(0, choices.size() - 1)]
			route.append(tail)
		route.reverse()
		var path := []
		for cell: Vector2i in route:
			path.append([cell.x, cell.y])
			occupied[cell] = true
		paths.append(path)
	return {"width": battle.grid, "height": battle.grid, "paths": paths, "obstacles": []}
