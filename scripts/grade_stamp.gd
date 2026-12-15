extends Control

const INK := Color("#A22F48")
const PAPER := Color("#FBE9CF")
const STAMP_SIZE := Vector2(64, 64)

static func grade_for(cleared: bool, lives: int, elapsed: int, target: int) -> String:
	if not cleared:
		return "F"
	var on_target := elapsed <= target
	match lives:
		3: return "S" if on_target else "A"
		2: return "A" if on_target else "B"
		_: return "C" if on_target else "D"

func play(grade: String, impact: Vector2, destination: Vector2) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = STAMP_SIZE
	pivot_offset = STAMP_SIZE * 0.5
	position = impact - pivot_offset
	scale = Vector2.ONE * 4.4
	rotation_degrees = -14.0
	modulate.a = 0.0

	var letter := Label.new()
	letter.text = grade
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	letter.add_theme_font_size_override("font_size", 36)
	letter.add_theme_color_override("font_color", INK)
	letter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(letter)
	letter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var animation := create_tween()
	animation.tween_interval(0.42)
	animation.tween_property(self, "scale", Vector2.ONE * 3.3, 0.14).set_trans(Tween.TRANS_CUBIC)
	animation.parallel().tween_property(self, "modulate:a", 1.0, 0.14)
	animation.tween_property(self, "scale", Vector2.ONE * 3.55, 0.09)
	animation.tween_property(self, "scale", Vector2.ONE * 3.3, 0.10)
	animation.tween_interval(0.45)
	animation.tween_property(self, "position", destination - pivot_offset, 0.36).set_trans(Tween.TRANS_CUBIC)
	animation.parallel().tween_property(self, "scale", Vector2.ONE, 0.36).set_trans(Tween.TRANS_CUBIC)
	animation.parallel().tween_property(self, "rotation_degrees", 9.0, 0.36)

func _draw() -> void:
	var center := STAMP_SIZE * 0.5
	var seal := PackedVector2Array()
	for i in range(56):
		var radius := 30.0 if i % 2 == 0 else 28.0
		seal.append(center + Vector2.from_angle(TAU * i / 56.0) * radius)
	draw_colored_polygon(seal, PAPER)
	seal.append(seal[0])
	draw_polyline(seal, INK, 1.2, true)
	draw_arc(center, 25.0, 0.0, TAU, 64, INK, 1.6, true)
	draw_arc(center, 22.5, 0.0, TAU, 64, INK, 0.7, true)
