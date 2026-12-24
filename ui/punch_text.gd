class_name PunchText
extends Control
## Over-the-top arcade lettering: slanted, extruded, double-outlined, with a
## chrome gradient. Shrinks to fit its own width.

enum Look { GOLD, PINK, CYAN, GREEN, RED, PLAIN }

## Gradient stops: top, just above the horizon, just below it, bottom.
const LOOKS := {
	Look.GOLD: [Color("fffbd0"), Color("ffe600"), Color("ff7a00"), Color("ffd23c")],
	Look.PINK: [Color("ffe3f4"), Color("ff7ac4"), Color("e0107a"), Color("ff8ad0")],
	Look.CYAN: [Color("f0ffff"), Color("5ff2ff"), Color("0077e0"), Color("5fe0ff")],
	Look.GREEN: [Color("f4ffe0"), Color("a8ff3c"), Color("12b04a"), Color("8cff6a")],
	Look.RED: [Color("fff0d0"), Color("ff8a5c"), Color("e01030"), Color("ff6a4a")],
	Look.PLAIN: [Color("ffffff"), Color("ffffff"), Color("dfe8ff"), Color("ffffff")],
}

@export var text := "":
	set(value):
		if text != value:
			text = value
			queue_redraw()
@export var font_size := 64:
	set(value):
		font_size = value
		_apply_look()
@export var look := Look.GOLD:
	set(value):
		look = value
		_apply_look()
## 0 left, 0.5 centre, 1 right.
@export var align := 0.5
@export var extrude := true
@export var extrude_color := Color("5a1fd1")

var _tween: Tween


static func make(new_text: String, size_px: int, new_look: Look, alignment := 0.5) -> PunchText:
	var made := PunchText.new()
	made.text = new_text
	made.font_size = size_px
	made.look = new_look
	made.align = alignment
	return made


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader_material := ShaderMaterial.new()
	shader_material.shader = preload("res://ui/punch_text.gdshader")
	material = shader_material
	_apply_look()


func _ready() -> void:
	resized.connect(_on_resized)
	_on_resized()


func set_shine(amount: float) -> void:
	(material as ShaderMaterial).set_shader_parameter("shine", amount)


## Slams in from oversized. With a hold time it then flies off and hides.
func punch(from_scale := 2.2, hold := -1.0) -> void:
	if _tween:
		_tween.kill()
	show()
	modulate.a = 1.0
	scale = Vector2.ONE * from_scale
	_tween = create_tween()
	_tween.tween_property(self, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if hold >= 0.0:
		_tween.tween_interval(hold)
		_tween.tween_property(self, "scale", Vector2(1.5, 0.1), 0.14).set_ease(Tween.EASE_IN)
		_tween.parallel().tween_property(self, "modulate:a", 0.0, 0.14)
		_tween.tween_callback(hide)


func _on_resized() -> void:
	pivot_offset = size * 0.5
	queue_redraw()


func _apply_look() -> void:
	var shader_material := material as ShaderMaterial
	if shader_material == null:
		return
	var stops: Array = LOOKS[look]
	for i in 4:
		shader_material.set_shader_parameter(["top", "above", "below", "bottom"][i], stops[i])
	shader_material.set_shader_parameter("cap_height", font_size * 0.74)
	queue_redraw()


func _draw() -> void:
	if text.is_empty():
		return
	var font := ArcadeFont.shared()
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var margin := font_size * 0.2
	var fit := minf(1.0, (size.x - margin) / width) if size.x > margin else 1.0
	var free := size.x - (width + margin) * fit
	# The string is drawn around y = 0, which is what the gradient measures from.
	draw_set_transform(Vector2(free * align + margin * 0.5 * fit, size.y * 0.5), 0.0, Vector2.ONE * fit)
	var at := Vector2(0.0, font_size * 0.36)
	var ink := int(font_size * 0.34)
	if extrude:
		var depth := font_size * 0.12
		for i in 4:
			var offset := Vector2(0.7, 1.0) * depth * (4 - i) / 4.0
			_outline(font, at + offset, ink, extrude_color.darkened(0.5) if i == 0 else extrude_color)
	_outline(font, at, ink, Arcade.INK)
	_outline(font, at, int(font_size * 0.12), Color(0.9, 0.95, 1.0))
	# Pure white marks the fill for the shader.
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.WHITE)


func _outline(font: Font, at: Vector2, width: int, color: Color) -> void:
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, width, color)
