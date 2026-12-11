extends Control

var rank := 0
var art: Texture2D
var pulse := 0.0
var flash := 0.0
const AURAS = [Color("#a65ce8"), Color("#8b66ef"), Color("#f27c9b")]

func _process(delta: float) -> void:
	pulse += delta
	flash = move_toward(flash, 0.0, delta * 4.0)
	queue_redraw()

func _draw() -> void:
	var center := size / 2.0 + Vector2(0, sin(pulse * 2.7) * 4.0)
	var aura: Color = AURAS[rank]
	var orbit := PackedVector2Array()
	for i in range(65):
		var angle := TAU * i / 64.0
		orbit.append(center + Vector2(94.0 * cos(angle), 32.0 * sin(angle)).rotated(-0.35))
	draw_polyline(orbit, Color(aura, 0.25), 8, true)
	draw_polyline(orbit, Color(aura, 0.65), 2, true)
	if art:
		var art_size := art.get_size()
		art_size *= minf(size.x / art_size.x, size.y / art_size.y)
		draw_texture_rect(art, Rect2(center - art_size / 2.0, art_size), false,
			Color.WHITE.lerp(Color("#ffbada"), flash * 0.6))
		return
	draw_set_transform(center, 0.0, Vector2.ONE * 1.32)
	center = Vector2.ZERO
	var radius := 27.0 + rank * 4.0
	for i in range(4, 0, -1):
		draw_circle(center, radius + 5.0 * i, Color(aura, 0.08), true, -1, true)
	var body := Color("#422557").lerp(Color("#fff3df"), flash)
	if rank == 0:
		draw_circle(center, radius, body, true, -1, true)
	else:
		var crest := PackedVector2Array([center + Vector2(-radius, -6),
			center + Vector2(-radius - 13, -30 if rank == 2 else -10),
			center + Vector2(-12, -19), center + Vector2(0, -radius),
			center + Vector2(12, -19), center + Vector2(radius + 13, -30 if rank == 2 else -10),
			center + Vector2(radius, -6), center + Vector2(radius * 0.65, 16),
			center + Vector2(0, radius), center + Vector2(-radius * 0.65, 16)])
		draw_colored_polygon(crest, body)
		draw_polyline(crest + PackedVector2Array([crest[0]]), aura, 2, true)
	for side in [-1, 1]:
		var eye := center + Vector2(side * 10, -4)
		draw_circle(eye, 6, Color(aura, 0.35), true, -1, true)
		draw_circle(eye, 3, Color("#ffde9d"), true, -1, true)
	if rank == 2:
		draw_arc(center, 43, 0, TAU, 48, Color("#ffcc83"), 1.5, true)
