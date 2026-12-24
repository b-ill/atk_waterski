class_name Effects
extends Node2D
## Star bursts and shock rings on the water, in metres like the ride.

class Star:
	var pos: Vector2
	var vel: Vector2
	var age := 0.0
	var life := 0.7
	var spin := 0.0
	var size := 0.5
	var color := Color.WHITE

class Ring:
	var pos: Vector2
	var age := 0.0
	var reach := 4.0
	var color := Color.WHITE

const COLORS: Array[Color] = [Arcade.YELLOW, Arcade.PINK, Arcade.CYAN, Color.WHITE, Arcade.ORANGE]

var _star_shape := PackedVector2Array()
var _stars: Array[Star] = []
var _rings: Array[Ring] = []


func _init() -> void:
	for i in 10:
		_star_shape.append(Vector2.from_angle(i * TAU / 10.0) * (1.0 if i % 2 == 0 else 0.45))


## `carry` is a share of the boat's velocity, so bursts stay on screen a while.
func burst(at: Vector2, count: int, force: float, carry := Vector2.ZERO) -> void:
	for i in count:
		var star := Star.new()
		star.pos = at
		star.vel = Vector2.from_angle(randf() * TAU) * force * randf_range(0.3, 1.0) + carry
		star.life = randf_range(0.45, 0.95)
		star.spin = randf_range(-9.0, 9.0)
		star.size = randf_range(0.35, 0.85)
		star.color = COLORS.pick_random()
		_stars.append(star)


func ring(at: Vector2, reach: float, color: Color) -> void:
	var made := Ring.new()
	made.pos = at
	made.reach = reach
	made.color = color
	_rings.append(made)


## White droplets for the wipeout.
func splash(at: Vector2) -> void:
	for i in 70:
		var star := Star.new()
		star.pos = at
		star.vel = Vector2.from_angle(randf() * TAU) * randf_range(1.0, 11.0)
		star.life = randf_range(0.5, 1.3)
		star.size = randf_range(0.2, 0.7)
		star.color = [Color.WHITE, Color("9ff4ff")].pick_random()
		_stars.append(star)
	ring(at, 6.0, Color.WHITE)
	ring(at, 3.5, Arcade.CYAN)


func clear() -> void:
	_stars.clear()
	_rings.clear()


func _process(delta: float) -> void:
	for star in _stars:
		star.age += delta
		star.pos += star.vel * delta
		star.vel *= exp(-2.2 * delta)
	for one in _rings:
		one.age += delta
	_stars = _stars.filter(func(star: Star) -> bool: return star.age < star.life)
	_rings = _rings.filter(func(one: Ring) -> bool: return one.age < 0.6)
	queue_redraw()


func _draw() -> void:
	for one in _rings:
		var t := one.age / 0.6
		draw_arc(one.pos, one.reach * (1.0 - pow(1.0 - t, 3.0)) + 0.1, 0.0, TAU, 40,
				Color(one.color, 1.0 - t), lerpf(0.9, 0.1, t))
	for star in _stars:
		var left := 1.0 - star.age / star.life
		# One unit-sized shape, moved into place: far from the origin, tiny
		# polygons lose too much precision to triangulate.
		draw_set_transform(star.pos, star.age * star.spin, Vector2.ONE * star.size * minf(left * 2.0, 1.0))
		draw_colored_polygon(_star_shape, star.color)
	draw_set_transform(Vector2.ZERO)
