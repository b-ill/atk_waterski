class_name Course
extends Node2D
## One slalom course: entry gates, six turn buoys, exit gates. Judges the
## skier's path against them and draws them.
##
## Positions along the course are "distance": metres travelled up the screen,
## so distance = -y. Buoys 1, 3 and 5 are on the right, 2, 4 and 6 on the left.

signal gate_reached(is_exit: bool, passed: bool)
## `outside` is how far outside the buoy the ski passed, in metres. Negative
## means inside, which is a miss unless it is within `buoy_tolerance`.
signal buoy_reached(index: int, rounded: bool, outside: float, buoy_position: Vector2)

## The skier crossed the 3, 2 or 1 mark before the entry gates.
signal countdown_reached(count: int)

enum Mark { PENDING, GOOD, MISSED }

const BUOY_COUNT := 6
const RED := Color("ff2a3d")  ## The cross on a missed buoy.
const YELLOW := Color("ffd400")
const GREEN := Color("22e06a")
const OUTLINE := Color("1a0a3c")

@export_group("Layout")
## Real slalom dimensions: 259 m from entry gates to exit gates.
@export_range(10.0, 60.0, 0.5, "suffix:m") var gate_to_buoy: float = 27.0
@export_range(20.0, 80.0, 0.5, "suffix:m") var buoy_spacing: float = 41.0
@export_range(5.0, 16.0, 0.1, "suffix:m") var buoy_offset: float = 11.5
## Half the gap in the entry and exit gates. Real ones are 1.25 m.
@export_range(1.0, 8.0, 0.05, "suffix:m") var gate_half_width: float = 3.15
## Half the gap in the boat lane, wide enough to clear the hull as it is drawn.
@export_range(1.0, 4.0, 0.05, "suffix:m") var lane_half_width: float = 2.1

@export_group("Judging")
## How far inside a buoy still counts, since the ski is drawn larger than life.
@export_range(0.0, 2.0, 0.05, "suffix:m") var buoy_tolerance: float = 0.4
@export_range(0.0, 2.0, 0.05, "suffix:m") var gate_tolerance: float = 0.6

@export_group("View")
@export_range(0.1, 1.0, 0.05, "suffix:m") var buoy_draw_radius: float = 0.7
@export_range(0.1, 1.0, 0.05, "suffix:m") var gate_draw_radius: float = 0.65
## The boat lane markers: small, so the turn buoys and gates stand out.
@export_range(0.1, 1.0, 0.05, "suffix:m") var guide_draw_radius: float = 0.3
## Width of the glowing strip outside the next buoy where the top score is.
@export_range(0.0, 4.0, 0.1, "suffix:m") var sweet_spot_width: float = 0.7

var entry_distance := 0.0
var next_buoy := 0
var marks: Array[Mark] = []
var active := false

## Metres between the 3, 2, 1 marks: one second of travel.
var countdown_gap := 16.0

var _next_count := 3
var _next_target := 0  ## 0 is the entry gates, 1 to 6 the buoys, 7 the exit gates.
## The course just finished stays drawn until it has scrolled away.
var _old_entry := -INF
var _old_marks: Array[Mark] = []
var _time := 0.0
## What the screen shows, top and bottom, with room for anything half in view.
var _view_top := 0.0
var _view_bottom := 0.0


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func length() -> float:
	return gate_to_buoy * 2.0 + buoy_spacing * (BUOY_COUNT - 1)


func exit_distance() -> float:
	return entry_distance + length()


func side_of(index: int) -> float:
	return 1.0 if index % 2 == 0 else -1.0


func buoy_distance(index: int) -> float:
	return entry_distance + gate_to_buoy + buoy_spacing * index


func buoy_position(index: int) -> Vector2:
	return Vector2(side_of(index) * buoy_offset, -buoy_distance(index))


func clear() -> void:
	active = false
	_old_entry = -INF


## Lays out a fresh course ahead of the skier.
func place(new_entry_distance: float, new_countdown_gap := 16.0) -> void:
	if active:
		_old_entry = entry_distance
		_old_marks = marks.duplicate()
	entry_distance = new_entry_distance
	marks.clear()
	for i in BUOY_COUNT:
		marks.append(Mark.PENDING)
	next_buoy = 0
	countdown_gap = new_countdown_gap
	_next_count = 3
	_next_target = 0
	active = true


