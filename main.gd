extends Control

const Board = preload("res://board.gd")
const CREAM = Color("#fff3df")
const PLUM = Color("#43284f")
const CORAL = Color("#b74236")
const PEACH = Color("#fce0b6")
const BORDER = Color("#dfc5af")
const MUTED = Color("#70556a")
const LILAC = Color("#eadcf8")
const MINT = Color("#88f1cb")

var page: Control
var board: Control
var status: Label
var hearts: Label
var hint: Button
var life := 3
var cleared := false
var finished := false
var accent := LILAC

func _ready() -> void:
	var background := ColorRect.new()
	background.color = CREAM
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var save := ConfigFile.new()
	if save.load("user://progress.cfg") == OK:
		cleared = save.get_value("progress", "level_1", false)
	show_home()

func box(fill: Color, radius: int, border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	style.set_border_width_all(1)
	style.border_color = border
	return style

func place(control: Control, rect: Rect2) -> void:
	page.add_child(control)
	control.position = rect.position
	control.size = rect.size

func panel(rect: Rect2, fill: Color, radius: int, border: Color = Color.TRANSPARENT) -> void:
	var control := Panel.new()
	control.add_theme_stylebox_override("panel", box(fill, radius, border))
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(control, rect)

func caption(value: String, rect: Rect2, font_size: int, color: Color, centered := false) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", font_size)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if centered:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	place(label, rect)
	return label

func action(value: String, rect: Rect2, callback: Callable, primary := false, custom_fill := Color.TRANSPARENT, custom_ink := Color.TRANSPARENT) -> Button:
	var button := Button.new()
	button.text = value
	var fill := CORAL if primary else LILAC
	var ink := Color.WHITE if primary else PLUM
	if custom_fill.a > 0.0:
		fill = custom_fill
		ink = custom_ink
	button.add_theme_font_size_override("font_size", 19)
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		button.add_theme_color_override(state, ink)
	button.add_theme_stylebox_override("normal", box(fill, 15, BORDER if custom_fill.a == 0.0 else Color.TRANSPARENT))
	button.add_theme_stylebox_override("hover", box(fill.lightened(0.12), 15, accent))
	button.add_theme_stylebox_override("pressed", box(fill.darkened(0.1), 15, accent))
	button.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, 15, PLUM))
	button.pressed.connect(callback)
	place(button, rect)
	return button

func new_page() -> void:
	if is_instance_valid(page):
		remove_child(page)
		page.queue_free()
	page = Control.new()
	add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	page.offset_left = -240
	page.offset_right = 240
	page.offset_top = -420
	page.offset_bottom = 420

func show_home() -> void:
	new_page()
	caption("Afterglow", Rect2(30, 31, 252, 61), 36, PLUM)
	var rules := action("?", Rect2(330, 38, 52, 49), show_rules, false, PEACH, PLUM)
	rules.tooltip_text = "How to play"
	var settings := action("⚙", Rect2(394, 38, 56, 49), show_settings)
	settings.tooltip_text = "Settings"
	settings.add_theme_font_size_override("font_size", 24)

	panel(Rect2(30, 113, 420, 435), PLUM, 32)
	var illustration := Control.new()
	illustration.mouse_filter = Control.MOUSE_FILTER_IGNORE
	illustration.draw.connect(draw_home_art.bind(illustration))
	place(illustration, Rect2(30, 113, 420, 435))
	caption("First Light", Rect2(45, 455, 390, 70), 40, CREAM, true)

	panel(Rect2(211, 578, 58, 58), accent, 29)
	caption("✓" if cleared else "1", Rect2(211, 578, 58, 58), 24, PLUM, true)
	var play := action("Replay" if cleared else "Play", Rect2(48, 663, 384, 76),
		start_level, true)
	play.add_theme_font_size_override("font_size", 30)

func draw_home_art(art: Control) -> void:
	var sun := Vector2(252, 158)
	art.draw_circle(sun, 119, Color("#60305c"), true, -1.0, true)
	art.draw_circle(sun, 94, Color("#b94e65"), true, -1.0, true)
	art.draw_circle(sun, 70, Color("#ed8261"), true, -1.0, true)
	art.draw_circle(sun, 48, Color("#ffc077"), true, -1.0, true)

	for point: Vector2 in [Vector2(60, 89), Vector2(100, 52), Vector2(350, 65),
			Vector2(369, 185), Vector2(306, 288), Vector2(59, 287)]:
		art.draw_circle(point, 3.0, Color("#ffcf9f"), true, -1.0, true)

	draw_home_arrow(art, PackedVector2Array([Vector2(53, 220), Vector2(113, 220),
		Vector2(113, 116), Vector2(179, 116)]), Color("#cbb1ff"))
	draw_home_arrow(art, PackedVector2Array([Vector2(85, 277), Vector2(186, 277),
		Vector2(186, 198), Vector2(327, 198)]), Color("#fff0b0"))
	draw_home_arrow(art, PackedVector2Array([Vector2(235, 314), Vector2(235, 250),
		Vector2(348, 250)]), Color("#88f1cb"))

