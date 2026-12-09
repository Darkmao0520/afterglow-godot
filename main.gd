extends Control

const Board = preload("res://board.gd")
const AFTERGLOW = preload("res://afterglow.gdshader")
const MUSIC = preload("res://audio/afterglow.ogg")
const ARROW_SOUND = preload("res://audio/arrow.wav")
const NUNITO = preload("res://fonts/Nunito.ttf")
const BACKGROUND_IMAGE = preload("res://assets/images/background.png")
const LEVELS_PER_PAGE = 12
const PLAYABLE_LEVEL_LIMIT = 20
const CREAM = Color("#fff3df")
const PLUM = Color("#43284f")
const CORAL = Color("#b74236")
const PEACH = Color("#fce0b6")
const BORDER = Color("#dfc5af")
const MUTED = Color("#70556a")
const LILAC = Color("#eadcf8")
const MINT = Color("#88f1cb")

var interface_font := FontVariation.new()
var music_player := AudioStreamPlayer.new()
var sound_player := AudioStreamPlayer.new()
var background: TextureRect
var lighting: ColorRect
var atmosphere := ShaderMaterial.new()
var light_tween: Tween
var page: Control
var board: Control
var hearts: Label
var level_timer: Timer
var clock_label: Label
var hint: Button
var life := 3
var level_index := 0
var levels: Array = []
var progress := ConfigFile.new()
var finished := false

func _ready() -> void:
	theme = Theme.new()
	interface_font.base_font = NUNITO
	interface_font.variation_opentype = {"wght": 800}
	theme.default_font = interface_font
	background = TextureRect.new()
	background.texture = BACKGROUND_IMAGE
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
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
	lighting.resized.connect(update_atmosphere_size)
	update_atmosphere_size()

	levels = JSON.parse_string(FileAccess.get_file_as_string("res://levels.json"))
	progress.load("user://progress.cfg")
	music_player.stream = MUSIC.duplicate()
	music_player.stream.loop = true
	music_player.volume_db = -17.0
	add_child(music_player)
	sound_player.stream = ARROW_SOUND
	sound_player.volume_db = -10.0
	add_child(sound_player)
	sync_music()
	while level_index + 1 < mini(levels.size(), PLAYABLE_LEVEL_LIMIT) and is_cleared(level_index):
		level_index += 1
	show_home()

func update_atmosphere_size() -> void:
	atmosphere.set_shader_parameter("viewport_size", lighting.size)
	if is_instance_valid(board) and board.get_parent() == page:
		layout_board()

func layout_board() -> void:
	var max_width := lighting.size.x - 16.0
	var max_height := minf(max_width * 1.40, lighting.size.y - 260.0)
	var band := Vector2.ZERO
	var center_y := page.size.y * 0.5
	if level_index >= 10 and level_index < 20:
		var band_top := hearts.get_rect().end.y + 8.0
		band = Vector2(band_top, minf(band_top + lighting.size.y * 0.7, lighting.size.y))
		max_height = maxf(32.0, band.y - band.x)
		center_y = (band.x + band.y) * 0.5
	var spans := Vector2(board.grid_dimensions) - Vector2.ONE
	var step := minf((max_width - 32.0) / spans.x, (max_height - 32.0) / spans.y)
	board.size = spans * step + Vector2.ONE * 32.0
	board.position.x = (page.size.x - board.size.x) / 2.0
	anchor_vertically(board, 0.5, center_y - page.size.y * 0.5 - board.size.y / 2.0)
	board.update_grid_geometry()
	atmosphere.set_shader_parameter("board_half_size", board.size / 2.0)
	atmosphere.set_shader_parameter("play_background_band", band)

func is_cleared(index: int) -> bool:
	return progress.get_value("progress", "level_%d" % (index + 1), false)

func is_level_locked(index: int) -> bool:
	return index < 0 or index >= mini(levels.size(), PLAYABLE_LEVEL_LIMIT) or (
		index > 0 and not is_cleared(index - 1))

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

