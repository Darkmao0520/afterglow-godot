extends Control

const GradeStamp := preload("res://scripts/grade_stamp.gd")
const ART := preload("res://assets/images/level_complete.png")
const SCALE := 0.42
const EXTRA_STATS_HEIGHT := 408
const ART_SIZE := Vector2(1086, 1448 + EXTRA_STATS_HEIGHT)
const INK := Color("#360749")
const MAX_HEARTS := 3
const FILLED_HEART := Rect2(233, 242, 208, 194)
const EMPTY_HEART := Rect2(646, 242, 208, 194)
const HEART_BACKGROUND := Rect2(860, 242, 16, 194)

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP

func populate(level_number: int, elapsed_seconds: int, lives: int, arrows_cleared: int, rank: String, message: String,
		home: Callable, advance: Callable, replay: Callable, has_next: bool, earned_stars: float, wallet_stars: float) -> void:
	# Extend the results band while keeping the hearts and buttons at their original proportions.
	texture_region(Rect2(0, 0, 1086, 670), Rect2(0, 0, 1086, 670))
	texture_region(Rect2(0, 670, 1086, 330), Rect2(0, 670, 1086, 330 + EXTRA_STATS_HEIGHT))
	texture_region(Rect2(0, 1000, 1086, 448), Rect2(0, 1000 + EXTRA_STATS_HEIGHT, 1086, 448))
	lives = clampi(lives, 0, MAX_HEARTS)
	show_hearts(lives)
	replace_text(Rect2(149, 439, 790, 122), Rect2(943, 439, 13, 122),
		"Level Complete!", 36, HORIZONTAL_ALIGNMENT_CENTER)
	replace_text(Rect2(426, 566, 233, 67), Rect2(410, 566, 13, 67),
		"Level %d" % level_number, 22, HORIZONTAL_ALIGNMENT_CENTER)
	show_stats(elapsed_seconds, lives, arrows_cleared, earned_stars, wallet_stars)
	if not has_next:
		replace_text(Rect2(350, 1172 + EXTRA_STATS_HEIGHT, 390, 77), Rect2(750, 1172, 15, 77),
			"Levels", 26, HORIZONTAL_ALIGNMENT_CENTER)
	add_button(Rect2(96, 1135 + EXTRA_STATS_HEIGHT, 166, 159), "Home", home)
	add_button(Rect2(272, 1130 + EXTRA_STATS_HEIGHT, 544, 172), "Next Level" if has_next else "Levels", advance)
	add_button(Rect2(826, 1135 + EXTRA_STATS_HEIGHT, 167, 159), "Replay level", replay)
	if not message.is_empty():
		var note := make_label(message, Rect2(118, 1328 + EXTRA_STATS_HEIGHT, 850, 120), 16, HORIZONTAL_ALIGNMENT_CENTER)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.add_theme_color_override("font_color", Color.WHITE)
		note.add_theme_color_override("font_outline_color", Color("#191970"))
		note.add_theme_constant_override("outline_size", 6)

	var stamp := GradeStamp.new()
	add_child(stamp)
	stamp.play(rank, Vector2(543, 870) * SCALE, Vector2(860, 369) * SCALE)

func show_stats(elapsed_seconds: int, lives: int, arrows_cleared: int, earned_stars: float, wallet_stars: float) -> void:
	var elapsed := "%02d:%02d" % [elapsed_seconds / 60, elapsed_seconds % 60]
	# A blocked arrow tap costs one life, and a win clears every arrow.
	var lives_lost := MAX_HEARTS - lives
	var total_taps := arrows_cleared + lives_lost
	var accuracy := "%d%%" % roundi(100.0 * arrows_cleared / total_taps) if total_taps > 0 else "—"
	var labels := ["Time consumed", "Hearts remaining", "Lives lost", "Accuracy", "Stars earned", "Star wallet"]
	var values := [elapsed, "%d / %d" % [lives, MAX_HEARTS], str(lives_lost), accuracy, "+%s" % str(earned_stars).trim_suffix(".0"), str(wallet_stars).trim_suffix(".0")]
	texture_region(Rect2(630, 805, 30, 68), Rect2(164, 700, 761, 689))
	for row in range(labels.size()):
		var y := 705 + row * 112
		make_label(labels[row], Rect2(202, y, 485, 112), 20, HORIZONTAL_ALIGNMENT_LEFT)
		make_label(values[row], Rect2(695, y, 189, 112), 20, HORIZONTAL_ALIGNMENT_RIGHT)
		if row < labels.size() - 1:
			var divider := ColorRect.new()
			divider.color = Color("#dab08f")
			divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
			position_item(divider, Rect2(192, y + 112, 702, 2))

func show_hearts(lives: int) -> void:
	texture_region(HEART_BACKGROUND, Rect2(231, 242, 624, 194))
	for slot in range(MAX_HEARTS):
		var target := Rect2(231 + 208 * slot, 242, 208, 194)
		if slot >= lives:
			texture_region(EMPTY_HEART, target)
			continue
		var heart := texture_region(FILLED_HEART, target)
		heart.pivot_offset = target.size * SCALE * 0.5
		heart.scale = Vector2.ONE * 0.82
		heart.modulate.a = 0.0
		var reveal := heart.create_tween().set_parallel()
		reveal.tween_property(heart, "modulate:a", 1.0, 0.18).set_delay(slot * 0.12)
		reveal.tween_property(heart, "scale", Vector2.ONE, 0.32).set_delay(slot * 0.12) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func texture_region(source: Rect2, target: Rect2) -> TextureRect:
	var atlas := AtlasTexture.new()
	atlas.atlas = ART
	atlas.region = source
	atlas.filter_clip = true
	var texture := TextureRect.new()
	texture.texture = atlas
	texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	position_item(texture, target)
	return texture

func replace_text(target: Rect2, blank: Rect2, value: String, font_size: int,
		alignment: HorizontalAlignment) -> void:
	texture_region(blank, target)
	make_label(value, target.grow(-9) if alignment == HORIZONTAL_ALIGNMENT_RIGHT else target,
		font_size, alignment)

func make_label(value: String, rect: Rect2, font_size: int, alignment: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", INK)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	position_item(label, rect)
	return label

func add_button(rect: Rect2, title: String, callback: Callable) -> Button:
	var button := Button.new()
	button.flat = true
	button.tooltip_text = title
	button.accessibility_name = title
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color.TRANSPARENT
	focus.border_color = Color.WHITE
	focus.set_border_width_all(2)
	focus.set_corner_radius_all(16)
	button.add_theme_stylebox_override("focus", focus)
	button.pressed.connect(callback)
	position_item(button, rect)
	return button

func position_item(control: Control, rect: Rect2) -> void:
	add_child(control)
	control.position = rect.position * SCALE
	control.size = rect.size * SCALE
