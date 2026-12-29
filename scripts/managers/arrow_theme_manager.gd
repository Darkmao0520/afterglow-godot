extends RefCounted

signal changed

const DARK_BACKGROUND = Color("#191970")
const LIGHT_BACKGROUND = Color("#ADD8E6")
const GRADIENT_STOPS = [0.0, 0.5, 0.8, 1.0]
const DARK_GRADIENT = [Color("#60A5FA"), Color("#93C5FD"), Color("#DBEAFE"), Color.WHITE]
const LIGHT_HEAD = Color("#1F2937")
const LIGHT_GRADIENT = [Color.WHITE, Color("#9CA3AF"), Color("#4B5563"), LIGHT_HEAD]
const DARK_ACCENTS = [Color("#FFD166"), Color("#FF8A80"), Color("#80EDB5"),
	Color("#67E8F9"), Color("#C4B5FD"), Color("#FFB38A")]
const COLORED_FRACTION := 0.20
const ACCENT_BLEND := 0.50
const COSMETIC_SEED := 820143
const UNIVERSAL_GRADIENT = [Color("#FFB347"), Color("#2DD4BF"), Color("#A78BFA"), Color.WHITE]
const DARK_OUTLINE = Color("#F8FAFC")
const LIGHT_OUTLINE = Color("#374151")
const DARK_GRID = Color("#FFFFFF", 0.20)
const LIGHT_GRID = Color("#64748B", 0.35)
const OUTLINE_WIDTH := 2.4
const DARK_GLOW = Color("#93C5FD", 0.15)
const LIGHT_HIGHLIGHT = Color("#64748B", 0.60)
const LIGHT_SELECTED = Color("#D1D5DB")
const BLOCKED_DURATION := 0.28
const HINT_DURATION := 1.35
const ESCAPE_FADE_START := 0.6

var light_background := false
var universal_palette := false
var visual_effects := true

static var dark_texture := make_gradient_texture(DARK_GRADIENT)
static var light_texture := make_gradient_texture(LIGHT_GRADIENT)
static var universal_texture := make_gradient_texture(UNIVERSAL_GRADIENT)
static var dark_accent_textures := make_accent_textures(DARK_GRADIENT, DARK_ACCENTS)
static var dark_escape_trail := make_trail_gradient(Color("#93C5FD"), Color("#DBEAFE"))
static var light_escape_trail := make_trail_gradient(Color("#64748B"), Color("#374151"))

func restore(config: ConfigFile) -> void:
	light_background = config.get_value("settings", "light_background", false)
	universal_palette = config.get_value("settings", "universal_arrow_palette", false)
	visual_effects = config.get_value("settings", "arrow_visual_effects", true)
	changed.emit()

func save(config: ConfigFile) -> void:
	config.set_value("settings", "light_background", light_background)
	config.set_value("settings", "universal_arrow_palette", universal_palette)
	config.set_value("settings", "arrow_visual_effects", visual_effects)
	config.save("user://progress.cfg")
	changed.emit()

func background_color() -> Color:
	return LIGHT_BACKGROUND if light_background else DARK_BACKGROUND

func primary_text() -> Color:
	return DARK_BACKGROUND if light_background else Color.WHITE

func secondary_text() -> Color:
	return Color("#344B68") if light_background else LIGHT_BACKGROUND

func gradient_texture(palette_index := -1, allow_universal := true) -> GradientTexture2D:
	if light_background:
		return light_texture
	if palette_index >= 0:
		return dark_accent_textures[palette_index]
	if universal_palette and allow_universal:
		return universal_texture
	return dark_texture

func arrowhead_color(palette_index: int, default_color: Color) -> Color:
	if light_background:
		return LIGHT_HEAD
	return default_color if palette_index < 0 else DARK_ACCENTS[palette_index]

static func load_arrow_assignments(config: ConfigFile, level: int, arrow_count: int) -> PackedInt32Array:
	var assignments := PackedInt32Array()
	assignments.resize(arrow_count)
	assignments.fill(-1)
	var level_based_palette := level in [22, 24, 25, 26, 27, 28, 29, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 58, 59, 60, 61, 62, 63, 64, 65, 66, 67, 68, 69, 70, 71, 72, 73, 74, 75, 76, 77, 78, 79, 80, 81, 82, 83, 84, 85, 86, 87, 88, 89, 90, 91, 92, 93, 94, 95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105, 106, 107, 108, 109, 110, 111, 112, 113, 114, 115, 116, 117, 118, 119, 120, 121, 122]
	if arrow_count == 0 or ((level < 2 or level > 10) and level not in [123, 124, 125, 126, 127, 128, 129, 130, 131, 132, 133, 134, 135, 136, 137, 138, 139, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 150, 151, 152, 153, 154, 155, 156, 157, 158, 159, 160, 161, 162, 163, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 182, 183, 184, 185, 186, 187, 188, 189, 190, 191, 192, 193, 194, 195, 196, 197, 198, 199, 200] and not level_based_palette):
		return assignments

	var colored_count := mini(level - 1, arrow_count) if level_based_palette else clampi(roundi(arrow_count * COLORED_FRACTION), 1, arrow_count)
	var key := "level_%d" % level
	var saved = config.get_value("arrow_cosmetics", key, PackedInt32Array())
	if saved is PackedInt32Array and saved.size() == arrow_count:
		var valid_count := 0
		var valid_indices := true
		for index in saved:
			if index < -1 or index >= DARK_ACCENTS.size():
				valid_indices = false
				break
			if index >= 0:
				valid_count += 1
		if valid_indices and valid_count == colored_count:
			return saved

	var rng := RandomNumberGenerator.new()
	rng.seed = COSMETIC_SEED + level
	var ids := PackedInt32Array(range(arrow_count))
	# A partial shuffle samples unique IDs without reading the paths.
	for i in range(colored_count):
		var chosen := rng.randi_range(i, arrow_count - 1)
		var arrow_id := ids[chosen]
		ids[chosen] = ids[i]
		ids[i] = arrow_id
		assignments[arrow_id] = rng.randi_range(0, DARK_ACCENTS.size() - 1)
	config.set_value("arrow_cosmetics", key, assignments)
	config.save("user://progress.cfg")
	return assignments

static func make_accent_textures(stops: Array, palette: Array) -> Array[GradientTexture2D]:
	var textures: Array[GradientTexture2D] = []
	for accent: Color in palette:
		var blend: Color = stops[2].lerp(accent, ACCENT_BLEND)
		textures.append(make_gradient_texture([stops[0], stops[1], blend, accent]))
	return textures

static func make_gradient_texture(colors: Array) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array(GRADIENT_STOPS)
	gradient.colors = PackedColorArray(colors)
	var texture := GradientTexture2D.new()
	texture.width = 512
	texture.height = 1
	texture.gradient = gradient
	return texture

func outline_color() -> Color:
	return LIGHT_OUTLINE if light_background else DARK_OUTLINE

func escape_trail_gradient() -> Gradient:
	return light_escape_trail if light_background else dark_escape_trail

static func make_trail_gradient(tail: Color, tip: Color) -> Gradient:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	gradient.colors = PackedColorArray([Color(tail, 0.0), Color(tail, 0.28), Color(tip, 0.64)])
	return gradient

func grid_color() -> Color:
	return LIGHT_GRID if light_background else DARK_GRID