func panel(rect: Rect2, fill: Color, radius: int, border: Color = Color.TRANSPARENT) -> Panel:
	var control := Panel.new()
	control.add_theme_stylebox_override("panel", box(fill, radius, border))
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(control, rect)
	return control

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
	button.add_theme_stylebox_override("hover", box(fill.lightened(0.12), 15, BORDER))
	button.add_theme_stylebox_override("pressed", box(fill.darkened(0.1), 15, BORDER))
	button.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, 15, PLUM))
	if callback.is_valid():
		button.pressed.connect(callback)
	place(button, rect)
	return button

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
	set_process(false)
	if is_instance_valid(level_timer):
		level_timer.stop()
	level_timer = null
	clock_label = null
	if light_tween and light_tween.is_running():
		light_tween.kill()
	lighting.hide()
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
	if full_height:
		page.set_anchor_and_offset(SIDE_TOP, 0.0, 0.0)
		page.set_anchor_and_offset(SIDE_BOTTOM, 1.0, 0.0)

func show_home() -> void:
	new_page(true)
	var title := caption("Afterglow Escapes", Rect2(20, 0, 440, 88), 46, CREAM, true)
	title.add_theme_color_override("font_outline_color", PLUM)
	title.add_theme_constant_override("outline_size", 5)
	anchor_vertically(title, 0.5, -354.0)

	var artwork := panel(Rect2(30, 0, 420, 355), PLUM, 32)
	anchor_vertically(artwork, 0.5, -251.5)
	artwork.pivot_offset = artwork.size / 2.0
	artwork.scale = Vector2.ONE * 0.74
	var illustration := Control.new()
	illustration.mouse_filter = Control.MOUSE_FILTER_IGNORE
	artwork.add_child(illustration)
	illustration.draw.connect(draw_home_art.bind(illustration))

	var play := action("▶  Replay" if is_cleared(level_index) else "▶  Play",
		Rect2(62, 0, 356, 70), start_level, true)
	play.add_theme_font_size_override("font_size", 29)
	anchor_vertically(play, 0.5, 104.0)

	show_navigation("Home")

func show_levels(page_index := -1) -> void:
	new_page(true)
	if page_index < 0:
		page_index = floori(float(level_index) / LEVELS_PER_PAGE)
	var first := page_index * LEVELS_PER_PAGE
	var level_count := mini(PLAYABLE_LEVEL_LIMIT, levels.size())
	var last := mini(first + LEVELS_PER_PAGE, level_count)
	var back := action("←", Rect2(26, 24, 62.1, 59.8), show_home)
	back.tooltip_text = "Home"
	back.add_theme_font_size_override("font_size", 30)
	panel(Rect2(158, 31, 164, 46), Color("#aee8ee"), 23)
	caption("Levels", Rect2(158, 31, 164, 46), 24, PLUM, true)

	var column_count := 3
	var tile_size := Vector2(116, 109)
	var gap := 14.0
	var container := panel(Rect2(30, 106, 420, 604), Color("#fffbf3"), 26, BORDER)
	for index in range(first, last):
		var locked := is_level_locked(index)
		var complete := not locked and is_cleared(index)
		var current := index == level_index and not complete
		var fill := MINT if complete else CORAL if current else LILAC
		var ink := Color.WHITE if current else PLUM
		var slot := index - first
		var position := Vector2(52, 130) + Vector2(slot % column_count, floori(float(slot) / column_count)) * (tile_size + Vector2.ONE * gap)
		var tile := action(str(index + 1), Rect2(position, tile_size), open_level.bind(index),
			false, fill, ink)
		tile.disabled = locked
		var level: Dictionary = levels[index]
		tile.tooltip_text = "%s · %d×%d · %s" % [difficulty(index + 1),
			int(level["width"]), int(level["height"]),
			"Completed" if complete else "Locked" if locked else "Play"]
		tile.add_theme_font_size_override("font_size", 30)
		tile.add_theme_color_override("font_disabled_color", MUTED)
		for state in ["normal", "hover", "pressed", "disabled"]:
			var state_fill := fill
			match state:
				"hover": state_fill = fill.lightened(0.10)
				"pressed": state_fill = fill.darkened(0.10)
				"disabled": state_fill = Color("#e6dfe9")
			var style := box(state_fill, 19, BORDER if locked else fill.darkened(0.12))
			style.content_margin_bottom = 34.0
			style.shadow_color = Color("#43284f26")
			style.shadow_size = 2
			style.shadow_offset = Vector2(0, 3)
			tile.add_theme_stylebox_override(state, style)
		tile.draw.connect(draw_level_status.bind(tile, complete, locked, ink))
	var previous := action("‹", Rect2(64, 642, 59.8, 51.75), show_levels.bind(page_index - 1))
	previous.add_theme_font_size_override("font_size", 23)
	previous.disabled = first == 0
	previous.tooltip_text = "Previous levels"
	caption("%d – %d" % [first + 1, last], Rect2(130, 645, 220, 45), 21, PLUM, true)
	var next := action("›", Rect2(356, 642, 59.8, 51.75), show_levels.bind(page_index + 1))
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

