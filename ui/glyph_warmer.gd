class_name GlyphWarmer
extends PunchText
## Godot rasterises each letter the first time it is drawn at a size, which on
## the web is a visible hitch when a big callout appears mid-run. This draws the
## in-run letters off screen, one per frame, while the title is up.

const LETTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ!'0123456789+,<>/."
## The sizes of the callouts, hints, notices, popups and streak in hud.gd and
## game.gd. The biggest text has no digits.
const SIZES := {104: "ABCDEFGHIJKLMNOPQRSTUVWXYZ!'", 50: "ABCDEFGHIJKLMNOPQRSTUVWXYZ!<>", 46: LETTERS, 34: LETTERS}

var _queue: Array[Array] = []


func _ready() -> void:
	super()
	position = Vector2(-5000.0, 0.0)
	size = Vector2(400.0, 200.0)
	for size_px: int in SIZES:
		for letter: String in SIZES[size_px]:
			_queue.append([size_px, letter])
	# Built on first use otherwise, which would be the first buoy.
	Shapes.disc()
	Shapes.star()


func _process(_delta: float) -> void:
	if _queue.is_empty():
		queue_free()
		return
	var next: Array = _queue.pop_front()
	if font_size != next[0]:
		font_size = next[0]
	text = next[1]
