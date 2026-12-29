extends Control

const Board = preload("res://board.gd")
const AFTERGLOW = preload("res://afterglow.gdshader")
const MUSIC = preload("res://audio/afterglow.ogg")
const ARROW_SOUND = preload("res://audio/arrow.wav")
const NUNITO = preload("res://fonts/Nunito.ttf")
const GAME_LOGO = preload("res://assets/images/logo/main_logo.png")
const ArrowTheme = preload("res://scripts/managers/arrow_theme_manager.gd")
const FirstLightTutorial = preload("res://scripts/tutorial/first_light_tutorial.gd")
const SpreadGesture = preload("res://scripts/spread_gesture.gd")
const GradeStamp = preload("res://scripts/grade_stamp.gd")
const LevelResults = preload("res://scripts/level_results.gd")
const TutorialPointer = preload("res://scripts/tutorial/tutorial_pointer.gd")
const LEVELS_PER_PAGE = 12
const WIN_RANKS := ["S", "A", "B", "C", "D"]
const HINT_PHRASES := ["me!", "here!", "tap me!", "hi!", "yo!"]
const CREAM = Color("#fff3df")
const PLUM = Color("#43284f")
const CORAL = Color("#b74236")
const PEACH = Color("#fce0b6")
const BORDER = Color("#dfc5af")
const MUTED = Color("#70556a")
const LILAC = Color("#eadcf8")
const MINT = Color("#88f1cb")

const TITLE_FILL = Color("#aee8ee")
const PANEL_FILL = Color("#fffbf3")
const DISABLED_FILL = Color("#e6dfe9")
const UNAVAILABLE_FILL = Color("#eee7ef")

var interface_font := FontVariation.new()
var music_player := AudioStreamPlayer.new()
var sound_player := AudioStreamPlayer.new()
var background: ColorRect
var arrow_theme := ArrowTheme.new()
var lighting: ColorRect
var atmosphere := ShaderMaterial.new()
var light_tween: Tween
var page: Control
var prepared_levels_page: Control
var board: Control
var grid_bottom := 0.0
var hearts: Label
const BACK_ICON := preload("res://assets/icons/tabler/chevron-left.svg")
const RECENTER_ICON := preload("res://assets/icons/tabler/focus-centered.svg")
const RESTART_ICON := preload("res://assets/icons/tabler/rotate-clockwise.svg")
const HINT_ICON := preload("res://assets/icons/tabler/bulb.svg")
const GRID_ICON := preload("res://assets/icons/tabler/grid-pattern.svg")
const SKIP_ICON := preload("res://assets/icons/tabler/player-skip-forward.svg")
const HINT_ICON_INK := Color("#FFD54F")
const HINT_COST := 5
var level_timer: Timer
var clock_label: Label
var hint: Button
var next_hint_phrase := 0
var life := 3
var level_started_msec := 0
var level_index := 0
var levels: Array = []
var progress := ConfigFile.new()
var finished := false
var tutorial: FirstLightTutorial
var tutorial_footer: Panel
var tutorial_message: Label
var tutorial_next: Button
var tutorial_skip: Button
var tutorial_illustration: Control
var tutorial_pointer: TutorialPointer
var grid_button: Button

func _ready() -> void:
	theme = Theme.new()
	interface_font.base_font = NUNITO
	interface_font.variation_opentype = {"wght": 800}
	theme.default_font = interface_font
	background = ColorRect.new()
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	atmosphere.shader = AFTERGLOW
	lighting = ColorRect.new()
	lighting.material = atmosphere
	lighting.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lighting.hide()
	add_child(lighting)
	lighting.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lighting.resized.connect(update_atmosphere_size, CONNECT_DEFERRED)
	update_atmosphere_size()

	levels = JSON.parse_string(FileAccess.get_file_as_string("res://levels.json"))
	progress.load("user://progress.cfg")
	arrow_theme.changed.connect(update_background)
	arrow_theme.restore(progress)
	music_player.stream = MUSIC.duplicate()
	music_player.stream.loop = true
	music_player.volume_db = -17.0
	add_child(music_player)
	sound_player.stream = ARROW_SOUND
	sound_player.volume_db = -10.0
	add_child(sound_player)
	sync_music()
	while not is_level_locked(level_index + 1):
		level_index += 1
	show_home()

func prepare_navigation() -> void:
	# Render the picker once and keep it ready for the first Levels tap.
	show_levels()
	await get_tree().process_frame
	prepared_levels_page = page
	prepared_levels_page.hide()
	page = null
	show_settings()
	await get_tree().process_frame
	show_home()
	if should_offer_tutorial():
		start_tutorial()
	await get_tree().process_frame

func update_atmosphere_size() -> void:
	atmosphere.set_shader_parameter("viewport_size", lighting.size)
	if is_instance_valid(board) and board.get_parent() == page:
		layout_board()
		if tutorial != null and is_instance_valid(tutorial_footer):
			layout_tutorial_prompt()
		refresh_tutorial_pointer.call_deferred()

func layout_board() -> void:
	var play_top := 192.0
	var play_bottom := page.size.y - 86.0
	var max_width := lighting.size.x - 16.0
	var max_height := minf(max_width * 1.40, play_bottom - play_top)
	var center_offset := (play_top + play_bottom - page.size.y) * 0.5
	var roomier_grid := level_index >= 14
	if roomier_grid:
		# Fit these grids in the space below the toolbar.
		max_width = page.size.x - 16.0
		max_height = play_bottom - play_top - 18.0
	var reference_spacing := page.size.x * 0.23 / float(int(levels[0]["width"]) - 1)
	if tutorial != null:
		var tutorial_top := play_top
		var tutorial_bottom := play_bottom - 188.0
		max_height = minf(max_height, tutorial_bottom - tutorial_top)
		center_offset = (tutorial_top + tutorial_bottom - page.size.y) * 0.5
	if level_index < 3:
		var board_fraction := 0.23
		if level_index == 1:
			# Match Level 1's cell spacing across Level 2's wider grid.
			board_fraction *= float(board.grid_dimensions.x - 1) / float(int(levels[0]["width"]) - 1)
		elif level_index == 2:
			# Give the dense fish silhouette room at the shared arrow size.
			board_fraction = 5.0 / 6.0
		max_width = minf(max_width, page.size.x * board_fraction + 32.0)
		center_offset = page.size.y * 0.01
	var spans := Vector2(board.grid_dimensions) - Vector2.ONE
	var step := minf((max_width - 32.0) / spans.x, (max_height - 32.0) / spans.y)
	if roomier_grid:
		# Fit the visible grid at the starting zoom, reserving room for arrowheads.
		var visible_space := Vector2(page.size.x, play_bottom - play_top) - Vector2.ONE * 48.0
		var fit_step := minf(visible_space.x / spans.x, visible_space.y / spans.y) / Board.DEFAULT_ZOOM
		step = minf(step * 1.25, fit_step)
		reference_spacing = minf(reference_spacing, step * 1.4)
	var grid_size := spans * step + Vector2.ONE * 32.0
	var grid_center := page.size * 0.5 + Vector2(0.0, center_offset)
	grid_bottom = grid_center.y + grid_size.y * 0.5
	board.size = Vector2(page.size.x, play_bottom - play_top)
	board.position.x = 0.0
	anchor_vertically(board, 0.0, play_top)
	grid_center -= board.position
	if not board.magnify_enabled:
		var view_center: Vector2 = board.size * 0.5
		grid_center = view_center + (grid_center - view_center) / Board.DEFAULT_ZOOM
	board.update_grid_geometry(reference_spacing, Rect2(grid_center - grid_size * 0.5, grid_size))
	atmosphere.set_shader_parameter("board_half_size", grid_size / 2.0)