## Judges one tick of travel. Call after every physics step.
func check(from: Vector2, to: Vector2) -> void:
	while active and _next_count > 0 and -to.y >= entry_distance - countdown_gap * _next_count:
		_next_count -= 1
		countdown_reached.emit(_next_count + 1)
	while active and _next_target <= BUOY_COUNT + 1:
		var line := _target_distance(_next_target)
		if -to.y < line:
			return
		# Where the path crossed the line, rather than where the tick ended.
		var span := from.y - to.y
		var t := clampf((line + from.y) / span, 0.0, 1.0) if span > 0.0001 else 1.0
		var x := lerpf(from.x, to.x, t)
		var target := _next_target
		_next_target += 1
		if target == 0 or target == BUOY_COUNT + 1:
			gate_reached.emit(target != 0, absf(x) <= gate_half_width + gate_tolerance)
		else:
			var index := target - 1
			var outside := x * side_of(index) - buoy_offset
			var rounded := outside >= -buoy_tolerance
			marks[index] = Mark.GOOD if rounded else Mark.MISSED
			next_buoy = index + 1
			buoy_reached.emit(index, rounded, outside, buoy_position(index))


func _target_distance(target: int) -> float:
	if target == 0:
		return entry_distance
	if target == BUOY_COUNT + 1:
		return exit_distance()
	return buoy_distance(target - 1)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	const MARGIN := 6.0
	var view := get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	_view_top = view.position.y - MARGIN
	_view_bottom = view.end.y + MARGIN
	if _old_entry > -INF:
		_draw_course(_old_entry, _old_marks, false)
	if active:
		_draw_course(entry_distance, marks, true)


func _in_view(y: float) -> bool:
	return y > _view_top and y < _view_bottom


func _draw_course(entry: float, course_marks: Array[Mark], current: bool) -> void:
	_draw_start(entry, current)
	for gate: float in [entry, entry + length()]:
		if not _in_view(-gate):
			continue
		_draw_checkers(gate)
		for side: float in [-1.0, 1.0]:
			_draw_buoy(Vector2(side * gate_half_width, -gate), gate_draw_radius, GREEN)

	var before_exit := -(entry + length()) + 4.0
	if current and _in_view(before_exit):
		# One set either side, so the boat does not cover them.
		for side: float in [-1.0, 1.0]:
			_draw_arrows(Vector2(side * lane_half_width, before_exit))

	for i in BUOY_COUNT:
		var y := -(entry + gate_to_buoy + buoy_spacing * i)
		if not _in_view(y):
			continue
		for side: float in [-1.0, 1.0]:
			_draw_buoy(Vector2(side * lane_half_width, y), guide_draw_radius, YELLOW)

		var spot := Vector2(side_of(i) * buoy_offset, y)
		var is_next := current and i == next_buoy
		if is_next:
			_draw_sweet_spot(spot, side_of(i))
		match course_marks[i]:
			Mark.PENDING:
				_draw_buoy(spot, buoy_draw_radius, GREEN)
			Mark.GOOD:
				_draw_buoy(spot, buoy_draw_radius, YELLOW)
			Mark.MISSED:
				_draw_buoy(spot, buoy_draw_radius, Color("6b5a8c"))
				var arm := buoy_draw_radius * 1.6
				for d: Vector2 in [Vector2(arm, arm), Vector2(arm, -arm)]:
					draw_line(spot - d, spot + d, OUTLINE, 0.5)
					draw_line(spot - d, spot + d, RED, 0.25)


## A thin checkered strip between a pair of gate buoys.
func _draw_checkers(gate: float) -> void:
	const COLUMNS := 14
	const DEPTH := 0.8
	var cell := Vector2(gate_half_width * 2.0 / COLUMNS, DEPTH * 0.5)
	for row in 2:
		for column in COLUMNS:
			draw_rect(Rect2(Vector2(-gate_half_width + column * cell.x, -gate + (row - 1) * cell.y), cell),
					Color(OUTLINE, 0.85) if (row + column) % 2 == 0 else Color(1.0, 1.0, 1.0, 0.95))


