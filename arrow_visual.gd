extends Node2D

var head_color := Color.WHITE
var resting_points := PackedVector2Array()
var moving_points := PackedVector2Array()
var path_length := 0.0
const TRAIL_DOT_COUNT := 8

var trail := Node2D.new()
var trail_length := 0.0
var trail_gradient: Gradient

var accent := Line2D.new()
var outline := Line2D.new()
var body := Line2D.new()
var head_outline := Polygon2D.new()
var head_fill := Polygon2D.new()
var marker := Polygon2D.new()
var last_travel := -1.0
var last_heading := Vector2.ZERO

func _ready() -> void:
	trail.hide()
	add_child(trail)
	trail.draw.connect(draw_escape_trail)
	for line in [accent, outline, body]:
		line.joint_mode = Line2D.LINE_JOINT_ROUND
		line.round_precision = 6
		line.antialiased = true
		add_child(line)
	for line in [accent, outline]:
		line.begin_cap_mode = Line2D.LINE_CAP_ROUND
		line.end_cap_mode = Line2D.LINE_CAP_ROUND
	# Caps add to Line2D's UV distance. The outline supplies the rounded silhouette.
	body.texture_mode = Line2D.LINE_TEXTURE_STRETCH
	for polygon in [head_outline, head_fill, marker]:
		polygon.antialiased = true
		add_child(polygon)

func set_geometry(points: PackedVector2Array, stroke: float, border_width: float, head_radius: float,
		marker_radius: float, marker_color: Color, crystal: bool) -> void:
	resting_points = points
	path_length = 0.0
	for i in range(1, points.size()):
		path_length += points[i - 1].distance_to(points[i])
	body.width = stroke
	outline.width = stroke + border_width * 2.0
	accent.width = outline.width + minf(3.0, stroke * 0.55)
	head_outline.polygon = triangle(head_radius + border_width)
	head_fill.polygon = triangle(head_radius)
	marker.visible = marker_radius > 0.0
	if marker.visible:
		marker.color = marker_color
		var vertices := PackedVector2Array()
		var sides := 4 if crystal else 12
		for i in range(sides):
			var angle := -PI / 2.0 + TAU * i / sides
			vertices.append(Vector2.from_angle(angle) * marker_radius)
		marker.polygon = vertices
	last_travel = -1.0

func triangle(radius: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(radius, 0), Vector2(-radius * 0.75, radius),
		Vector2(-radius * 0.75, -radius)])

func set_motion(heading: Vector2, travel: float) -> void:
	if travel == last_travel and heading == last_heading:
		return
	last_travel = travel
	last_heading = heading
	var points := resting_points
	if travel > 0.0:
		update_slither(heading, travel)
		points = moving_points
	accent.points = points
	outline.points = points
	body.points = points
	head_outline.position = points[-1]
	head_outline.rotation = heading.angle()
	head_fill.position = head_outline.position
	head_fill.rotation = head_outline.rotation
	marker.position = points[0]

func update_slither(heading: Vector2, travel: float) -> void:
	# Match the original escape geometry. Only the moving arrow updates its line mesh.
	var remaining := travel
	var head := resting_points[-1] + heading * travel
	for i in range(1, resting_points.size()):
		var segment_length := resting_points[i - 1].distance_to(resting_points[i])
		if remaining < segment_length:
			moving_points.resize(resting_points.size() - i + 2)
			moving_points[0] = resting_points[i - 1].move_toward(resting_points[i], remaining)
			for j in range(i, resting_points.size()):
				moving_points[j - i + 1] = resting_points[j]
			moving_points[-1] = head
			return
		remaining -= segment_length
	moving_points.resize(2)
	moving_points[0] = resting_points[-1] + heading * remaining
	moving_points[1] = head

func update_escape_trail(length: float, gradient: Gradient) -> void:
	if last_travel <= 0.0 or gradient == null:
		clear_escape_trail()
		return
	trail_length = length
	trail_gradient = gradient
	trail.show()
	trail.queue_redraw()

func draw_escape_trail() -> void:
	var step := trail_length / TRAIL_DOT_COUNT
	var nearest := floorf((last_travel - step * 0.5) / step) * step
	var max_radius := clampf(body.width * 0.55, 1.2, 2.4)
	for i in range(TRAIL_DOT_COUNT):
		var distance := nearest - step * i
		if distance < 0.0:
			break
		var strength := clampf(1.0 - (last_travel - distance) / trail_length, 0.0, 1.0)
		var ink := trail_gradient.sample(strength)
		trail.draw_circle(point_along_escape(distance), lerpf(0.5, max_radius, strength),
			ink, true, -1.0, true)

func point_along_escape(distance: float) -> Vector2:
	var remaining := distance
	for i in range(1, resting_points.size()):
		var start := resting_points[i - 1]
		var end := resting_points[i]
		var segment_length := start.distance_to(end)
		if remaining <= segment_length:
			return start.move_toward(end, remaining)
		remaining -= segment_length
	return resting_points[-1] + last_heading * remaining

func clear_escape_trail() -> void:
	trail.hide()
