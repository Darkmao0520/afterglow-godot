extends SceneTree

const Patterns = preload("res://scripts/puzzles/arrow_patterns.gd")
const Board = preload("res://board.gd")
const BOUNDS = Rect2i(0, 0, 9, 9)
const TAIL = Vector2i(4, 4)

var failures := 0

func _initialize() -> void:
	call_deferred("verify")

func verify() -> void:
	check_examples()
	check_transforms()
	check_validation()
	check_board_compatibility()
	if failures == 0:
		print("Arrow pattern construction, transformations, validation and board compatibility passed.")
	quit(1 if failures > 0 else 0)

func check(condition: bool) -> void:
	if not condition:
		failures += 1
		push_error("Arrow pattern check failed")
		print_stack()

func check_examples() -> void:
	check(Patterns.build(Patterns.Shape.STRAIGHT, PackedInt32Array([2]), 1, BOUNDS, Vector2i.ZERO) ==
		[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)])
	check(Patterns.build(Patterns.Shape.L, PackedInt32Array([1, 1]), 3, BOUNDS, Vector2i(0, 1)) ==
		[Vector2i(0, 1), Vector2i(0, 0), Vector2i(1, 0)])
	check(Patterns.build(Patterns.Shape.Z, PackedInt32Array([1, 1, 1]), 9, BOUNDS, Vector2i.ZERO) ==
		[Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(2, 1)])

func check_transforms() -> void:
	var z := Patterns.build(Patterns.Shape.Z, PackedInt32Array([2, 3, 1]), 9, BOUNDS, TAIL)
	var base_headings := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
	var reflected_headings := [Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN]
	for rotation in range(4):
		for reflected in [false, true]:
			var result := Patterns.transformed(z, TAIL, rotation, reflected)
			var headings := reflected_headings if reflected else base_headings
			check(result[-1] - result[-2] == headings[rotation])
			check(result[0] == TAIL and result.size() == 7)
			check(Patterns.is_valid(result, Patterns.Shape.Z, 9, BOUNDS))
			check(result == Patterns.build(Patterns.Shape.Z, PackedInt32Array([2, 3, 1]),
				9, BOUNDS, TAIL, rotation, reflected))
	check(Patterns.transformed(z, TAIL, -1) == Patterns.transformed(z, TAIL, 3))
	check(Patterns.transformed(z, TAIL + Vector2i(1, 0))[0] == TAIL + Vector2i(1, 0))
	for shape in [Patterns.Shape.STRAIGHT, Patterns.Shape.L]:
		var lengths := PackedInt32Array([3]) if shape == Patterns.Shape.STRAIGHT else PackedInt32Array([3, 2])
		var path := Patterns.build(shape, lengths, 3, BOUNDS, TAIL)
		for rotation in range(4):
			for reflected in [false, true]:
				var result := Patterns.transformed(path, TAIL, rotation, reflected)
				check(result == Patterns.build(shape, lengths, 3, BOUNDS, TAIL, rotation, reflected))
				check(Patterns.is_valid(result, shape, 3, BOUNDS))


func check_validation() -> void:
	var z_length := PackedInt32Array([1, 1, 1])
	check(Patterns.build(Patterns.Shape.Z, z_length, 8, BOUNDS, TAIL).is_empty())
	check(Patterns.build(Patterns.Shape.L, PackedInt32Array([1, 1]), 2, BOUNDS, TAIL).is_empty())
	check(Patterns.build(Patterns.Shape.Z, z_length, 9, BOUNDS, TAIL, 0, false, {}, 3).is_empty())
	check(Patterns.build(Patterns.Shape.Z, z_length, 9, BOUNDS, Vector2i(8, 7)).is_empty())
	check(Patterns.build(Patterns.Shape.Z, z_length, 9, BOUNDS, TAIL, 0, false, {TAIL + Vector2i.RIGHT: true}).is_empty())
	check(Patterns.build(Patterns.Shape.STRAIGHT, PackedInt32Array([0]), 1, BOUNDS, TAIL).is_empty())
	check(Patterns.build(Patterns.Shape.STRAIGHT, PackedInt32Array([1, 1]), 1, BOUNDS, TAIL).is_empty())
	var diagonal: Array[Vector2i] = [Vector2i.ZERO, Vector2i.ONE]
	var skipped: Array[Vector2i] = [Vector2i.ZERO, Vector2i(2, 0)]
	var repeated: Array[Vector2i] = [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.ZERO]
	var same_turns: Array[Vector2i] = [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.ONE, Vector2i.DOWN]
	check(not Patterns.is_valid(diagonal, Patterns.Shape.STRAIGHT, 1, BOUNDS))
	check(not Patterns.is_valid(skipped, Patterns.Shape.STRAIGHT, 1, BOUNDS))
	check(not Patterns.is_valid(repeated, Patterns.Shape.L, 3, BOUNDS))
	check(not Patterns.is_valid(same_turns, Patterns.Shape.Z, 9, BOUNDS))

func check_board_compatibility() -> void:
	var path := Patterns.build(Patterns.Shape.Z, PackedInt32Array([2, 1, 2]),
		9, BOUNDS, TAIL, 3)
	var board := Board.new()
	root.add_child(board)
	board.size = Vector2(400, 400)
	board.configure({"width": 9, "height": 9, "obstacles": [], "paths": [Patterns.to_level_path(path)]})
	check(board.paths[0] == path)
	check(board.direction(0) == Vector2i.UP and board.can_exit(0))
	check(board.occupied().size() == path.size())
	board.free()
