extends Control

var target := Rect2()
var ink := Color("#FFD166")
var pulse := 0.0
var animation: Tween

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()

func point_at(rect: Rect2, color: Color) -> void:
	target = rect
	ink = color
	if not visible:
		show()
		animation = create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		animation.tween_method(set_pulse, 0.0, 1.0, 0.8)
		animation.tween_method(set_pulse, 1.0, 0.0, 0.8)
	queue_redraw()

func clear_target() -> void:
	hide()
	if animation:
		animation.kill()
		animation = null
	pulse = 0.0

func set_pulse(value: float) -> void:
	pulse = value
	queue_redraw()

func _draw() -> void:
	draw_rect(target.grow(5.0 + 2.0 * pulse), Color(ink, 0.70 + 0.30 * pulse), false, 2.0)
	var hand_position := Vector2(target.get_center().x, target.end.y + 7.0 + pulse * 4.0)
	# The extended index points up toward the highlighted control or path.
	var hand := PackedVector2Array([Vector2(-2, 10), Vector2(-2, 0), Vector2(2, 0),
		Vector2(2, 9), Vector2(9, 10), Vector2(9, 19), Vector2(5, 24),
		Vector2(-3, 24), Vector2(-9, 15), Vector2(-6, 12)])
	for i in hand.size():
		hand[i] += hand_position
	draw_colored_polygon(hand, ink)