func is_cleared(index: int) -> bool:
	return progress.get_value("progress", "level_%d" % (index + 1), false)

func is_level_locked(index: int) -> bool:
	return index < 0 or index >= levels.size() or (
		index > 0 and not is_cleared(index - 1)
		and not progress.get_value("skipped_levels", "level_%d" % index, false))

func surface_color(base: Color) -> Color:
	if base == CORAL.lightened(0.12) or base == CORAL.lightened(0.10):
		return Color("#BD4740")
	if arrow_theme.light_background:
		return base
	match base:
		CREAM, PANEL_FILL:
			return Color("#252558")
		LILAC:
			return Color("#30306A")
		TITLE_FILL:
			return Color("#3A3A79")
		PEACH:
			return Color("#343064")
		MINT:
			return Color("#24574E")
		DISABLED_FILL, UNAVAILABLE_FILL:
			return Color("#292954")
		BORDER:
			return Color("#8484AC")
	if base == LILAC.lightened(0.12) or base == LILAC.lightened(0.10):
		return Color("#3D3D7B")
	if base == LILAC.darkened(0.1):
		return Color("#29295F")
	if base == MINT.lightened(0.10):
		return Color("#2C665D")
	if base == MINT.darkened(0.10):
		return Color("#204A44")
	return base

func text_color(base: Color) -> Color:
	match base:
		PLUM, CREAM:
			return arrow_theme.primary_text()
		MUTED:
			return arrow_theme.secondary_text()
		CORAL:
			return CORAL if arrow_theme.light_background else Color("#FFABA6")
		HINT_ICON_INK:
			return Color("#8A5800") if arrow_theme.light_background else HINT_ICON_INK
	return base

func box(fill: Color, radius: int, border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.set_meta("base_fill", fill)
	style.set_meta("base_border", border)
	style.bg_color = surface_color(fill)
	style.border_color = surface_color(border) if border != PLUM else arrow_theme.primary_text()
	style.set_corner_radius_all(radius)
	style.set_border_width_all(1)
	return style

func set_ink(control: Control, property: StringName, base: Color) -> void:
	var colors: Dictionary = control.get_meta("text_colors", {})
	colors[property] = base
	control.set_meta("text_colors", colors)
	control.add_theme_color_override(property, text_color(base) if property != &"font_outline_color" else background.color)

func refresh_page_theme(view: Control) -> void:
	if not is_instance_valid(view):
		return
	for control in view.get_children():
		if not control is Control or control == board:
			continue
		var colors: Dictionary = control.get_meta("text_colors", {})
		for property in colors:
			set_ink(control, property, colors[property])
		if control is Button or control is Panel:
			for property in [&"panel", &"normal", &"hover", &"pressed", &"focus", &"disabled", &"hover_pressed"]:
				if not control.has_theme_stylebox_override(property):
					continue
				var style := control.get_theme_stylebox(property) as StyleBoxFlat
				if style and style.has_meta("base_fill"):
					style.bg_color = surface_color(style.get_meta("base_fill"))
					var border: Color = style.get_meta("base_border")
					style.border_color = arrow_theme.primary_text() if border == PLUM else surface_color(border)
		control.queue_redraw()

func place(control: Control, rect: Rect2) -> void:
	page.add_child(control)
	control.position = rect.position
	control.size = rect.size

func panel(rect: Rect2, fill: Color, radius: int, border: Color = Color.TRANSPARENT) -> Panel:
	var control := Panel.new()
	control.add_theme_stylebox_override("panel", box(fill, radius, border))
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(control, rect)
	return control

func caption(value: String, rect: Rect2, font_size: int, color: Color, centered := false) -> Label:
	var label := Label.new()
	label.text = value
	set_ink(label, &"font_color", color)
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
		set_ink(button, state, ink)
	button.add_theme_stylebox_override("normal", box(fill, 15, BORDER if custom_fill.a == 0.0 else Color.TRANSPARENT))
	button.add_theme_stylebox_override("hover", box(fill.lightened(0.12), 15, BORDER))
	button.add_theme_stylebox_override("pressed", box(fill.darkened(0.1), 15, BORDER))
	button.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, 15, PLUM))
	if callback.is_valid():
		button.pressed.connect(callback)
	place(button, rect)
	return button

func set_gameplay_icon(button: Button, texture: Texture2D, ink := PLUM) -> void:
	button.icon = texture
	if button.text.is_empty():
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_constant_override("icon_max_width", 26)
	button.add_theme_constant_override("h_separation", 3)
	for state in ["normal", "hover", "focus", "pressed", "hover_pressed"]:
		set_ink(button, "icon_%s_color" % state, ink)
	set_ink(button, &"icon_disabled_color", MUTED)

func add_star_cost_badge(button: Button, cost: int) -> void:
	var badge := Label.new()
	badge.text = str(cost)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_theme_font_size_override("font_size", 14)
	badge.add_theme_color_override("font_color", Color.WHITE)
	var circle := StyleBoxFlat.new()
	circle.bg_color = Color("#C52232")
	circle.set_corner_radius_all(12)
	badge.add_theme_stylebox_override("normal", circle)
	button.add_child(badge)
	badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	badge.offset_left = -18.0
	badge.offset_right = 6.0
	badge.offset_top = -6.0
	badge.offset_bottom = 18.0

