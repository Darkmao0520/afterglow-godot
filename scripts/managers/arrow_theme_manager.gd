extends RefCounted

signal changed

const DARK_BACKGROUND = Color("#191970")
const LIGHT_BACKGROUND = Color("#ADD8E6")
const DARK_PALETTE = [Color("#FFD166"), Color("#FF8A80"), Color("#80EDB5"),
	Color("#67E8F9"), Color("#C4B5FD"), Color("#FFB38A")]
const LIGHT_PALETTE = [Color("#B45309"), Color("#B91C1C"), Color("#166534"),
	Color("#1D4ED8"), Color("#6D28D9"), Color("#115E59")]
const UNIVERSAL_PALETTE = [Color("#FFB347"), Color("#FF6B6B"), Color("#2DD4BF"), Color("#A78BFA")]
const DARK_OUTLINE = Color("#F8FAFC")
const LIGHT_OUTLINE = Color("#191970")
const OUTLINE_WIDTH := 2.4
const GLOW_OPACITY := 0.18
const BLOCKED_DURATION := 0.28
const HINT_DURATION := 1.35
const ESCAPE_FADE_START := 0.6

var light_background := false
var universal_palette := false
var visual_effects := true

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

func arrow_color(identity: int) -> Color:
	var palette := LIGHT_PALETTE if light_background else DARK_PALETTE
	if universal_palette:
		palette = UNIVERSAL_PALETTE
	return palette[posmod(identity, palette.size())]

func outline_color() -> Color:
	return LIGHT_OUTLINE if light_background else DARK_OUTLINE