func draw_level_status(tile: Button, complete: bool, locked: bool, ink: Color) -> void:
	var center := Vector2(tile.size.x / 2.0, tile.size.y - 30.0)
	if complete:
		tile.draw_polyline(PackedVector2Array([center + Vector2(-9, 0),
			center + Vector2(-3, 6), center + Vector2(10, -7)]), PLUM, 3.5, true)
	elif locked:
		tile.draw_arc(center + Vector2(0, -3), 5.0, PI, TAU, 16, MUTED, 2.5, true)
		tile.draw_rect(Rect2(center + Vector2(-7, -3), Vector2(14, 11)), MUTED)
		tile.draw_circle(center + Vector2(0, 2), 1.5, Color("#e6dfe9"), true, -1.0, true)
	else:
		tile.draw_colored_polygon(PackedVector2Array([center + Vector2(-5, -8),
			center + Vector2(8, 0), center + Vector2(-5, 8)]), ink)

func show_navigation(current_tab: String) -> void:
	var tray := panel(Rect2(24, 0, 432, 80), Color("#fffbf3"), 27, BORDER)
	anchor_vertically(tray, 1.0, -100.0)

	var tabs := ["Home", "Levels", "Settings"]
	var destinations: Array[Callable] = [show_home, show_levels, show_settings]
	for index in range(tabs.size()):
		var label: String = tabs[index]
		var selected := label == current_tab
		var fill := Color("#aee8ee") if selected else Color.TRANSPARENT
		var tab := action(label, Rect2(32 + index * 140, 0, 136, 68), destinations[index])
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

func draw_navigation_icon(tab: Button, label: String) -> void:
	var center := Vector2(tab.size.x / 2.0, 22.0)
	match label:
		"Home":
			var roof := PackedVector2Array([center + Vector2(-14, 1),
				center + Vector2(0, -12), center + Vector2(14, 1)])
			tab.draw_colored_polygon(roof, PLUM)
			tab.draw_rect(Rect2(center + Vector2(-9, 0), Vector2(7, 10)), PLUM)
			tab.draw_rect(Rect2(center + Vector2(2, 0), Vector2(7, 10)), PLUM)
			tab.draw_rect(Rect2(center + Vector2(-9, -1), Vector2(18, 5)), PLUM)
		"Levels":
			for y in [-10, 2]:
				for x in [-10, 2]:
					tab.draw_rect(Rect2(center + Vector2(x, y), Vector2(8, 8)), PLUM)
		"Settings":
			for tooth in range(8):
				var direction := Vector2.from_angle(TAU * tooth / 8.0)
				tab.draw_line(center + direction * 8.0, center + direction * 13.0, PLUM, 4.0, true)
			tab.draw_arc(center, 8.0, 0.0, TAU, 36, PLUM, 5.0, true)

func open_level(index: int) -> void:
	if is_level_locked(index):
		return
	level_index = index
	start_level()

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
	new_page(true)
	var back := action("←", Rect2(26, 24, 62.1, 59.8), show_home)
	back.tooltip_text = "Home"
	back.add_theme_font_size_override("font_size", 30)
	panel(Rect2(146, 31, 188, 46), Color("#aee8ee"), 23)
	caption("Settings", Rect2(146, 31, 188, 46), 24, PLUM, true)

	var container := panel(Rect2(26, 103, 428, 492), Color("#fffbf3"), 26, BORDER)
	setting_toggle("Music", "music", 121, true)
	setting_toggle("Sound", "sound", 197, true)
	setting_toggle("Vibration", "vibration", 273, false)
	panel(Rect2(44, 346, 392, 1), BORDER, 0)

	var language := panel(Rect2(44, 362, 392, 62), LILAC, 16)
	language.draw.connect(draw_setting_icon.bind(language, "language"))
	caption("Language", Rect2(112, 362, 180, 62), 24, PLUM)
	caption("English", Rect2(315, 362, 105, 62), 18, MUTED, true)
	unavailable_setting("Restore Purchases", "restore", 438, "Purchases are unavailable in this preview")
	unavailable_setting("Remove Ads", "ads", 514, "Afterglow currently has no ads")

	center_panel_contents(container)
	show_navigation("Settings")

