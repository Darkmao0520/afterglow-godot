extends Control

const ART := preload("res://assets/images/level_complete.png")
const SCALE := 0.42
const INK := Color("#360749")

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP

func populate(level_number: int, arrow_count: int, lives: int, message: String,
		home: Callable, advance: Callable, replay: Callable, has_next: bool) -> void:
	texture_region(Rect2(0, 0, 1086, 1448), Rect2(0, 0, 1086, 1448))
	for slot in range(lives, 2):
		texture_region(Rect2(645, 244, 204, 192), Rect2(232 + 206 * slot, 244, 204, 192))
	replace_text(Rect2(426, 566, 233, 67), Rect2(410, 566, 13, 67),
		"Level %d" % level_number, 24, HORIZONTAL_ALIGNMENT_CENTER)
	var values := ["%d / %d" % [arrow_count, arrow_count], "%d / 3" % lives, str(3 - lives)]
	for row in range(values.size()):
		var y := 703 + row * 101
		replace_text(Rect2(695, y, 231, 64), Rect2(679, y, 14, 64),
			values[row], 20, HORIZONTAL_ALIGNMENT_RIGHT)
	if not has_next:
		replace_text(Rect2(350, 1172, 390, 77), Rect2(750, 1172, 15, 77),
			"Levels", 26, HORIZONTAL_ALIGNMENT_CENTER)
	add_button(Rect2(96, 1135, 166, 159), "Home", home)
	var primary := add_button(Rect2(272, 1130, 544, 172), "Next Level" if has_next else "Levels", advance)
	add_button(Rect2(826, 1135, 167, 159), "Replay level", replay)
	primary.grab_focus()
	if not message.is_empty():
		var note := make_label(message, Rect2(92, 1318, 900, 135), 16, HORIZONTAL_ALIGNMENT_CENTER)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.add_theme_color_override("font_color", Color.WHITE)
		note.add_theme_color_override("font_outline_color", Color("#191970"))
		note.add_theme_constant_override("outline_size", 6)

func texture_region(source: Rect2, target: Rect2) -> void:
	var atlas := AtlasTexture.new()
	atlas.atlas = ART
	atlas.region = source
	atlas.filter_clip = true
	var texture := TextureRect.new()
	texture.texture = atlas
	texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	position_item(texture, target)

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
