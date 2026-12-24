class_name Arcade
extends RefCounted
## The shared 90s look: colours, the slanted font and the chunky buttons.

const PINK := Color("ff2d95")
const YELLOW := Color("ffe600")
const CYAN := Color("00e5ff")
const PURPLE := Color("5a1fd1")
const ORANGE := Color("ff7a00")
const GREEN := Color("22e06a")
const RED := Color("ff2a3d")
const INK := Color("1a0a3c")

static var _font: FontVariation


## Godot's built-in font, fattened and slanted. It ships inside every export,
## which matters on the web where there are no system fonts to fall back on.
static func font() -> FontVariation:
	if _font == null:
		_font = FontVariation.new()
		_font.base_font = ThemeDB.fallback_font
		_font.variation_embolden = 1.1
		_font.variation_transform = Transform2D(Vector2(1.0, 0.0), Vector2(0.22, 1.0), Vector2.ZERO)
	return _font


static func panel(fill: Color, border: Color, slant := 0.0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(6)
	box.skew = Vector2(slant, 0.0)
	box.shadow_color = INK
	box.shadow_size = 1
	box.shadow_offset = Vector2(8.0, 8.0)
	box.set_content_margin_all(12.0)
	return box


static func button(text: String, size: int, fill: Color, on_press: Callable) -> Button:
	var made := Button.new()
	made.text = text
	made.focus_mode = Control.FOCUS_NONE
	made.add_theme_font_override("font", font())
	made.add_theme_font_size_override("font_size", size)
	made.add_theme_color_override("font_outline_color", INK)
	made.add_theme_constant_override("outline_size", int(size * 0.35))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		made.add_theme_color_override(state, Color.WHITE)
	made.add_theme_stylebox_override("normal", panel(fill, Color.WHITE, 0.18))
	made.add_theme_stylebox_override("hover", panel(fill.lightened(0.2), YELLOW, 0.18))
	var pressed := panel(fill.darkened(0.25), YELLOW, 0.18)
	pressed.shadow_offset = Vector2(2.0, 2.0)
	made.add_theme_stylebox_override("pressed", pressed)
	made.pressed.connect(func() -> void:
		Sfx.play(&"click")
		on_press.call())
	return made


## Pins a control inside its parent: the anchor point it hangs from (0 to 1
## across and down), then its box relative to that point.
static func place(control: Control, anchor: Vector2, box: Rect2) -> void:
	control.anchor_left = anchor.x
	control.anchor_right = anchor.x
	control.anchor_top = anchor.y
	control.anchor_bottom = anchor.y
	control.offset_left = box.position.x
	control.offset_top = box.position.y
	control.offset_right = box.end.x
	control.offset_bottom = box.end.y


static func fill_parent(control: Control) -> void:
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


static func mph(kmh: float) -> int:
	return roundi(kmh * 0.621371)
