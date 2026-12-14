extends RefCounted

signal changed

const DARK_BACKGROUND = Color("#191970")
const LIGHT_BACKGROUND = Color("#ADD8E6")
const GRADIENT_STOPS = [0.0, 0.5, 0.8, 1.0]
const DARK_GRADIENT = [Color("#60A5FA"), Color("#93C5FD"), Color("#DBEAFE"), Color.WHITE]
const LIGHT_GRADIENT = [Color("#6B7280"), Color("#9CA3AF"), Color("#D1D5DB"), Color.WHITE]
const DARK_ACCENTS = [Color("#FFD166"), Color("#FF8A80"), Color("#80EDB5"),
	Color("#67E8F9"), Color("#C4B5FD"), Color("#FFB38A")]
const LIGHT_ACCENTS = [Color("#B45309"), Color("#B91C1C"), Color("#166534"),
	Color("#1D4ED8"), Color("#6D28D9"), Color("#115E59")]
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
static var light_accent_textures := make_accent_textures(LIGHT_GRADIENT, LIGHT_ACCENTS)
static var dark_escape_trail := make_trail_gradient(Color("#93C5FD"), Color("#DBEAFE"))
static var light_escape_trail := make_trail_gradient(Color("#64748B"), Color.WHITE)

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
	if palette_index >= 0:
		return light_accent_textures[palette_index] if light_background else dark_accent_textures[palette_index]
	if universal_palette and allow_universal:
		return universal_texture
	return light_texture if light_background else dark_texture

func accent_color(palette_index: int) -> Color:
	return LIGHT_ACCENTS[palette_index] if light_background else DARK_ACCENTS[palette_index]

static func load_arrow_assignments(config: ConfigFile, level: int, arrow_count: int) -> PackedInt32Array:
	var assignments := PackedInt32Array()
	assignments.resize(arrow_count)
	assignments.fill(-1)
	if level < 2 or level > 10 or arrow_count == 0:
		return assignments

	var colored_count := clampi(roundi(arrow_count * COLORED_FRACTION), 1, arrow_count)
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