func anchor_vertically(control: Control, edge: float, top: float) -> void:
	var height := control.size.y
	control.set_anchor_and_offset(SIDE_BOTTOM, edge, top + height)
	control.set_anchor_and_offset(SIDE_TOP, edge, top)

func center_panel_contents(container: Panel) -> void:
	var center_y := container.get_rect().get_center().y
	for index in range(container.get_index(), page.get_child_count()):
		var child := page.get_child(index) as Control
		anchor_vertically(child, 0.5, child.position.y - center_y)

func new_page(full_height := false) -> void:
	tutorial = null
	set_process(false)
	if is_instance_valid(level_timer):
		level_timer.stop()
	level_timer = null
	clock_label = null
	if light_tween and light_tween.is_running():
		light_tween.kill()
	lighting.hide()
	atmosphere.set_shader_parameter("completion_glow", 0.0)
	discard_page()
	page = Control.new()
	add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	page.offset_left = -240
	page.offset_right = 240
	page.offset_top = -420
	page.offset_bottom = 420
	if full_height:
		page.set_anchor_and_offset(SIDE_TOP, 0.0, 0.0)
		page.set_anchor_and_offset(SIDE_BOTTOM, 1.0, 0.0)

func discard_page() -> void:
	if is_instance_valid(page):
		remove_child(page)
		page.queue_free()

func show_home() -> void:
	new_page(true)
	var logo := TextureRect.new()
	logo.texture = GAME_LOGO
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(logo, Rect2(26, 0, 428, 320))
	anchor_vertically(logo, 0.5, -306.0)

	var play := action("", Rect2(192, 0, 96, 96), open_level.bind(level_index), true)
	play.tooltip_text = "Play"
	play.accessibility_name = "Play"
	play.add_theme_stylebox_override("normal", box(CORAL, 48))
	play.add_theme_stylebox_override("hover", box(CORAL.lightened(0.12), 48, BORDER))
	play.add_theme_stylebox_override("pressed", box(CORAL.darkened(0.1), 48, BORDER))
	play.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, 48, CREAM))
	play.draw.connect(func():
		var center := play.size / 2.0
		play.draw_colored_polygon(PackedVector2Array([
			center + Vector2(-10, -17), center + Vector2(18, 0), center + Vector2(-10, 17)
		]), Color.WHITE)
	)
	anchor_vertically(play, 0.5, 60.0)

	show_navigation("Home")

func show_levels(page_index := -1) -> void:
	if page_index == -1 and is_instance_valid(prepared_levels_page):
		discard_page()
		page = prepared_levels_page
		prepared_levels_page = null
		page.show()
		return
	new_page(true)
	if page_index < 0:
		page_index = floori(float(level_index) / LEVELS_PER_PAGE)
	var first := page_index * LEVELS_PER_PAGE
	var level_count := levels.size()
	var last := mini(first + LEVELS_PER_PAGE, level_count)
	var back := action("←", Rect2(26, 24, 62.1, 59.8), show_home)
	back.tooltip_text = "Home"
	back.add_theme_font_size_override("font_size", 30)
	panel(Rect2(158, 31, 164, 46), TITLE_FILL, 23)
	caption("Levels", Rect2(158, 31, 164, 46), 24, PLUM, true)

	var column_count := 3
	var tile_size := Vector2(116, 109)
	var gap := 14.0
	var padding := 22.0
	var row_count := ceili(float(last - first) / column_count)
	var grid_height := row_count * tile_size.y + maxi(0, row_count - 1) * gap
	var has_pagination := level_count > LEVELS_PER_PAGE
	var pagination_height := 52.0
	var panel_height := grid_height + padding * 2.0
	if has_pagination:
		panel_height += gap + pagination_height
	var container := panel(Rect2(30, 106, 420, panel_height), PANEL_FILL, 26, BORDER)
	var grid_origin := container.position + Vector2.ONE * padding
	for index in range(first, last):
		var locked := is_level_locked(index)
		var complete := not locked and is_cleared(index)
		var current := index == level_index and not complete
		var fill := MINT if complete else CORAL if current else LILAC
		var ink := Color.WHITE if current else PLUM
		var slot := index - first
		var position := grid_origin + Vector2(slot % column_count, floori(float(slot) / column_count)) * (tile_size + Vector2.ONE * gap)
		var tile := action(str(index + 1), Rect2(position, tile_size), open_level.bind(index),
			false, fill, ink)
		tile.disabled = locked
		var level: Dictionary = levels[index]
		tile.tooltip_text = "%s · %d×%d · %s" % [difficulty(index + 1),
			int(level["width"]), int(level["height"]),
			"Completed" if complete else "Locked" if locked else "Play"]
		tile.add_theme_font_size_override("font_size", 30)
		set_ink(tile, &"font_disabled_color", MUTED)
		for state in ["normal", "hover", "pressed", "disabled"]:
			var state_fill := fill
			match state:
				"hover": state_fill = fill.lightened(0.10)
				"pressed": state_fill = fill.darkened(0.10)
				"disabled": state_fill = DISABLED_FILL
			var style := box(state_fill, 19, BORDER if locked else fill.darkened(0.12))
			style.content_margin_bottom = 34.0
			style.shadow_color = Color("#43284f26")
			style.shadow_size = 2
			style.shadow_offset = Vector2(0, 3)
			tile.add_theme_stylebox_override(state, style)
		var rank := best_level_rank(index) if complete else ""
		if not rank.is_empty():
			tile.tooltip_text += " · Best rank %s" % rank
		tile.draw.connect(draw_level_status.bind(tile, complete, locked, ink, rank))
		if rank == "S":
			var flip_duration := 0.48
			var flip := tile.create_tween().set_loops()
			flip.tween_interval(10.0 - flip_duration)
			var update_stamp := func(angle: float):
				tile.set_meta("rank_stamp_width", maxf(0.03, absf(cos(angle))))
				tile.queue_redraw()
			flip.tween_method(update_stamp, 0.0, PI, flip_duration)
	if has_pagination:
		var pagination_y := grid_origin.y + grid_height + gap
		var previous := action("‹", Rect2(64, pagination_y, 59.8, pagination_height), show_levels.bind(page_index - 1))
		previous.add_theme_font_size_override("font_size", 23)
		previous.disabled = first == 0
		previous.tooltip_text = "Previous levels"
		caption("%d – %d" % [first + 1, last], Rect2(130, pagination_y, 220, pagination_height), 21, PLUM, true)
		var next := action("›", Rect2(356, pagination_y, 59.8, pagination_height), show_levels.bind(page_index + 1))
		next.add_theme_font_size_override("font_size", 23)
		next.disabled = last == level_count
		next.tooltip_text = "Next levels"
	center_panel_contents(container)
	show_navigation("Levels")

