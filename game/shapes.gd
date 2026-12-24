class_name Shapes
extends RefCounted
## Shared shapes for anything drawn every frame.
##
## Godot's draw_circle, draw_arc, draw_polyline and draw_colored_polygon each
## build a new GPU buffer and cost a draw call of their own on every redraw. On
## the web that is slow enough to miss frames. Runs of rectangles that share a
## texture are drawn in one go, so discs and stars are textured rectangles here.
## Meshes built once still cost a draw call each, but no new buffer.

const TEXTURE_SIZE := 64

static var _disc: ImageTexture
static var _star: ImageTexture
static var _chevrons: Dictionary[Vector3, ArrayMesh] = {}


## A white disc filling its texture. The canvas item drawing it should use the
## LINEAR_WITH_MIPMAPS texture filter.
static func disc() -> ImageTexture:
	if _disc == null:
		_disc = _bake(func(p: Vector2) -> bool: return p.length() <= 1.0)
	return _disc


## A white five-pointed star, points touching the unit circle.
static func star() -> ImageTexture:
	if _star == null:
		var outline := PackedVector2Array()
		for i in 10:
			outline.append(Vector2.from_angle(i * TAU / 10.0) * (1.0 if i % 2 == 0 else 0.45))
		_star = _bake(func(p: Vector2) -> bool: return Geometry2D.is_point_in_polygon(p, outline))
	return _star


## Stands in for draw_circle.
static func draw_disc(on: CanvasItem, at: Vector2, radius: float, color: Color) -> void:
	on.draw_texture_rect(disc(), Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, color)


## A ">" with its point at `tip`, facing `way` (a unit vector). The arms reach
## `back` behind the point and `wing` to each side.
static func draw_chevron(
		on: CanvasItem, tip: Vector2, way: Vector2, back: float, wing: float, width: float, color: Color
) -> void:
	on.draw_mesh(_chevron(back, wing, width), null, Transform2D(way, way.orthogonal(), tip), color)


static func _chevron(back: float, wing: float, width: float) -> ArrayMesh:
	var key := Vector3(back, wing, width)
	if _chevrons.has(key):
		return _chevrons[key]
	var arm := Vector2(-back, wing)
	var edge := Vector2(wing, back).normalized() * width * 0.5
	var point := Vector2(width * 0.5 * arm.length() / wing, 0.0)
	var flip := Vector2(1.0, -1.0)
	var made := mesh(PackedVector2Array([
		point, arm + edge, arm - edge, point, arm - edge, -point,
		point, (arm + edge) * flip, (arm - edge) * flip, point, (arm - edge) * flip, -point,
	]))
	_chevrons[key] = made
	return made


## Triangles, three points each, with a colour per point or plain white.
static func mesh(points: PackedVector2Array, colors := PackedColorArray()) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	if not colors.is_empty():
		arrays[Mesh.ARRAY_COLOR] = colors
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made


## White wherever `inside` says so, over -1 to 1 each way, with smooth edges.
static func _bake(inside: Callable) -> ImageTexture:
	const SAMPLES := 4
	var image := Image.create_empty(TEXTURE_SIZE, TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
	for y in TEXTURE_SIZE:
		for x in TEXTURE_SIZE:
			var hits := 0
			for i in SAMPLES * SAMPLES:
				@warning_ignore("integer_division")
				var sub := (Vector2(i % SAMPLES, i / SAMPLES) + Vector2(0.5, 0.5)) / SAMPLES
				if inside.call((Vector2(x, y) + sub) * 2.0 / TEXTURE_SIZE - Vector2.ONE):
					hits += 1
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, float(hits) / (SAMPLES * SAMPLES)))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
