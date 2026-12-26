class_name Hud
extends Control
## In-run display: score, speed, buoys, big callouts and the slider.

signal pause_pressed

const COLUMN := 720.0  ## Wide screens keep the layout in a centred column.

var score := 0
var buoy_marks: Array[Course.Mark] = []
var slider: LeanSlider
## Where on the screen's width an obstacle is about to come into view.
var warnings: PackedFloat32Array = []

var _shown_score := 0.0
var _score_text: PunchText
var _speed_text: PunchText
var _rope_text: PunchText
var _streak_text: PunchText
var _callout: PunchText
var _callout_small: PunchText
var _notice: PunchText
var _hint: PunchText
var _pause: Button
var _time := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_score_text = _add(PunchText.make("0", 62, PunchText.Look.GOLD, 0.0), 0.0, Rect2(-348, 14, 330, 70))
	_speed_text = _add(PunchText.make("", 40, PunchText.Look.CYAN, 1.0), 0.0, Rect2(-10, 12, 270, 50))
	_rope_text = _add(PunchText.make("", 34, PunchText.Look.PINK, 1.0), 0.0, Rect2(-10, 62, 270, 44))
	_streak_text = _add(PunchText.make("", 34, PunchText.Look.GREEN, 0.0), 0.0, Rect2(-348, 148, 330, 44))
	_callout = _add(PunchText.make("", 104, PunchText.Look.GOLD), 0.33, Rect2(-355, -80, 710, 150))
	_callout_small = _add(PunchText.make("", 46, PunchText.Look.CYAN), 0.33, Rect2(-355, 62, 710, 64))
	_notice = _add(PunchText.make("", 46, PunchText.Look.RED), 0.33, Rect2(-355, 130, 710, 64))
	_hint = _add(PunchText.make("", 50, PunchText.Look.PLAIN), 1.0, Rect2(-355, -272, 710, 72))
	_callout.hide()
	_callout_small.hide()
	_notice.hide()
	_hint.hide()

	slider = LeanSlider.new()
	slider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(slider)
	Arcade.place(slider, Vector2(0.5, 1.0), Rect2(-350, -170, 700, 140))

	_pause = Arcade.button("II", 30, Arcade.PURPLE, func() -> void: pause_pressed.emit())
	add_child(_pause)
	Arcade.place(_pause, Vector2(0.5, 0.0), Rect2(278, 18, 66, 66))


func _add(made: PunchText, anchor_y: float, box: Rect2) -> PunchText:
	add_child(made)
	Arcade.place(made, Vector2(0.5, anchor_y), box)
	return made


func reset() -> void:
	score = 0
	_shown_score = 0.0
	_streak_text.text = ""
	_callout.hide()
	_callout_small.hide()
	_notice.hide()
	set_hint("")


func set_level(mph: float, rope: float, overdrive: bool) -> void:
	var look := PunchText.Look.RED if overdrive else PunchText.Look.CYAN
	if _speed_text.look != look:
		_speed_text.look = look
	_speed_text.text = "%d MPH" % roundi(mph)
	_rope_text.text = "%s ROPE" % Arcade.feet(rope)


func pop_level() -> void:
	_speed_text.punch(1.8)
	_rope_text.punch(1.8)


func set_streak(streak: int) -> void:
	var label := "%d IN A ROW" % streak if streak >= 3 else ""
	if _streak_text.text != label:
		_streak_text.text = label
		if streak >= 3:
			_streak_text.punch(1.4)


func callout(big: String, small: String, look: PunchText.Look, hold := 0.55) -> void:
	_callout.text = big
	_callout.look = look
	_callout.rotation = randf_range(-0.09, 0.05)
	_callout.punch(2.4, hold)
	_callout_small.hide()
	if not small.is_empty():
		_callout_small.text = small
		_callout_small.rotation = _callout.rotation
		_callout_small.punch(1.6, hold)


## A line of its own below the callouts, so neither replaces the other.
func notice(message: String) -> void:
	_notice.text = message
	_notice.punch(1.8, 1.3)


func set_hint(message: String) -> void:
	if message == _hint.text:
		return
	_hint.text = message
	_hint.visible = not message.is_empty()
	if _hint.visible:
		_hint.punch(1.5)


func _process(delta: float) -> void:
	_time += delta
	_shown_score = move_toward(_shown_score, score, maxf(absf(score - _shown_score) * 9.0, 60.0) * delta)
	_score_text.text = Scoring.with_commas(roundi(_shown_score))
	_hint.modulate.a = 0.7 + 0.3 * sin(_time * 10.0)
	queue_redraw()


func _draw() -> void:
	var left := size.x * 0.5 - COLUMN * 0.5
	# A slanted slab behind the readouts, full width so it suits any screen.
	draw_colored_polygon(PackedVector2Array([
		Vector2.ZERO, Vector2(size.x, 0.0), Vector2(size.x, 108.0), Vector2(0.0, 134.0),
	]), Color(Arcade.INK, 0.62))
	draw_line(Vector2(0.0, 137.0), Vector2(size.x, 111.0), Arcade.PINK, 6.0)
	draw_line(Vector2(0.0, 144.0), Vector2(size.x, 118.0), Arcade.CYAN, 3.0)

	# A flashing sign under the slab for anything hidden above it.
	for x in warnings:
		var at := Vector2(clampf(x, 50.0, size.x - 50.0), 200.0)
		var flash := sin(_time * 22.0) > 0.0
		for layer: Array in [[46.0, Arcade.INK], [36.0, Arcade.YELLOW if flash else Arcade.RED]]:
			var radius: float = layer[0]
			draw_colored_polygon(PackedVector2Array([
				at + Vector2(0.0, -radius), at + Vector2(radius, radius * 0.75), at + Vector2(-radius, radius * 0.75),
			]), layer[1])
		draw_line(at + Vector2(0.0, -14.0), at + Vector2(0.0, 8.0), Arcade.INK, 8.0)
		Shapes.draw_disc(self, at + Vector2(0.0, 18.0), 5.0, Arcade.INK)

	# One pip per buoy of this pass.
	for i in buoy_marks.size():
		var at := Vector2(left + 34.0 + i * 36.0, 106.0 - i * 1.3)
		Shapes.draw_disc(self, at, 15.0, Arcade.INK)
		match buoy_marks[i]:
			Course.Mark.GOOD:
				Shapes.draw_disc(self, at, 11.0, Arcade.YELLOW)
			Course.Mark.MISSED:
				Shapes.draw_disc(self, at, 11.0, Color("6b5a8c"))
				draw_line(at - Vector2(9, 9), at + Vector2(9, 9), Arcade.RED, 5.0)
				draw_line(at - Vector2(9, -9), at + Vector2(9, -9), Arcade.RED, 5.0)
			_:
				Shapes.draw_disc(self, at, 11.0, Color(1.0, 1.0, 1.0, 0.25))