func unavailable_setting(label: String, key: String, y: float, message: String) -> void:
	var row := action(label, Rect2(44, y, 392, 62), Callable())
	row.disabled = true
	row.tooltip_text = message
	row.alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_theme_font_size_override("font_size", 22)
	row.add_theme_color_override("font_disabled_color", MUTED)
	var style := box(Color("#eee7ef"), 16)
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
			row.draw_circle(center + Vector2(-5, 7), 4.5, PLUM, true, -1.0, true)
			row.draw_polyline(PackedVector2Array([center + Vector2(-1, 6),
				center + Vector2(-1, -10), center + Vector2(9, -7)]), PLUM, 3.0, true)
		"sound":
			row.draw_colored_polygon(PackedVector2Array([center + Vector2(-11, -4),
				center + Vector2(-6, -4), center + Vector2(0, -9), center + Vector2(0, 9),
				center + Vector2(-6, 4), center + Vector2(-11, 4)]), PLUM)
			row.draw_arc(center, 7.0, -0.85, 0.85, 12, PLUM, 2.0, true)
			row.draw_arc(center, 11.0, -0.9, 0.9, 12, PLUM, 2.0, true)
		"vibration":
			row.draw_rect(Rect2(center - Vector2(6, 10), Vector2(12, 20)), PLUM, false, 2.0)
			row.draw_line(center + Vector2(-11, -4), center + Vector2(-11, 4), PLUM, 2.5, true)
			row.draw_line(center + Vector2(11, -4), center + Vector2(11, 4), PLUM, 2.5, true)
		"language":
			row.draw_arc(center, 10.0, 0.0, TAU, 32, PLUM, 2.0, true)
			row.draw_line(center - Vector2(10, 0), center + Vector2(10, 0), PLUM, 2.0, true)
			row.draw_line(center - Vector2(0, 10), center + Vector2(0, 10), PLUM, 2.0, true)

		"restore":
			row.draw_arc(center, 10.0, -2.5, 1.7, 24, MUTED, 2.7, true)
			row.draw_colored_polygon(PackedVector2Array([center + Vector2(-10, -6),
				center + Vector2(-11, 1), center + Vector2(-4, -3)]), MUTED)
		"ads":
			row.draw_arc(center, 10.0, 0.0, TAU, 32, MUTED, 2.7, true)
			row.draw_line(center + Vector2(-7, 7), center + Vector2(7, -7), MUTED, 2.7, true)

func draw_setting_toggle(toggle: Button) -> void:
	var enabled := toggle.button_pressed
	var fill := Color("#34745f") if enabled else Color("#70556a")
	toggle.draw_style_box(box(fill, 21), Rect2(Vector2.ZERO, toggle.size))
	var knob_x := toggle.size.x - 21.0 if enabled else 21.0
	toggle.draw_circle(Vector2(knob_x, 21.0), 15.0, Color.WHITE, true, -1.0, true)
	toggle.draw_string(interface_font, Vector2(17 if enabled else 50, 26),
		"ON" if enabled else "OFF", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)

func sync_music() -> void:
	if progress.get_value("settings", "music", true):
		if not music_player.playing:
			music_player.play()
	else:
		music_player.stop()

func draw_zoom_icon(button: Button) -> void:
	var center := button.size * 0.5 - Vector2(2, 2)
	button.draw_circle(center, 8.0, PLUM, false, 2.4, true)
	button.draw_line(center + Vector2(6, 6), center + Vector2(12, 12), PLUM, 2.8, true)
	button.draw_line(center - Vector2(4, 0), center + Vector2(4, 0), PLUM, 2.0, true)
	if not board.magnify_enabled:
		button.draw_line(center - Vector2(0, 4), center + Vector2(0, 4), PLUM, 2.0, true)