func difficulty(number: int) -> String:
	if number <= 10:
		return "Easy"
	if number >= 21 and number <= 50:
		return "Medium"
	if number <= 79:
		return "Hard"
	return "Nightmare"

func best_level_rank(index: int) -> String:
	var rank: String = progress.get_value("level_ranks", "level_%d" % (index + 1), "")
	return rank if rank in WIN_RANKS else ""

func draw_level_status(tile: Button, complete: bool, locked: bool, ink: Color, rank: String) -> void:
	var center := Vector2(tile.size.x / 2.0, tile.size.y - 30.0)
	if not rank.is_empty():
		var font := tile.get_theme_font("font")
		var font_size := 21
		var baseline := (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
		var paper := Color("#FFF3DF")
		var red := Color("#A71930")
		var stamp_width: float = tile.get_meta("rank_stamp_width", 1.0)
		tile.draw_set_transform(center, deg_to_rad(-9.0), Vector2(stamp_width, 1.0))
		tile.draw_rect(Rect2(-24, -14, 48, 28), paper)
		tile.draw_rect(Rect2(-23, -13, 46, 26), red, false, 2.0, true)
		tile.draw_rect(Rect2(-20, -10, 40, 20), red, false, 1.0, true)
		tile.draw_string(font, Vector2(-20, baseline), rank, HORIZONTAL_ALIGNMENT_CENTER,
			40, font_size, red)
		# Small fixed flecks give the ink a worn edge without changing on redraw.
		for fleck: Vector2 in [Vector2(-18, -13), Vector2(13, -10), Vector2(23, 5),
				Vector2(-10, 10), Vector2(4, 13), Vector2(-3, -3), Vector2(2, 4)]:
			tile.draw_circle(fleck, 0.7, paper, true, -1.0, true)
		tile.draw_set_transform(Vector2.ZERO)
	elif complete:
		tile.draw_polyline(PackedVector2Array([center + Vector2(-9, 0),
			center + Vector2(-3, 6), center + Vector2(10, -7)]), text_color(PLUM), 3.5, true)
	elif locked:
		tile.draw_arc(center + Vector2(0, -3), 5.0, PI, TAU, 16, text_color(MUTED), 2.5, true)
		tile.draw_rect(Rect2(center + Vector2(-7, -3), Vector2(14, 11)), text_color(MUTED))
		tile.draw_circle(center + Vector2(0, 2), 1.5, surface_color(DISABLED_FILL), true, -1.0, true)
	else:
		tile.draw_colored_polygon(PackedVector2Array([center + Vector2(-5, -8),
			center + Vector2(8, 0), center + Vector2(-5, 8)]), text_color(ink))

func show_navigation(current_tab: String) -> void:
	var tray := panel(Rect2(24, 0, 432, 80), PANEL_FILL, 27, BORDER)
	anchor_vertically(tray, 1.0, -100.0)

	var tabs := ["Home", "Levels", "Settings"]
	var destinations: Array[Callable] = [show_home, show_levels, show_settings]
	var current_index := tabs.find(current_tab)
	for index in range(tabs.size()):
		var label: String = tabs[index]
		var selected := label == current_tab
		var fill := TITLE_FILL if selected else Color.TRANSPARENT
		var navigate := Callable() if selected else swipe_to_tab.bind(destinations[index], signi(index - current_index))
		var tab := action(label, Rect2(32 + index * 140, 0, 136, 68), navigate)
		tab.tooltip_text = label + " · Current screen" if selected else label
		tab.add_theme_font_size_override("font_size", 17)
		for state in ["normal", "hover", "pressed"]:
			var state_fill := fill
			if state != "normal" and not selected:
				state_fill = LILAC
			var style := box(state_fill, 20)
			style.content_margin_top = 30.0
			tab.add_theme_stylebox_override(state, style)
		tab.draw.connect(draw_navigation_icon.bind(tab, label))
		anchor_vertically(tab, 1.0, -94.0)

func swipe_to_tab(destination: Callable, direction: int) -> void:
	destination.call()
	var resting_x := page.position.x
	page.position.x += direction * size.x
	page.create_tween().tween_property(page, "position:x", resting_x, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func draw_navigation_icon(tab: Button, label: String) -> void:
	var center := Vector2(tab.size.x / 2.0, 22.0)
	match label:
		"Home":
			var roof := PackedVector2Array([center + Vector2(-14, 1),
				center + Vector2(0, -12), center + Vector2(14, 1)])
			tab.draw_colored_polygon(roof, text_color(PLUM))
			tab.draw_rect(Rect2(center + Vector2(-9, 0), Vector2(7, 10)), text_color(PLUM))
			tab.draw_rect(Rect2(center + Vector2(2, 0), Vector2(7, 10)), text_color(PLUM))
			tab.draw_rect(Rect2(center + Vector2(-9, -1), Vector2(18, 5)), text_color(PLUM))
		"Levels":
			for y in [-10, 2]:
				for x in [-10, 2]:
					tab.draw_rect(Rect2(center + Vector2(x, y), Vector2(8, 8)), text_color(PLUM))
		"Settings":
			for tooth in range(8):
				var direction := Vector2.from_angle(TAU * tooth / 8.0)
				tab.draw_line(center + direction * 8.0, center + direction * 13.0, text_color(PLUM), 4.0, true)
			tab.draw_arc(center, 8.0, 0.0, TAU, 36, text_color(PLUM), 5.0, true)

func open_level(index: int) -> void:
	if is_level_locked(index):
		return
	level_index = index
	start_level(index == 0 and should_offer_tutorial())

func update_background() -> void:
	background.color = arrow_theme.background_color()
	atmosphere.set_shader_parameter("background_color", Vector3(background.color.r, background.color.g, background.color.b))
	refresh_page_theme(page)
	refresh_page_theme(prepared_levels_page)
	refresh_tutorial_pointer()

func draw_background_icon(toggle: Button) -> void:
	var center := Vector2(20 if toggle.size.x > 75.0 else toggle.size.x / 2.0, toggle.size.y / 2.0)
	if arrow_theme.light_background:
		toggle.draw_circle(center, 4.5, text_color(PLUM), true, -1.0, true)
		for ray in range(8):
			var direction := Vector2.from_angle(ray * TAU / 8.0)
			toggle.draw_line(center + direction * 7.0, center + direction * 10.0, text_color(PLUM), 1.5, true)
	else:
		toggle.draw_arc(center, 8.0, 0.8, TAU - 0.8, 24, text_color(PLUM), 2.0, true)
		toggle.draw_arc(center + Vector2(9, 0), 6.7,
			2.11, 4.17, 18, text_color(PLUM), 2.0, true)

func add_background_button(rect: Rect2, show_label := false) -> void:
	var toggle := action("", rect, Callable())
	toggle.tooltip_text = "Switch between light and dark backgrounds"
	toggle.accessibility_name = toggle.tooltip_text
	var refresh := func():
		if show_label:
			toggle.text = "   Light" if arrow_theme.light_background else "   Dark"
		toggle.queue_redraw()
	toggle.draw.connect(draw_background_icon.bind(toggle))
	arrow_theme.changed.connect(toggle.queue_redraw)
	toggle.pressed.connect(func():
		arrow_theme.light_background = not arrow_theme.light_background
		arrow_theme.save(progress)
		refresh.call()
	)
	refresh.call()

func show_settings() -> void:
	new_page(true)
	var back := action("←", Rect2(26, 24, 62.1, 59.8), show_home)
	back.tooltip_text = "Home"
	back.add_theme_font_size_override("font_size", 30)
	panel(Rect2(146, 31, 188, 46), TITLE_FILL, 23)
	caption("Settings", Rect2(146, 31, 188, 46), 24, PLUM, true)

	var container := panel(Rect2(26, 103, 428, 606), PANEL_FILL, 26, BORDER)
	panel(Rect2(44, 121, 392, 62), LILAC, 16)
	caption("Background", Rect2(65, 121, 224, 62), 24, PLUM)
	add_background_button(Rect2(313, 131, 105, 42), true)
	var palette := action("", Rect2(44, 187, 190, 37), Callable())
	var effects := action("", Rect2(246, 187, 190, 37), Callable())
	var refresh := func():
		palette.text = "Palette: Universal" if arrow_theme.universal_palette else "Palette: Theme"
		effects.text = "Arrow effects: On" if arrow_theme.visual_effects else "Arrow effects: Off"
	palette.pressed.connect(func():
		arrow_theme.universal_palette = not arrow_theme.universal_palette
		arrow_theme.save(progress)
		refresh.call()
	)
	effects.pressed.connect(func():
		arrow_theme.visual_effects = not arrow_theme.visual_effects
		arrow_theme.save(progress)
		refresh.call()
	)
	refresh.call()
	setting_toggle("Music", "music", 230, true)
	setting_toggle("Sound", "sound", 298, true)
	setting_toggle("Vibration", "vibration", 366, false)
	panel(Rect2(44, 434, 392, 1), BORDER, 0)

	var language := panel(Rect2(44, 444, 392, 62), LILAC, 16)
	language.draw.connect(draw_setting_icon.bind(language, "language"))
	caption("Language", Rect2(112, 444, 180, 62), 24, PLUM)
	caption("English", Rect2(315, 444, 105, 62), 18, MUTED, true)
	unavailable_setting("Restore Purchases", "restore", 512, "Purchases are unavailable in this preview")
	unavailable_setting("Remove Ads", "ads", 580, "Afterglow currently has no ads")
	action("Help · Replay tutorial", Rect2(44, 650, 266, 48), start_tutorial)
	var version: String = ProjectSettings.get_setting("application/config/version")
	caption("Version %s" % version, Rect2(316, 658, 116, 32), 16, MUTED, true)

	center_panel_contents(container)
	show_navigation("Settings")

func unavailable_setting(label: String, key: String, y: float, message: String) -> void:
	var row := action(label, Rect2(44, y, 392, 62), Callable())
	row.disabled = true
	row.tooltip_text = message
	row.alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_theme_font_size_override("font_size", 22)
	set_ink(row, &"font_disabled_color", MUTED)
	var style := box(UNAVAILABLE_FILL, 16)
	style.content_margin_left = 68.0
	row.add_theme_stylebox_override("disabled", style)
	row.draw.connect(draw_setting_icon.bind(row, key))

func setting_toggle(label: String, key: String, y: float, default_value: bool) -> void:
	var row := panel(Rect2(44, y, 392, 62), LILAC, 16)
	row.draw.connect(draw_setting_icon.bind(row, key))
	caption(label, Rect2(112, y, 195, 62), 24, PLUM)
	var toggle := action("", Rect2(313, y + 10, 105, 42), Callable())
	toggle.tooltip_text = label
	toggle.toggle_mode = true
	toggle.set_pressed_no_signal(progress.get_value("settings", key, default_value))
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		toggle.add_theme_stylebox_override(state, box(Color.TRANSPARENT, 18))
	toggle.draw.connect(draw_setting_toggle.bind(toggle))
	toggle.toggled.connect(func(enabled: bool):
		progress.set_value("settings", key, enabled)
		progress.save("user://progress.cfg")
		if key == "music":
			sync_music()
		elif key == "vibration" and enabled:
			Input.vibrate_handheld(35)
		toggle.queue_redraw()
	)

func draw_setting_icon(row: Control, key: String) -> void:
	var center := Vector2(31, row.size.y / 2.0)
	match key:
		"music":
			row.draw_circle(center + Vector2(-5, 7), 4.5, text_color(PLUM), true, -1.0, true)
			row.draw_polyline(PackedVector2Array([center + Vector2(-1, 6),
				center + Vector2(-1, -10), center + Vector2(9, -7)]), text_color(PLUM), 3.0, true)
		"sound":
			row.draw_colored_polygon(PackedVector2Array([center + Vector2(-11, -4),
				center + Vector2(-6, -4), center + Vector2(0, -9), center + Vector2(0, 9),
				center + Vector2(-6, 4), center + Vector2(-11, 4)]), text_color(PLUM))
			row.draw_arc(center, 7.0, -0.85, 0.85, 12, text_color(PLUM), 2.0, true)
			row.draw_arc(center, 11.0, -0.9, 0.9, 12, text_color(PLUM), 2.0, true)
		"vibration":
			row.draw_rect(Rect2(center - Vector2(6, 10), Vector2(12, 20)), text_color(PLUM), false, 2.0)
			row.draw_line(center + Vector2(-11, -4), center + Vector2(-11, 4), text_color(PLUM), 2.5, true)
			row.draw_line(center + Vector2(11, -4), center + Vector2(11, 4), text_color(PLUM), 2.5, true)
		"language":
			row.draw_arc(center, 10.0, 0.0, TAU, 32, text_color(PLUM), 2.0, true)
			row.draw_line(center - Vector2(10, 0), center + Vector2(10, 0), text_color(PLUM), 2.0, true)
			row.draw_line(center - Vector2(0, 10), center + Vector2(0, 10), text_color(PLUM), 2.0, true)

		"restore":
			row.draw_arc(center, 10.0, -2.5, 1.7, 24, text_color(MUTED), 2.7, true)
			row.draw_colored_polygon(PackedVector2Array([center + Vector2(-10, -6),
				center + Vector2(-11, 1), center + Vector2(-4, -3)]), text_color(MUTED))
		"ads":
			row.draw_arc(center, 10.0, 0.0, TAU, 32, text_color(MUTED), 2.7, true)
			row.draw_line(center + Vector2(-7, 7), center + Vector2(7, -7), text_color(MUTED), 2.7, true)

func draw_setting_toggle(toggle: Button) -> void:
	var enabled := toggle.button_pressed
	var fill := Color("#34745f") if enabled else Color("#70556a")
	toggle.draw_style_box(box(fill, 21), Rect2(Vector2.ZERO, toggle.size))
	var knob_x := toggle.size.x - 21.0 if enabled else 21.0
	toggle.draw_circle(Vector2(knob_x, 21.0), 15.0, Color.WHITE, true, -1.0, true)
	toggle.draw_string(interface_font, Vector2(17 if enabled else 50, 26),
		"ON" if enabled else "OFF", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)

func add_skip_level_button() -> void:
	var button := action("", Rect2(384, 0, 64, 48), skip_level)
	set_gameplay_icon(button, SKIP_ICON)
	anchor_vertically(button, 1.0, -76.0)
	button.accessibility_name = "Skip level"
	button.disabled = level_index + 1 >= levels.size()
	button.tooltip_text = "Skip to the next level" if not button.disabled else "Final level"

func skip_level() -> void:
	var next_index := level_index + 1
	if finished or next_index >= levels.size():
		return
	progress.set_value("skipped_levels", "level_%d" % next_index, true)
	if tutorial != null:
		progress.set_value("tutorial", "tutorial_skipped", true)
	progress.save("user://progress.cfg")
	open_level(next_index)

func add_grid_button() -> void:
	var toggle := action("", Rect2(32, 0, 52, 48), Callable())
	anchor_vertically(toggle, 1.0, -76.0)
	toggle.toggle_mode = true
	grid_button = toggle
	toggle.set_pressed_no_signal(board.show_grid_lines)
	for state in ["pressed", "hover_pressed"]:
		toggle.add_theme_stylebox_override(state, box(TITLE_FILL, 15, PLUM))
	var refresh := func():
		toggle.tooltip_text = "Hide escape guides" if toggle.button_pressed else "Show escape guides"
		toggle.accessibility_name = toggle.tooltip_text
		set_gameplay_icon(toggle, GRID_ICON, PLUM if toggle.button_pressed else MUTED)
	toggle.toggled.connect(func(enabled: bool):
		board.show_grid_lines = enabled
		progress.set_value("settings", "show_grid_lines", enabled)
		progress.save("user://progress.cfg")
		refresh.call()
		if tutorial != null:
			tutorial.grid_toggled()
	)
	refresh.call()

func add_center_button() -> void:
	var button := action("", Rect2(336, 32, 52, 48), board.reset_view)
	button.tooltip_text = "Center board and reset zoom"
	button.accessibility_name = button.tooltip_text
	set_gameplay_icon(button, RECENTER_ICON)

func sync_music() -> void:
	if progress.get_value("settings", "music", true):
		if not music_player.playing:
			music_player.play()
	else:
		music_player.stop()

func should_offer_tutorial() -> bool:
	return not is_cleared(0) and not progress.get_value("tutorial", "tutorial_completed", false) \
		and not progress.get_value("tutorial", "tutorial_skipped", false)

func start_tutorial() -> void:
	level_index = 0
	start_level(true)

func restart_level() -> void:
	start_level(tutorial != null and tutorial.step != FirstLightTutorial.Step.COMPLETED)

func setup_tutorial() -> void:
	hint.disabled = true
	tutorial_footer = panel(Rect2(24, 0, 432, 176), PANEL_FILL, 24, BORDER)
	tutorial_message = caption("", Rect2(44, 0, 392, 63), 19, PLUM, true)
	tutorial_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tutorial_illustration = Control.new()
	tutorial_illustration.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(tutorial_illustration, Rect2(150, 0, 180, 45))
	tutorial_illustration.draw.connect(draw_blocking_example.bind(tutorial_illustration))
	tutorial_skip = action("Skip tutorial", Rect2(44, 0, 152, 48), skip_tutorial)
	tutorial_next = action("Start", Rect2(284, 0, 152, 48), tutorial.advance_prompt, true)
	layout_tutorial_prompt()
	tutorial_pointer = TutorialPointer.new()
	page.add_child(tutorial_pointer)
	tutorial_pointer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tutorial.changed.connect(refresh_tutorial)
	refresh_tutorial()

func layout_tutorial_prompt() -> void:
	var top := (grid_bottom + page.size.y - 86.0 - tutorial_footer.size.y) * 0.5
	anchor_vertically(tutorial_footer, 0.0, top)
	anchor_vertically(tutorial_message, 0.0, top + 6.0)
	anchor_vertically(tutorial_illustration, 0.0, top + 71.0)
	anchor_vertically(tutorial_skip, 0.0, top + 120.0)
	anchor_vertically(tutorial_next, 0.0, top + 120.0)

func refresh_tutorial() -> void:
	var step := tutorial.step
	var complete := step == FirstLightTutorial.Step.COMPLETED
	tutorial_message.text = FirstLightTutorial.MESSAGES[step]
	tutorial_footer.visible = not complete
	tutorial_message.visible = not complete
	tutorial_skip.visible = not complete
	tutorial_illustration.visible = step == FirstLightTutorial.Step.BLOCKING_EXPLANATION
	tutorial_next.visible = step == FirstLightTutorial.Step.WELCOME or tutorial_illustration.visible
	tutorial_next.text = "Next" if tutorial_illustration.visible else "Start"
	grid_button.disabled = step != FirstLightTutorial.Step.GRID_TOGGLE
	refresh_tutorial_pointer()

func refresh_tutorial_pointer() -> void:
	if tutorial == null or not is_instance_valid(tutorial_pointer):
		return
	var color := Color("#B45309") if arrow_theme.light_background else Color("#FFD166")
	if tutorial.step == FirstLightTutorial.Step.GRID_TOGGLE:
		tutorial_pointer.point_at(grid_button.get_rect(), color)
		return
	var index := tutorial.target_arrow()
	if index >= 0 and board.can_select(index):
		var path: Array = board.paths[index]
		var offset: Vector2 = board.position + board.view_offset()
		var start: Vector2 = offset + board._point(path[0]) * board.zoom
		var tip: Vector2 = offset + board._point(path[-1]) * board.zoom
		var bounds := Rect2(start, Vector2.ZERO).expand(tip).grow(10.0)
		tutorial_pointer.point_at(bounds, color)
	else:
		tutorial_pointer.clear_target()

func skip_tutorial() -> void:
	if tutorial == null:
		return
	progress.set_value("tutorial", "tutorial_skipped", true)
	progress.save("user://progress.cfg")
	tutorial = null
	tutorial_pointer.clear_target()
	for item in [tutorial_footer, tutorial_message, tutorial_illustration, tutorial_next, tutorial_skip, tutorial_pointer]:
		item.hide()
		item.queue_free()
	hint.disabled = false
	grid_button.disabled = false

func draw_blocking_example(art: Control) -> void:
	var ink := Color("#B45309") if arrow_theme.light_background else Color("#FFD166")
	art.draw_line(Vector2(26, 23), Vector2(87, 23), ink, 4.0, true)
	art.draw_polyline(PackedVector2Array([Vector2(77, 15), Vector2(88, 23), Vector2(77, 31)]), ink, 4.0, true)
	art.draw_dashed_line(Vector2(96, 23), Vector2(151, 23), text_color(MUTED), 2.0, 5.0)
	art.draw_line(Vector2(119, 8), Vector2(119, 38), text_color(CORAL), 5.0, true)
	art.draw_polyline(PackedVector2Array([Vector2(111, 17), Vector2(119, 8), Vector2(127, 17)]),
		text_color(CORAL), 4.0, true)

func start_level(guided := false) -> void:
	if is_instance_valid(prepared_levels_page):
		prepared_levels_page.queue_free()
		prepared_levels_page = null
	new_page(true)
	if guided:
		tutorial = FirstLightTutorial.new()
	atmosphere.set_shader_parameter("restored_light", 0.0)
	lighting.show()
	life = 3
	finished = false
	var back := action("", Rect2(28, 30, 57.5, 52.9), show_levels)
	set_gameplay_icon(back, BACK_ICON)
	back.tooltip_text = "Levels"
	back.accessibility_name = "Back to levels"
	panel(Rect2(165, 31, 150, 49), CREAM, 22)
	caption("Level %d" % (level_index + 1), Rect2(165, 31, 150, 49), 25, PLUM, true)
	var restart := action("", Rect2(398, 32, 50, 48), restart_level)
	set_gameplay_icon(restart, RESTART_ICON)
	restart.tooltip_text = "Restart puzzle"
	restart.accessibility_name = restart.tooltip_text
	panel(Rect2(32, 91, 416, 1), BORDER, 0)
	panel(Rect2(32, 101, 124, 44), CREAM, 19)
	hearts = caption("", Rect2(32, 101, 124, 44), 27, CORAL, true)
	hint = action("", Rect2(384, 99, 64, 48), show_hint)
	set_gameplay_icon(hint, HINT_ICON, HINT_ICON_INK)
	add_star_cost_badge(hint, HINT_COST)
	hint.tooltip_text = "Reveal a safe arrow for %d stars" % HINT_COST
	hint.accessibility_name = hint.tooltip_text

	board = Board.new()
	board.set_arrow_theme(arrow_theme)
	board.magnify_enabled = level_index >= 1
	board.allow_universal_palette = level_index != 0
	board.arrow_size_scale = 0.8 if level_index >= 150 else 1.0
	board.enlarge_pressed_arrowhead = level_index == 0
	board.show_grid_lines = progress.get_value("settings", "show_grid_lines", true)
	board.clip_contents = true
	place(board, Rect2(24, 0, 432, 432))
	page.move_child(board, 0)
	var level: Dictionary = levels[level_index]
	var assignments := PackedInt32Array(level.get("arrow_palette_indices", []))
	if assignments.is_empty():
		assignments = ArrowTheme.load_arrow_assignments(progress, level_index + 1, level.paths.size())
	board.configure(level, assignments)
	layout_board()
	board.path_selected.connect(choose_path)
	add_skip_level_button()
	add_grid_button()
	add_center_button()
	if tutorial != null:
		setup_tutorial()
	elif level_index == 1 and not progress.get_value("tutorial", "pinch_tutorial_seen", false):
		setup_pinch_tutorial()
	if not board.obstacles.is_empty():
		var instruction := "Clear marked arrows to open blocking lines." if not board.line_for_arrow.is_empty() else "Clear marked arrows to break crystals."
		if board.countdown_start > 0:
			var blocks := "blocks" if board.countdown_cells.size() > 1 else "block"
			instruction = "Send %d arrows out to remove the numbered %s." % [board.countdown_start, blocks]
		var tip := caption(instruction, Rect2(24, 0, 432, 35), 18, CREAM, true)
		set_ink(tip, &"font_outline_color", PLUM)
		tip.add_theme_constant_override("outline_size", 4)
		anchor_vertically(tip, 1.0, -117.0)

	update_hud()
	var seconds := int(levels[level_index]["seconds"])
	if seconds > 0:
		start_clock(seconds)
	level_started_msec = Time.get_ticks_msec()

func setup_pinch_tutorial() -> void:
	var card := panel(Rect2(24, 0, 432, 116), PANEL_FILL, 24, BORDER)
	var message := caption("Spread two fingers apart to zoom in.",
		Rect2(42, 0, 396, 48), 19, PLUM, true)
	var skip := action("Skip", Rect2(176, 0, 128, 48), Callable())
	anchor_vertically(card, 1.0, -214.0)
	anchor_vertically(message, 1.0, -208.0)
	anchor_vertically(skip, 1.0, -156.0)
	var gesture := SpreadGesture.new()
	page.add_child(gesture)
	gesture.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	gesture.offset_left = 13
	gesture.offset_right = 101
	gesture.offset_top = 30
	gesture.offset_bottom = 118
	gesture.start(true)
	var dismiss := func():
		gesture.stop()
		progress.set_value("tutorial", "pinch_tutorial_seen", true)
		progress.save("user://progress.cfg")
		card.hide()
		message.hide()
		skip.hide()
	skip.pressed.connect(dismiss)
	var lesson := {"peak_zoom": 0.0}
	board.pinch_zoomed.connect(func(scale: float):
		if not card.visible:
			return
		if lesson.peak_zoom == 0.0 and scale >= 0.95:
			gesture.start(false)
			message.text = "Pinch two fingers together to zoom out."
			lesson.peak_zoom = scale
		elif lesson.peak_zoom > 0.0:
			lesson.peak_zoom = maxf(scale, lesson.peak_zoom)
			if scale <= lesson.peak_zoom - 0.10:
				dismiss.call()
	)

func start_clock(seconds: int) -> void:
	panel(Rect2(178, 101, 124, 44), CREAM, 19)
	clock_label = caption("", Rect2(178, 101, 124, 44), 25, PLUM, true)
	level_timer = Timer.new()
	level_timer.one_shot = true
	page.add_child(level_timer)
	level_timer.timeout.connect(func():
		_process(0.0)
		end_level(false, "Time’s up!")
	)
	level_timer.start(seconds)
	_process(0.0)
	set_process(true)

func _process(_delta: float) -> void:
	var seconds := ceili(level_timer.time_left)
	var text := "%d:%02d" % [floori(seconds / 60.0), seconds % 60]
	if clock_label.text != text:
		clock_label.text = text
		set_ink(clock_label, &"font_color", CORAL if seconds <= 30 else PLUM)

func update_hud() -> void:
	hearts.text = "♥ ".repeat(life) + "♡ ".repeat(3 - life)

func level_stars() -> float:
	return (board.paths.size() - board.active.size()) * 0.25

func stars_balance() -> float:
	return float(progress.get_value("rewards", "stars", 0))

func spend_stars(cost: int) -> bool:
	var balance := stars_balance()
	if balance < cost:
		return false
	progress.set_value("rewards", "stars", balance - cost)
	if progress.save("user://progress.cfg") != OK:
		progress.set_value("rewards", "stars", balance)
		return false
	update_hud()
	return true

func show_hint() -> void:
	if finished or tutorial != null:
		return
	var index: int = board.find_hint()
	if index >= 0 and stars_balance() < HINT_COST:
		hint.tooltip_text = "You need %d stars in your wallet" % HINT_COST
	elif index >= 0 and spend_stars(HINT_COST):
		board.animate_hint(index, HINT_PHRASES[next_hint_phrase])
		next_hint_phrase = (next_hint_phrase + 1) % HINT_PHRASES.size()

func choose_path(index: int) -> void:
	if finished or not board.can_select(index):
		return
	if tutorial != null and tutorial.target_arrow() != index:
		return
	var current := board
	var valid: bool = board.can_exit(index)
	if progress.get_value("settings", "sound", true):
		sound_player.pitch_scale = 1.15 if valid else 0.65
		sound_player.play()
	if not valid:
		life -= 1
		if progress.get_value("settings", "vibration", false):
			Input.vibrate_handheld(65)
		update_hud()
		if life == 0:
			end_level(false)
	if tutorial != null and valid:
		tutorial_pointer.clear_target()
	await current.animate_path(index, not valid)
	if finished or not is_instance_valid(current) or current.get_parent() != page:
		return
	if valid:
		update_hud()
		if tutorial != null:
			tutorial.arrow_escaped(index, board.active.is_empty())
		if light_tween and light_tween.is_running():
			light_tween.kill()
		var restored := 1.0 - float(board.active.size()) / float(board.paths.size())
		light_tween = board.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		light_tween.tween_property(atmosphere, "shader_parameter/restored_light", restored, 0.6)
		if board.active.is_empty():
			light_tween.parallel().tween_property(atmosphere, "shader_parameter/completion_glow", 1.0, 0.8)
	if board.active.is_empty():
		if tutorial != null and tutorial.step == FirstLightTutorial.Step.COMPLETED:
			progress.set_value("tutorial", "tutorial_completed", true)
		progress.set_value("progress", "level_%d" % (level_index + 1), true)
		end_level(true)

func end_level(won: bool, loss_message := "Out of lives") -> void:
	if finished:
		return
	finished = true
	if is_instance_valid(level_timer):
		level_timer.stop()
		set_process(false)
	hint.disabled = true
	if won:
		var elapsed_seconds := (Time.get_ticks_msec() - level_started_msec) / 1000
		# Allow half a second per arrow plus setup time, rounded up to five seconds.
		var target := 5 * ceili((15.0 + board.paths.size() * 0.5) / 5.0)
		var rank := GradeStamp.grade_for(true, life, elapsed_seconds, target)
		var previous := best_level_rank(level_index)
		if previous.is_empty() or WIN_RANKS.find(rank) < WIN_RANKS.find(previous):
			progress.set_value("level_ranks", "level_%d" % (level_index + 1), rank)
		progress.set_value("rewards", "stars", stars_balance() + level_stars())
		progress.save("user://progress.cfg")
		show_level_results(elapsed_seconds, rank)
		return
	anchor_vertically(panel(Rect2(44, 0, 392, 178), PEACH, 20, BORDER), 0.5, -89.0)
	var result := caption(loss_message, Rect2(66, 0, 348, 68), 32, PLUM, true)
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	anchor_vertically(result, 0.5, -77.0)
	var retry := action("Try again", Rect2(94, 0, 292, 57), start_level, true)
	anchor_vertically(retry, 0.5, -4.0)

	var stamp_layer := Control.new()
	stamp_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(stamp_layer)
	stamp_layer.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	var stamp := GradeStamp.new()
	stamp_layer.add_child(stamp)
	stamp.play(GradeStamp.grade_for(false, 0, 0, 0), Vector2.ZERO, Vector2(153, -82))

func show_level_results(elapsed_seconds: int, rank: String) -> void:
	var message := ""
	if level_index == 9:
		message = "First Light Completed! Your next adventure awaits."
	if tutorial != null and tutorial.step == FirstLightTutorial.Step.COMPLETED:
		message = FirstLightTutorial.MESSAGES[FirstLightTutorial.Step.COMPLETED]
	var has_next := not is_level_locked(level_index + 1)
	var advance := open_level.bind(level_index + 1) if has_next else show_levels
	var overlay := Control.new()
	page.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var results := LevelResults.new()
	overlay.add_child(results)
	results.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	var half_size := LevelResults.ART_SIZE * LevelResults.SCALE * 0.5
	results.offset_left = -half_size.x
	results.offset_right = half_size.x
	results.offset_top = -half_size.y
	results.offset_bottom = half_size.y
	results.populate(level_index + 1, elapsed_seconds, life, board.paths.size(), rank, message,
		show_home, advance, restart_level, has_next, level_stars(), stars_balance())
