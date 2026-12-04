extends Control

const Board = preload("res://board.gd")
const BG = Color("#101528")
const PANEL = Color("#1b233b")
const BORDER = Color("#343e60")
const WHITE = Color("#f6f2ff")
const MUTED = Color("#a7b1cc")
const LILAC = Color("#c3b9ff")
const MINT = Color("#7af2d5")
const PINK = Color("#ff809c")

var page: Control
var board: Control
var status: Label
var hearts: Label
var count: Label
var hint: Button
var life := 3
var cleared := false
var finished := false
var accent := LILAC

func _ready() -> void:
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

func action(value: String, rect: Rect2, callback: Callable, primary := false) -> Button:
	var button := Button.new()
	button.text = value
	var fill := accent if primary else PANEL
	var ink := BG if primary else WHITE
	button.add_theme_font_size_override("font_size", 19)
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		button.add_theme_color_override(state, ink)
	button.add_theme_stylebox_override("normal", box(fill, 15, BORDER))
	button.add_theme_stylebox_override("hover", box(fill.lightened(0.12), 15, accent))
	button.add_theme_stylebox_override("pressed", box(fill.darkened(0.1), 15, accent))
	button.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, 15, MINT))
	button.pressed.connect(callback)
	place(button, rect)
	return button

func new_page() -> void:
	if is_instance_valid(page):
		remove_child(page)
		page.queue_free()
	page = Control.new()
	add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = BG
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func show_home() -> void:
	new_page()
	caption("AFTERGLOW", Rect2(32, 31, 225, 48), 21, WHITE)
	action("Settings", Rect2(345, 32, 103, 46), show_settings)
	panel(Rect2(32, 108, 416, 230), PANEL, 26, BORDER)
	caption("↗", Rect2(54, 118, 160, 114), 101, accent)
	caption("Find a way out", Rect2(57, 224, 355, 48), 35, WHITE)
	caption("An arrow puzzle about making space.", Rect2(58, 272, 340, 35), 17, MUTED)

	panel(Rect2(32, 359, 416, 82), Color("#192c38"), 18, Color("#34535d"))
	caption("How to play", Rect2(53, 376, 188, 45), 22, MINT)
	action("Read rules", Rect2(289, 377, 137, 45), show_rules)

	caption("PUZZLE TRAIL", Rect2(32, 499, 290, 34), 16, MUTED)
	panel(Rect2(32, 549, 416, 106), PANEL, 20, BORDER)
	panel(Rect2(50, 568, 60, 60), accent, 19)
	caption("01", Rect2(50, 568, 60, 60), 26, BG, true)
	caption("First Light", Rect2(128, 565, 270, 37), 26, WHITE)
	caption("Solved" if cleared else "10 arrows", Rect2(129, 602, 270, 26), 16, MINT if cleared else MUTED)
	action("Replay Level 1  →" if cleared else "Play Level 1  →", Rect2(32, 693, 416, 70), start_level, true)

func show_settings() -> void:
	new_page()
	action("← Home", Rect2(32, 31, 108, 46), show_home)
	caption("Settings", Rect2(32, 144, 416, 74), 47, WHITE)
	caption("Interface accent", Rect2(32, 250, 416, 38), 22, MUTED)
	action("Lilac", Rect2(32, 308, 192, 55), func(): set_accent(LILAC), accent == LILAC)
	action("Mint", Rect2(256, 308, 192, 55), func(): set_accent(MINT), accent == MINT)

func set_accent(color: Color) -> void:
	accent = color
	show_settings()

func show_rules() -> void:
	new_page()
	action("← Home", Rect2(32, 31, 108, 46), show_home)
	caption("How to play", Rect2(32, 129, 416, 74), 45, WHITE)
	caption("01   Tap an arrow to send it away.", Rect2(32, 250, 416, 49), 22, accent)
	caption("02   Its tip needs a clear exit.", Rect2(32, 316, 416, 49), 22, WHITE)
	caption("03   A blocked move costs a life.", Rect2(32, 382, 416, 49), 22, WHITE)
	caption("04   Clear every arrow to win.", Rect2(32, 448, 416, 49), 22, WHITE)
	action("Play Level 1  →", Rect2(32, 693, 416, 70), start_level, true)

func start_level() -> void:
	new_page()
	life = 3
	finished = false
	action("←", Rect2(32, 33, 50, 46), show_home)
	caption("LEVEL 01", Rect2(129, 29, 222, 55), 21, accent, true)
	action("↻", Rect2(398, 33, 50, 46), start_level).tooltip_text = "Restart puzzle"
	panel(Rect2(32, 100, 416, 1), BORDER, 0)
	hearts = caption("", Rect2(32, 117, 220, 44), 24, PINK)
	hint = action("Hint", Rect2(343, 117, 105, 45), show_hint)
	caption("First Light", Rect2(32, 192, 416, 60), 41, WHITE)
	count = caption("", Rect2(33, 252, 416, 27), 17, MUTED)

	panel(Rect2(32, 309, 416, 376), PANEL, 26, BORDER)
	board = Board.new()
	board.clip_contents = true
	place(board, Rect2(52, 317, 376, 368))
	board.path_selected.connect(choose_path)
	board.reset()

	status = caption("Tap an arrow with a clear exit.", Rect2(32, 702, 416, 36), 18, MUTED, true)
	update_hud()

func update_hud() -> void:
	hearts.text = "♥ ".repeat(life) + "♡ ".repeat(3 - life)
	count.text = "%d / %d arrows cleared" % [Board.LEVEL.size() - board.active.size(), Board.LEVEL.size()]

func show_hint() -> void:
	if finished or board.moving != -1:
		return
	for index in board.active:
		if board.can_exit(index):
			board.highlighted = index
			board.queue_redraw()
			status.text = "The mint arrow has a clear exit."
			return

func choose_path(index: int) -> void:
	if finished or board.moving != -1:
		return
	var current := board
	var valid: bool = board.can_exit(index)
	if not valid:
		life -= 1
		status.text = "Blocked. Try an arrow nearer the edge."
	else:
		status.text = "Tap another arrow with a clear exit."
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
	panel(Rect2(44, 418, 392, 178), BG, 20, accent)
	caption("Puzzle cleared!" if won else "Out of lives", Rect2(52, 434, 376, 56), 32, WHITE, true)
	action("Back to trail" if won else "Try again", Rect2(94, 503, 292, 57), show_home if won else start_level, true)
	status.text = ""