## The start: 3, 2, 1 a second apart, arrows in through the gates and out to
## buoy 1, and START between them.
func _draw_start(entry: float, current: bool) -> void:
	if _in_view(-entry - 4.6):
		_draw_lettering("START", Vector2(0.0, -entry - 4.6), 4.0, Color.WHITE)

	if current:
		for count in range(1, 4):
			var y := -(entry - countdown_gap * count)
			if not _in_view(y):
				continue
			var lit := count > _next_count
			var color: Color = GREEN if lit else YELLOW
			for side: float in [-1.0, 1.0]:
				_draw_lettering(str(count), Vector2(side * 7.5, y - 2.4), 4.6, color)

	# Chevrons from the gates to the outside of buoy 1.
	var from := Vector2(3.0, -entry - 8.5)
	var to := Vector2(buoy_offset - 1.5, -(entry + gate_to_buoy) + 4.5)
	var way := (to - from).normalized()
	# Two before the line, then a gap for START.
	for i: float in [-3.4, -2.4, 0.0, 1.0, 2.0, 3.0]:
		var tip := from.lerp(to, i / 3.0)
		if not _in_view(tip.y):
			continue
		var bright := fposmod(_time * 5.0 - i, 4.0) < 1.4
		Shapes.draw_chevron(self, tip, way, 1.0, 1.0, 0.75, OUTLINE)
		Shapes.draw_chevron(self, tip, way, 1.0, 1.0, 0.42, Color.WHITE if bright else GREEN)


## Text lying on the water, `height` metres tall and centred on `at`.
func _draw_lettering(text: String, at: Vector2, height: float, color: Color) -> void:
	const SIZE := 96
	var font := ArcadeFont.shared()
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x
	draw_set_transform(at, 0.0, Vector2.ONE * height / SIZE)
	var origin := Vector2(-width * 0.5, SIZE * 0.36)
	draw_string_outline(font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, 26, OUTLINE)
	draw_string(font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, color)
	draw_set_transform(Vector2.ZERO)


## Pulsing ring round the next buoy, and chevrons on the side to pass it.
func _draw_sweet_spot(spot: Vector2, side: float) -> void:
	var pulse := fposmod(_time * 1.4, 1.0)
	draw_arc(spot, lerpf(0.7, 2.4, pulse), 0.0, TAU, 32, Color(YELLOW, 1.0 - pulse), 0.2)
	var strip := Rect2(spot.x, spot.y - 3.0, side * sweet_spot_width, 6.0).abs()
	draw_rect(strip, Color(YELLOW, 0.22 + 0.12 * sin(_time * 9.0)))
	_draw_arrows(spot + Vector2(side * (buoy_draw_radius + 0.85), 0.1))


## Three small arrows up the course, lit in turn, centred on `at`.
func _draw_arrows(at: Vector2) -> void:
	for i in 3:
		var tip := at + Vector2(0.0, (1 - i) * 1.6)
		var lit := fposmod(_time * 3.0 - i, 3.0) < 1.0
		Shapes.draw_chevron(self, tip, Vector2.UP, 0.6, 0.5, 0.45, OUTLINE)
		Shapes.draw_chevron(self, tip, Vector2.UP, 0.6, 0.5, 0.22, Color.WHITE if lit else GREEN)


func _draw_buoy(at: Vector2, radius: float, color: Color) -> void:
	var bob := 1.0 + 0.06 * sin(_time * 4.0 + at.y)
	radius *= bob
	# Ring of disturbed water, outline, ball, shaded lower half, highlight.
	Shapes.draw_disc(self, at, radius * 1.55, Color(1.0, 1.0, 1.0, 0.28))
	Shapes.draw_disc(self, at, radius * 1.3, OUTLINE)
	Shapes.draw_disc(self, at, radius * 1.12, Color.WHITE)
	Shapes.draw_disc(self, at, radius, color.darkened(0.35))
	Shapes.draw_disc(self, at + Vector2(-0.10, -0.12) * radius, radius * 0.82, color)
	Shapes.draw_disc(self, at + Vector2(-0.32, -0.36) * radius, radius * 0.26, Color(1.0, 1.0, 1.0, 0.9))