func start_level() -> void:
	new_page(true)
	atmosphere.set_shader_parameter("restored_light", 0.0)
	lighting.show()
	life = 3
	finished = false
	var back := action("←", Rect2(28, 30, 57.5, 52.9), show_levels)
	back.tooltip_text = "Levels"
	back.add_theme_font_size_override("font_size", 23)
	panel(Rect2(165, 31, 150, 49), CREAM, 22)
	caption("Level %d" % (level_index + 1), Rect2(165, 31, 150, 49), 25, PLUM, true)
	action("↻", Rect2(398, 33, 50, 46), start_level).tooltip_text = "Restart puzzle"
	panel(Rect2(32, 91, 416, 1), BORDER, 0)
	panel(Rect2(32, 101, 130, 44), CREAM, 19)
	hearts = caption("", Rect2(32, 101, 130, 44), 27, CORAL, true)
	hint = action("✦", Rect2(398, 100, 50, 45), show_hint)
	hint.tooltip_text = "Hint"

	board = Board.new()
	board.clip_contents = true
	place(board, Rect2(24, 0, 432, 432))
	page.move_child(board, 0)
	board.configure(levels[level_index])
	layout_board()
	board.path_selected.connect(choose_path)
	if maxi(board.grid_dimensions.x, board.grid_dimensions.y) >= 13:
		var zoom_button := action("", Rect2(331, 100, 50, 46), Callable())
		zoom_button.tooltip_text = "Enable magnify mode"
		zoom_button.draw.connect(draw_zoom_icon.bind(zoom_button))
		zoom_button.pressed.connect(func():
			board.toggle_zoom()
			zoom_button.tooltip_text = "Exit magnify mode" if board.magnify_enabled else "Enable magnify mode"
			zoom_button.queue_redraw()
		)
	if not board.obstacles.is_empty():
		var instruction := "Clear marked arrows to open blocking lines." if not board.line_for_arrow.is_empty() else "Clear marked arrows to break crystals."
		var tip := caption(instruction, Rect2(24, 0, 432, 35), 18, CREAM, true)
		tip.add_theme_color_override("font_outline_color", PLUM)
		tip.add_theme_constant_override("outline_size", 4)
		anchor_vertically(tip, 1.0, -60.0)

	update_hud()
	var seconds := int(levels[level_index]["seconds"])
	if seconds > 0:
		start_clock(seconds)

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
		clock_label.add_theme_color_override("font_color", CORAL if seconds <= 30 else PLUM)

func update_hud() -> void:
	hearts.text = "♥ ".repeat(life) + "♡ ".repeat(3 - life)

func show_hint() -> void:
	if finished:
		return
	var index: int = board.find_hint()
	if index >= 0:
		board.animate_hint(index)

func choose_path(index: int) -> void:
	if finished or not board.can_select(index):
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
	await current.animate_path(index, not valid)
	if finished or not is_instance_valid(current) or current.get_parent() != page:
		return
	if valid:
		if light_tween and light_tween.is_running():
			light_tween.kill()
		var restored := 1.0 - float(board.active.size()) / float(board.paths.size())
		light_tween = board.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		light_tween.tween_property(atmosphere, "shader_parameter/restored_light", restored, 0.6)
	if board.active.is_empty():
		progress.set_value("progress", "level_%d" % (level_index + 1), true)
		progress.save("user://progress.cfg")
		end_level(true)

func end_level(won: bool, loss_message := "Out of lives") -> void:
	finished = true
	if is_instance_valid(level_timer):
		level_timer.stop()
		set_process(false)
	hint.disabled = true
	anchor_vertically(panel(Rect2(44, 0, 392, 178), PEACH, 20, BORDER), 0.5, -89.0)
	var result := caption("Light restored!" if won else loss_message, Rect2(52, 0, 376, 56), 32, PLUM, true)
	anchor_vertically(result, 0.5, -73.0)
	var next_label := "Back to trail" if won else "Try again"
	var next_action := show_home if won else start_level
	if won and level_index + 1 < mini(levels.size(), PLAYABLE_LEVEL_LIMIT):
		next_label = "Level %d  →" % (level_index + 2)
		next_action = open_level.bind(level_index + 1)
	var next := action(next_label, Rect2(94, 0, 292, 57), next_action, true)
	anchor_vertically(next, 0.5, -4.0)
