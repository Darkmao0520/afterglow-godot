extends Control

const Puzzles = preload("res://demo/puzzles.gd")
const BattleBoard = preload("res://demo/battle_board.gd")
const Enemy = preload("res://demo/enemy.gd")
const FONT = preload("res://fonts/Nunito.ttf")
const GOLD = Color("#ffdfa6")
const CREAM = Color("#fff3df")
const INK = Color("#2c1947")
const RARITY_MULTIPLIERS = [1.0, 1.25, 1.5, 2.0, 3.0, 5.0]
const RARITY_COLORS = [Color("#fff8ef"), Color("#93edab"), Color("#88ceff"),
	Color("#d6a0ff"), Color("#ffd36e"), Color("#ff797e")]
const ATTACK_NAMES = ["Safe", "Charged", "Divine Gamble"]
const ATTACK_COLORS = [GOLD, Color("#a3dfff"), Color("#ff958a")]
const ATTACK_MULTIPLIERS = [1, 2, 4]
const ENERGY_COST = [1, 2, 3]
const COMBO_THRESHOLDS = [50, 30, 20, 10, 5]
const COMBO_MULTIPLIERS = [2.5, 2.0, 1.8, 1.5, 1.2]
const SAVE_PATH = "user://battle-demo.cfg"

var save := ConfigFile.new()
var page: Control
var battle_index := 0
var board: BattleBoard
var enemy: Enemy
var hp_bar: ProgressBar
var hp_label: Label
var energy_label: Label
var combo_label: Label
var time_label: Label
var status_label: Label
var actions: Array[Button] = []
var finish_button: Button
var pause_button: Button
var music: AudioStreamPlayer
var sound: AudioStreamPlayer
var enemy_hp := 0
var max_hp := 0
var energy := 3
var mode := 0
var uses := [0, 2, 1]
var combo := 0
var best_combo := 0
var total_damage := 0
var escapes := 0
var blocked := 0
var bonus := 0
var successful_modes := {}
var remaining := 0.0
var busy := false
var victory := false
var paused := false
var playing := false

func _ready() -> void:
	theme = Theme.new()
	theme.default_font = FONT
	var sky := TextureRect.new()
	sky.texture = preload("res://assets/images/background.png")
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	sky.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(sky)
	sky.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	save.load(SAVE_PATH)
	music = AudioStreamPlayer.new()
	var track = preload("res://audio/afterglow.ogg").duplicate()
	track.loop = true
	music.stream = track
	music.volume_db = -17
	add_child(music)
	sound = AudioStreamPlayer.new()
	sound.stream = preload("res://audio/arrow.wav")
	sound.volume_db = -10
	add_child(sound)
	if save.get_value("settings", "music", true):
		music.play()
	show_menu()

func new_page() -> void:
	playing = false
	paused = false
	if is_instance_valid(page):
		remove_child(page)
		page.queue_free()
	page = Control.new()
	add_child(page)
	page.set_anchors_and_offsets_preset(PRESET_CENTER)
	page.offset_left = -240
	page.offset_right = 240
	page.offset_top = -420
	page.offset_bottom = 420

func place(control: Control, rect: Rect2) -> void:
	page.add_child(control)
	control.position = rect.position
	control.size = rect.size

func write_label(message: String, rect: Rect2, font_size: int, color := CREAM) -> Label:
	var label := Label.new()
	label.text = message
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", INK)
	label.add_theme_constant_override("outline_size", 5)
	place(label, rect)
	return label

