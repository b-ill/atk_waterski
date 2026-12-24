class_name ArcadeFont
extends RefCounted
## The game's one typeface: Godot's built-in font, fattened and slanted. It
## ships inside every export, which matters on the web where there are no
## system fonts to fall back on.

static var _font: FontVariation


static func shared() -> FontVariation:
	if _font == null:
		_font = FontVariation.new()
		_font.base_font = ThemeDB.fallback_font
		_font.variation_embolden = 1.1
		_font.variation_transform = Transform2D(Vector2(1.0, 0.0), Vector2(0.22, 1.0), Vector2.ZERO)
	return _font
