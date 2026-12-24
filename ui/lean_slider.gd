class_name LeanSlider
extends Control
## Touch control: a rope handle on a track. Slide left or right of centre to
## lean; let go and it springs back. A drag may start anywhere in the lower
## part of the screen, so the thumb does not have to find the track.

## Fraction of the screen height, from the bottom, that accepts a drag.
@export_range(0.1, 1.0, 0.05) var touch_zone: float = 0.45
## Travel from centre to full lean, in canvas pixels (the screen is 720 wide).
@export var travel := 230.0
## Dead zone around the centre, as a fraction of the travel.
@export_range(0.0, 0.5, 0.01) var dead_zone: float = 0.08

var enabled := false:
	set(value):
		enabled = value
		if not value:
			_finger = -1
## What to show when nobody is touching: the keyboard or autopilot's lean.
var shown_lean := 0.0

var _finger := -1
var _touch_lean := 0.0
var _knob := 0.0
var _time := 0.0
var _grip: Panel
var _grip_free: StyleBoxFlat
var _grip_held: StyleBoxFlat


func _ready() -> void:
	# The track and the grip keep their shape, so they are nodes of their own
	# rather than being rebuilt in _draw() every frame.
	var half := travel + 62.0
	var track := _add_panel(Arcade.panel(Color(Arcade.INK, 0.62), Color(1.0, 1.0, 1.0, 0.85), 0.18))
	track.show_behind_parent = true
	Arcade.place(track, Vector2(0.5, 0.5), Rect2(-half, -34.0, half * 2.0, 68.0))
	_grip_free = Arcade.panel(Arcade.PINK, Color.WHITE)
	_grip_held = Arcade.panel(Arcade.YELLOW, Color.WHITE)
	_grip_free.set_corner_radius_all(20)
	_grip_held.set_corner_radius_all(20)
	_grip = _add_panel(_grip_free)
	_grip.size = Vector2(104.0, 42.0)


func _add_panel(box: StyleBoxFlat) -> Panel:
	var made := Panel.new()
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.add_theme_stylebox_override("panel", box)
	add_child(made)
	return made


func is_held() -> bool:
	return _finger != -1


func lean() -> float:
	return _touch_lean if is_held() else 0.0


func _input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			# A second finger takes over, so thumbs can alternate.
			if event.position.y >= get_viewport_rect().size.y * (1.0 - touch_zone):
				_finger = event.index
				_set_from(event.position.x)
		elif event.index == _finger:
			_finger = -1
	elif event is InputEventScreenDrag and event.index == _finger:
		_set_from(event.position.x)


func _set_from(screen_x: float) -> void:
	var raw := clampf((screen_x - get_viewport_rect().size.x * 0.5) / travel, -1.0, 1.0)
	var past := maxf(absf(raw) - dead_zone, 0.0) / (1.0 - dead_zone)
	_touch_lean = signf(raw) * past


func _process(delta: float) -> void:
	_time += delta
	var target := _touch_lean if is_held() else shown_lean
	_knob = lerpf(_knob, target, 1.0 - exp(-30.0 * delta))
	_grip.position = size * 0.5 + Vector2(_knob * travel - 52.0, -8.0)
	var box := _grip_held if is_held() else _grip_free
	if _grip.get_theme_stylebox("panel") != box:
		_grip.add_theme_stylebox_override("panel", box)
	queue_redraw()


func _draw() -> void:
	var middle := size * 0.5
	# Chevrons light up in sequence, away from the centre.
	for side: float in [-1.0, 1.0]:
		var leaning := clampf(_knob * side, 0.0, 1.0)
		for i in 4:
			var tip := middle + Vector2(side * (87.0 + i * 52.0), 0.0)
			var lit := leaning > (i + 0.5) / 4.0
			var glow := 0.3 + 0.35 * maxf(sin(_time * 5.0 - i * 0.9), 0.0)
			var color := Arcade.YELLOW if lit else Color(Arcade.CYAN, glow)
			Shapes.draw_chevron(self, tip, Vector2(side, 0.0), 18.0, 17.0, 9.0, color)

	# The knob is a ski rope handle: the rope's V here, the grip on top.
	var knob := middle + Vector2(_knob * travel, 0.0)
	draw_line(knob + Vector2(-32.0, 14.0), knob + Vector2(0.0, -58.0), Arcade.INK, 14.0)
	draw_line(knob + Vector2(32.0, 14.0), knob + Vector2(0.0, -58.0), Arcade.INK, 14.0)
	draw_line(knob + Vector2(-32.0, 14.0), knob + Vector2(0.0, -58.0), Arcade.YELLOW, 6.0)
	draw_line(knob + Vector2(32.0, 14.0), knob + Vector2(0.0, -58.0), Arcade.YELLOW, 6.0)