func rounded(fill: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(14)
	return style

func button(message: String, rect: Rect2, callback: Callable, font_size := 20) -> Button:
	var item := Button.new()
	item.text = message
	item.add_theme_font_size_override("font_size", font_size)
	item.add_theme_color_override("font_color", INK)
	item.add_theme_color_override("font_hover_color", INK)
	item.add_theme_color_override("font_pressed_color", INK)
	item.add_theme_stylebox_override("normal", rounded(CREAM))
	item.add_theme_stylebox_override("hover", rounded(GOLD))
	item.add_theme_stylebox_override("pressed", rounded(Color("#ffc88d")))
	item.add_theme_stylebox_override("disabled", rounded(Color("#524466")))
	if callback.is_valid():
		item.pressed.connect(callback)
	place(item, rect)
	return item

func show_menu() -> void:
	new_page()
	write_label("A STAR'S JOURNEY", Rect2(20, 141, 440, 65), 36, GOLD)
	write_label("BATTLE DEMO", Rect2(30, 204, 420, 48), 25)
	write_label("Escape. Battle. Illuminate.", Rect2(30, 265, 420, 45), 20)
	button("Play Demo", Rect2(104, 358, 272, 56), start_battle.bind(0))
	button("Select Battle", Rect2(104, 427, 272, 56), show_selection)
	button("Settings", Rect2(104, 496, 272, 56), show_settings)
	button("Exit", Rect2(104, 565, 272, 56), get_tree().quit)
	write_label("Stardust  ✦  %d" % int(save.get_value("rewards", "stardust", 0)),
		Rect2(40, 659, 400, 45), 19, GOLD)

func show_selection() -> void:
	new_page()
	write_label("Select Battle", Rect2(28, 125, 424, 58), 34, GOLD)
	for i in range(Puzzles.BATTLES.size()):
		var data: Dictionary = Puzzles.BATTLES[i]
		button("%d  %s\n%s · %d × %d" % [i + 1, data.name, data.type, data.grid, data.grid],
			Rect2(50, 225 + i * 111, 380, 86), start_battle.bind(i), 21)
	button("Back", Rect2(110, 606, 260, 54), show_menu)

func show_settings() -> void:
	new_page()
	write_label("Settings", Rect2(28, 158, 424, 58), 34, GOLD)
	for i in range(2):
		var key: String = ["music", "sound"][i]
		var item := button(key.capitalize(), Rect2(100, 276 + i * 75, 280, 55), Callable())
		item.toggle_mode = true
		item.set_pressed_no_signal(save.get_value("settings", key, true))
		item.text = "%s %s" % [key.capitalize(), "On" if item.button_pressed else "Off"]
		item.toggled.connect(func(enabled: bool):
			save.set_value("settings", key, enabled)
			save.save(SAVE_PATH)
			item.text = "%s %s" % [key.capitalize(), "On" if enabled else "Off"]
			if key == "music":
				if enabled:
					music.play()
				else:
					music.stop())
	button("Back", Rect2(110, 480, 260, 54), show_menu)

func start_battle(index: int) -> void:
	new_page()
	battle_index = index
	var data: Dictionary = Puzzles.BATTLES[index]
	energy = 3
	mode = 0
	uses = [0, 2, 1]
	combo = 0
	best_combo = 0
	total_damage = 0
	escapes = 0
	blocked = 0
	bonus = 0
	successful_modes.clear()
	remaining = data.timer
	busy = false
	victory = false
	actions.clear()
	board = BattleBoard.new()
	board.clip_contents = true
	place(board, Rect2(42, 218, 396, 396))
	board.configure(Puzzles.generate(index))
	var total_base := 0
	for i in range(board.paths.size()):
		var rarity := rarity_for(i)
		var damage := base_damage(board.paths[i], rarity)
		board.damage_values.append(damage)
		board.arrow_colors[i] = RARITY_COLORS[rarity]
		total_base += damage
	max_hp = roundi(total_base * data.factor)
	enemy_hp = max_hp
	board.path_selected.connect(attempt)
	write_label("Battle %d · %s" % [index + 1, data.type], Rect2(25, 13, 332, 43), 24, GOLD)
	pause_button = button("Pause", Rect2(356, 17, 99, 38), toggle_pause, 17)
	energy_label = write_label("", Rect2(21, 58, 175, 35), 19, Color("#ff9ba8"))
	time_label = write_label("", Rect2(318, 58, 134, 35), 19)
	enemy = Enemy.new()
	enemy.rank = index
	enemy.mouse_filter = MOUSE_FILTER_IGNORE
	place(enemy, Rect2(170, 64, 140, 95))
	write_label(data.name, Rect2(34, 154, 412, 29), 22)
	hp_bar = ProgressBar.new()
	hp_bar.show_percentage = false
	hp_bar.max_value = max_hp
	hp_bar.add_theme_stylebox_override("background", rounded(Color("#432553")))
	hp_bar.add_theme_stylebox_override("fill", rounded(Color("#bc61aa")))
	hp_bar.mouse_filter = MOUSE_FILTER_IGNORE
	place(hp_bar, Rect2(93, 185, 294, 22))
	hp_label = write_label("", Rect2(93, 183, 294, 26), 15)
	combo_label = write_label("", Rect2(24, 614, 432, 34), 21, GOLD)
	status_label = write_label("", Rect2(20, 646, 440, 29), 16)
	for i in range(3):
		var item := button("", Rect2(17 + i * 150, 682, 146, 58), select_mode.bind(i), 15)
		item.toggle_mode = true
		actions.append(item)
	var magnify := button("Zoom", Rect2(17, 751, 93, 44), Callable(), 16)
	magnify.pressed.connect(func():
		board.toggle_zoom()
		magnify.text = "Fit" if board.magnify_enabled else "Zoom")
	button("Guiding Light", Rect2(117, 751, 145, 44), show_hint, 16)
	button("Restart", Rect2(269, 751, 93, 44), start_battle.bind(index), 16)
	button("Menu", Rect2(369, 751, 94, 44), show_menu, 16)
	finish_button = button("Finish Level", Rect2(146, 682, 188, 58), finish_victory)
	finish_button.hide()
	playing = true
	update_hud()

func rarity_for(index: int) -> int:
	var roll := (index * 37 + 11) % 100
	if roll < 43: return 0
	if roll < 68: return 1
	if roll < 84: return 2
	if roll < 94: return 3
	if roll < 98: return 4
	return 5

func base_damage(path: Array, rarity: int) -> int:
	var turns := 0
	for i in range(2, path.size()):
		if path[i] - path[i - 1] != path[i - 1] - path[i - 2]:
			turns += 1
	return roundi((5 + 2 * (path.size() - 1) + 3 * turns) * RARITY_MULTIPLIERS[rarity])

func combo_multiplier() -> float:
	for i in range(COMBO_THRESHOLDS.size()):
		if combo >= COMBO_THRESHOLDS[i]:
			return COMBO_MULTIPLIERS[i]
	return 1.0

func select_mode(index: int) -> void:
	if playing and not paused and not busy and not victory and (index == 0 or uses[index] > 0):
		mode = index
	update_hud()

func update_hud() -> void:
	hp_bar.value = enemy_hp
	hp_label.text = "%d / %d HP" % [enemy_hp, max_hp]
	energy_label.text = "%s%s  Energy" % ["♥".repeat(energy), "♡".repeat(3 - energy)]
	combo_label.text = "Combo %d  ·  ×%.1f" % [combo, combo_multiplier()]
	actions[0].text = "Safe ×1\nMiss −1 energy"
	actions[1].text = "Charged ×2 · %d left\nMiss −2 energy" % uses[1]
	actions[2].text = "Divine ×4 · %d left\nMiss ends battle" % uses[2]
	for i in range(actions.size()):
		actions[i].set_pressed_no_signal(i == mode)
		actions[i].disabled = busy or paused or (i > 0 and uses[i] == 0)
	pause_button.disabled = busy or victory
	update_clock()

func update_clock() -> void:
	var seconds := ceili(remaining)
	time_label.text = "%d:%02d" % [floori(seconds / 60.0), seconds % 60] if Puzzles.BATTLES[battle_index].timer > 0 else ""

func toggle_pause() -> void:
	if busy or victory:
		return
	paused = not paused
	pause_button.text = "Resume" if paused else "Pause"
	status_label.text = "Paused" if paused else ""
	update_hud()

func _process(delta: float) -> void:
	if not playing or paused or victory or Puzzles.BATTLES[battle_index].timer == 0:
		return
	remaining = maxf(0.0, remaining - delta)
	update_clock()
	if remaining == 0.0 and not busy:
		show_defeat("Time ran out")

func show_hint() -> void:
	if paused or busy or not playing:
		return
	var index := board.find_hint()
	if index >= 0:
		board.animate_hint(index)
		board.focus_hint()

func attempt(index: int) -> void:
	if not playing or paused or busy or not board.can_select(index):
		return
	busy = true
	var battle_page := page
	var attack := mode
	if attack != 0:
		uses[attack] -= 1
		mode = 0
	var success := board.can_exit(index)
	var center := board.size / 2.0
	var head := board.position + center + (board._point(board.paths[index][-1]) - center) * board.zoom + board.pan
	if save.get_value("settings", "sound", true):
		sound.pitch_scale = 1.15 if success else 0.65
		sound.play()
	update_hud()
	await board.animate_path(index, not success)
	if page != battle_page:
		return
	if success:
		if victory:
			bonus += 1
			status_label.text = "Bonus Stardust  +%d" % bonus
		else:
			combo += 1
			best_combo = maxi(best_combo, combo)
			escapes += 1
			successful_modes[attack] = true
			var damage := roundi(board.damage_values[index] * combo_multiplier() * ATTACK_MULTIPLIERS[attack])
			await projectile(head, enemy.position + enemy.size / 2.0, ATTACK_COLORS[attack], attack)
			if page != battle_page:
				return
			total_damage += mini(enemy_hp, damage)
			enemy_hp = maxi(0, enemy_hp - damage)
			enemy.flash = 1.0
			float_damage("−%d" % damage, enemy.position + Vector2(30, 18), ATTACK_COLORS[attack])
			if combo in COMBO_THRESHOLDS:
				status_label.text = "Combo milestone  ×%.1f" % combo_multiplier()
			if enemy_hp == 0:
				begin_victory()
	elif not victory:
		blocked += 1
		combo = 0
		await projectile(enemy.position + enemy.size / 2.0, energy_label.position + energy_label.size / 2.0, Color("#ff809a"), 1)
		if page != battle_page:
			return
		energy = maxi(0, energy - ENERGY_COST[attack])
		shake()
		status_label.text = "Counterattack  −%d Star Energy" % ENERGY_COST[attack]
	busy = false
	update_hud()
	if victory and board.active.is_empty():
		finish_victory()
	elif not victory:
		if energy == 0:
			show_defeat("Out of Star Energy")
		elif Puzzles.BATTLES[battle_index].timer > 0 and remaining == 0:
			show_defeat("Time ran out")
		elif board.active.is_empty():
			show_defeat("No arrows remain")

func projectile(from: Vector2, to: Vector2, tint: Color, strength: int) -> void:
	var bolt := write_label("✦", Rect2(from - Vector2(21, 21), Vector2(42, 42)), 23 + strength * 10, tint)
	var trail := Line2D.new()
	trail.default_color = Color(tint, 0.48)
	trail.width = 3.0 + strength * 3.0
	trail.antialiased = true
	trail.points = PackedVector2Array([from, from])
	page.add_child(trail)
	var tween := page.create_tween()
	tween.tween_method(func(progress: float):
		var center := from.lerp(to, progress)
		bolt.position = center - Vector2(21, 21)
		trail.set_point_position(0, from.lerp(to, maxf(0.0, progress - 0.22)))
		trail.set_point_position(1, center), 0.0, 1.0, 0.16 + strength * 0.04)
	await tween.finished
	bolt.queue_free()
	trail.queue_free()

func float_damage(message: String, where: Vector2, color: Color) -> void:
	var label := write_label(message, Rect2(where, Vector2(100, 42)), 29, color)
	var tween := label.create_tween().set_parallel()
	tween.tween_property(label, "position:y", where.y - 55, 0.65)
	tween.tween_property(label, "modulate:a", 0.0, 0.65)
	tween.chain().tween_callback(label.queue_free)

func shake() -> void:
	var start := page.position.x
	var tween := page.create_tween()
	for offset in [7.0, -6.0, 4.0, 0.0]:
		tween.tween_property(page, "position:x", start + offset, 0.045)

func begin_victory() -> void:
	victory = true
	for item in actions:
		item.hide()
	finish_button.show()
	status_label.text = "Enemy defeated · Collect bonus light"
	for index in board.active:
		board.arrow_colors[index] = GOLD
	board.queue_redraw()
	var light := ColorRect.new()
	light.color = Color("#ffd99b")
	light.modulate.a = 0.0
	light.mouse_filter = MOUSE_FILTER_IGNORE
	place(light, Rect2(-240, -420, 960, 1680))
	page.move_child(light, 0)
	var tween := page.create_tween().set_parallel()
	tween.tween_property(light, "modulate:a", 0.27, 0.7)
	tween.tween_property(enemy, "modulate:a", 0.0, 0.64)
	tween.tween_property(enemy, "scale", Vector2.ONE * 1.35, 0.64)

func finish_victory() -> void:
	if not playing or not victory or busy:
		return
	var data: Dictionary = Puzzles.BATTLES[battle_index]
	var multiplier := 1.0
	if blocked == 0: multiplier += 0.25
	if successful_modes.has(1): multiplier += 0.15
	if successful_modes.has(2): multiplier += 0.50
	var reward := roundi(data.reward * multiplier) + bonus
	save.set_value("rewards", "stardust", int(save.get_value("rewards", "stardust", 0)) + reward)
	save.save(SAVE_PATH)
	new_page()
	write_label("Battle Won", Rect2(20, 103, 440, 63), 38, GOLD)
	write_label("%s defeated" % data.name, Rect2(25, 172, 430, 45), 24)
	write_label("Damage dealt  %d\nHighest combo  %d\nSuccessful escapes  %d\nBlocked attempts  %d\nStar Energy  %d / 3\nStardust earned  %d" %
		[total_damage, best_combo, escapes + bonus, blocked, energy, reward], Rect2(35, 231, 410, 232), 22)
	if battle_index == 2:
		write_label("Every path leaves a light behind.\nYour journey has only just begun.", Rect2(35, 479, 410, 82), 20, GOLD)
	else:
		button("Next Battle", Rect2(91, 492, 298, 56), start_battle.bind(battle_index + 1))
	button("Select Battle", Rect2(91, 580, 298, 54), show_selection)
	button("Main Menu", Rect2(91, 649, 298, 54), show_menu)

func show_defeat(reason: String) -> void:
	new_page()
	write_label("Battle Lost", Rect2(20, 196, 440, 65), 38, GOLD)
	write_label(reason, Rect2(35, 274, 410, 48), 24)
	button("Retry", Rect2(105, 373, 270, 56), start_battle.bind(battle_index))
	button("Select Battle", Rect2(105, 447, 270, 56), show_selection)
