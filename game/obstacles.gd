class_name Obstacles
extends Node2D
## Swimmers and sharks in the slalom lane. They only ever appear at spots that
## tools/find_obstacle_spots.gd has proved can be skied round at the current
## boat speed while still rounding both buoys either side.

signal hit(kind: Kind, at: Vector2)
signal dodged(kind: Kind, at: Vector2)

enum Kind { SWIMMER, SHARK }

## Closest the skier may pass to the middle of one, in metres.
const HIT_RADIUS := 1.2
## How far a shark patrols either side of its spot. The spot finder allows for it.
const PATROL := 1.0
## Passing this close without touching earns the dodge bonus.
const DODGE_RADIUS := 4.0
const INK := Color("1a0a3c")

class Obstacle:
	var kind: Kind
	var home: Vector2
	var pos: Vector2
	var phase := 0.0
	var nearest := INF
	var done := false
	var sunk := 0.0  ## Seconds since it was hit.

var active: Array[Obstacle] = []
var _time := 0.0


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func clear() -> void:
	active.clear()


## Puts one between buoys `gap` and `gap` + 1. Does nothing if no spot at this
## speed and rope length is fair.
func add(course: Course, gap: int, mph: int, rope: float) -> void:
	var spots: Array = ObstacleSpots.SPOTS.get(ObstacleSpots.key(mph, rope), [])
	if spots.is_empty():
		return
	active = active.filter(func(old: Obstacle) -> bool: return not old.done)
	var spot: Vector2 = spots.pick_random()
	var made := Obstacle.new()
	made.kind = Kind.SHARK if randf() < 0.5 else Kind.SWIMMER
	made.home = world_position(course, gap, spot)
	made.pos = made.home
	made.phase = randf() * TAU
	active.append(made)


## Spots are (across, along): metres toward the next buoy's side, and metres
## past the last buoy.
static func world_position(course: Course, gap: int, spot: Vector2) -> Vector2:
	return Vector2(spot.x * course.side_of(gap + 1), -(course.buoy_distance(gap) + spot.y))


## Moves the sharks and judges one tick of the skier's travel.
func check(from: Vector2, to: Vector2) -> void:
	for one in active:
		if one.done:
			continue
		if one.kind == Kind.SHARK:
			one.pos.x = one.home.x + PATROL * sin(_time * 1.8 + one.phase)
		var closest := Geometry2D.get_closest_point_to_segment(one.pos, from, to)
		one.nearest = minf(one.nearest, closest.distance_to(one.pos))
		if one.nearest <= HIT_RADIUS:
			one.done = true
			one.sunk = 0.001
			hit.emit(one.kind, one.pos)
		elif to.y < one.pos.y - DODGE_RADIUS:
			one.done = true
			if one.nearest <= DODGE_RADIUS:
				dodged.emit(one.kind, one.pos)


func _process(delta: float) -> void:
	_time += delta
	for one in active:
		if one.sunk > 0.0:
			one.sunk += delta
	queue_redraw()


func _draw() -> void:
	const MARGIN := 4.0
	var view := (get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()).grow(MARGIN)
	for one in active:
		var alpha := clampf(1.0 - one.sunk / 0.5, 0.0, 1.0)
		if alpha <= 0.0 or not view.has_point(one.pos):
			continue
		# A slow warning ripple, so it reads as a hazard rather than a buoy.
		if not one.done:
			var pulse := fposmod(_time * 0.9, 1.0)
			draw_arc(one.pos, lerpf(1.2, 2.8, pulse), 0.0, TAU, 32, Color(1.0, 0.2, 0.25, 0.9 * (1.0 - pulse)), 0.18)
		if one.kind == Kind.SHARK:
			_draw_shark(one, alpha)
		else:
			_draw_swimmer(one, alpha)
	draw_set_transform(Vector2.ZERO)


## Seen from above, nose the way it is swimming, tail sweeping.
func _draw_shark(one: Obstacle, alpha: float) -> void:
	var swim := cos(_time * 1.8 + one.phase)
	draw_set_transform(one.pos, PI * 0.5 * signf(swim) if absf(swim) > 0.05 else 0.0, Vector2.ONE * 1.15)
	var wag := sin(_time * 9.0) * 0.35
	var body := PackedVector2Array([
		Vector2(0, -1.7), Vector2(0.42, -1.1), Vector2(0.55, -0.3), Vector2(1.25, 0.35), Vector2(0.45, 0.3),
		Vector2(0.2, 1.1), Vector2(0.55 + wag, 1.95), Vector2(wag * 0.7, 1.55), Vector2(-0.55 + wag, 1.95),
		Vector2(-0.2, 1.1), Vector2(-0.45, 0.3), Vector2(-1.25, 0.35), Vector2(-0.55, -0.3), Vector2(-0.42, -1.1),
	])
	draw_colored_polygon(body, Color(0.44, 0.52, 0.62, alpha))
	body.append(body[0])
	draw_polyline(body, Color(INK, alpha), 0.16)
	# Dorsal fin, eyes and a toothy grin.
	draw_colored_polygon(PackedVector2Array([Vector2(0, -0.5), Vector2(0.17, 0.45), Vector2(-0.17, 0.45)]), Color(0.2, 0.25, 0.36, alpha))
	for side: float in [-1.0, 1.0]:
		Shapes.draw_disc(self, Vector2(0.27 * side, -1.0), 0.13, Color(1, 1, 1, alpha))
		Shapes.draw_disc(self, Vector2(0.27 * side, -1.04), 0.07, Color(INK, alpha))
	draw_polyline(PackedVector2Array([Vector2(-0.2, -1.32), Vector2(-0.1, -1.45), Vector2(0, -1.32),
			Vector2(0.1, -1.45), Vector2(0.2, -1.32)]), Color(1, 1, 1, alpha), 0.08)


## Somebody in a rubber ring, waving both arms.
func _draw_swimmer(one: Obstacle, alpha: float) -> void:
	var bob := 1.0 + 0.05 * sin(_time * 3.0 + one.phase)
	draw_set_transform(one.pos, 0.15 * sin(_time * 1.4 + one.phase), Vector2.ONE * bob * 1.1)
	draw_arc(Vector2.ZERO, 0.8, 0.0, TAU, 36, Color(INK, alpha), 0.68)
	draw_arc(Vector2.ZERO, 0.8, 0.0, TAU, 36, Color(1, 1, 1, alpha), 0.44)
	for i in 4:
		draw_arc(Vector2.ZERO, 0.8, i * TAU / 4.0, i * TAU / 4.0 + TAU / 8.0, 10, Color(1.0, 0.18, 0.58, alpha), 0.44)
	var skin := Color(0.93, 0.7, 0.52, alpha)
	for side: float in [-1.0, 1.0]:
		var hand := Vector2(1.15 * side, -0.95 + 0.4 * sin(_time * 10.0 + side))
		draw_line(Vector2(0.3 * side, 0.0), hand, Color(INK, alpha), 0.42)
		draw_line(Vector2(0.3 * side, 0.0), hand, skin, 0.24)
		Shapes.draw_disc(self, hand, 0.17, skin)
	Shapes.draw_disc(self, Vector2.ZERO, 0.5, Color(INK, alpha))
	Shapes.draw_disc(self, Vector2.ZERO, 0.4, skin)
	draw_arc(Vector2.ZERO, 0.22, PI, TAU, 14, Color(0.0, 0.85, 1.0, alpha), 0.4)  # Swim cap.
