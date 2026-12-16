extends TextureRect

const SHEET := preload("res://assets/images/pinch_gesture.png")
const FRAME_SIZE := Vector2(88, 88)
const FRAME_SEQUENCE := [0, 1, 2, 3, 4, 3, 2, 1]
const FRAME_DURATIONS := [0.31, 0.12, 0.12, 0.12, 0.27, 0.12, 0.12, 0.12]

var frame_texture := AtlasTexture.new()
var demonstration: Tween

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame_texture.atlas = SHEET
	frame_texture.filter_clip = true
	texture = frame_texture

func start(zooming_in: bool) -> void:
	stop()
	show()
	var first_frame := 4 if zooming_in else 0
	set_frame(first_frame)
	demonstration = create_tween().set_loops()
	for index in range(FRAME_SEQUENCE.size()):
		var frame: int = abs(first_frame - FRAME_SEQUENCE[index])
		demonstration.tween_callback(set_frame.bind(frame))
		demonstration.tween_interval(FRAME_DURATIONS[index])

func stop() -> void:
	if demonstration:
		demonstration.kill()
	hide()

func set_frame(frame: int) -> void:
	frame_texture.region = Rect2(Vector2(FRAME_SIZE.x * frame, 0), FRAME_SIZE)