func draw_home_arrow(art: Control, points: PackedVector2Array, color: Color) -> void:
	art.draw_polyline(points, color, 16.0, true)
	for point in points:
		art.draw_circle(point, 8.0, color, true, -1.0, true)
	var head := points[-1]
	var heading := (head - points[-2]).normalized()
	var wing := heading.orthogonal() * 17.0
	art.draw_colored_polygon(PackedVector2Array([head + heading * 21.0,
		head - heading * 6.0 + wing, head - heading * 6.0 - wing]), color)

func show_settings() -> void:
	new_page()
	action("← Home", Rect2(32, 31, 108, 46), show_home)
	caption("Settings", Rect2(32, 144, 416, 74), 47, PLUM)
	caption("Interface accent", Rect2(32, 250, 416, 38), 22, MUTED)
	action("Lilac", Rect2(32, 308, 192, 55), func(): set_accent(LILAC), false, LILAC if accent == LILAC else PEACH, PLUM)
	action("Mint", Rect2(256, 308, 192, 55), func(): set_accent(MINT), false, MINT if accent == MINT else PEACH, PLUM)

func set_accent(color: Color) -> void:
	accent = color
	show_settings()

func show_rules() -> void:
	new_page()
	action("← Home", Rect2(32, 31, 108, 46), show_home)
	caption("How to play", Rect2(32, 129, 416, 74), 45, PLUM)
	caption("01   Tap an arrow to send it away.", Rect2(32, 250, 416, 49), 22, PLUM)
	caption("02   Its tip needs a clear exit.", Rect2(32, 316, 416, 49), 22, PLUM)
	caption("03   A blocked move costs a life.", Rect2(32, 382, 416, 49), 22, PLUM)
	caption("04   Clear every arrow to win.", Rect2(32, 448, 416, 49), 22, PLUM)
	action("Play Level 1  →", Rect2(32, 693, 416, 70), start_level, true)

func start_level() -> void:
	new_page()
	life = 3
	finished = false
	action("←", Rect2(32, 33, 50, 46), show_home)
	caption("Level 1", Rect2(129, 29, 222, 55), 25, CORAL, true)
	action("↻", Rect2(398, 33, 50, 46), start_level).tooltip_text = "Restart puzzle"
	panel(Rect2(32, 100, 416, 1), BORDER, 0)
	hearts = caption("", Rect2(32, 117, 220, 44), 27, CORAL)
	hint = action("Hint", Rect2(343, 117, 105, 45), show_hint)

	board = Board.new()
	board.clip_contents = true
	place(board, Rect2(24, 204, 432, 432))
	board.path_selected.connect(choose_path)
	board.reset()

	status = caption("", Rect2(32, 652, 416, 36), 18, CORAL, true)
	update_hud()

func update_hud() -> void:
	hearts.text = "♥ ".repeat(life) + "♡ ".repeat(3 - life)

func show_hint() -> void:
	if finished or board.moving != -1:
		return
	for index in board.active:
		if board.can_exit(index):
			board.highlighted = index
			board.queue_redraw()
			status.text = ""
			return

func choose_path(index: int) -> void:
	if finished or board.moving != -1:
		return
	var current := board
	var valid: bool = board.can_exit(index)
	status.text = "" if valid else "Blocked"
	if not valid:
		life -= 1
	await current.animate_path(index, not valid)
	if not is_instance_valid(current) or current.get_parent() != page:
		return
	update_hud()
	if board.active.is_empty():
		cleared = true
		var save := ConfigFile.new()
		save.set_value("progress", "level_1", true)
		save.save("user://progress.cfg")
		end_level(true)
	elif life == 0:
		end_level(false)

func end_level(won: bool) -> void:
	finished = true
	hint.disabled = true
	panel(Rect2(44, 331, 392, 178), PEACH, 20, BORDER)
	caption("Puzzle cleared!" if won else "Out of lives", Rect2(52, 347, 376, 56), 32, PLUM, true)
	action("Back to trail" if won else "Try again", Rect2(94, 416, 292, 57), show_home if won else start_level, true)
	status.text = ""
