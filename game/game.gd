class_name Game
extends Node2D
## The main scene: runs the title, the run itself and the results, and owns
## the score. It steps the ride and the course by hand each physics tick, so
## their order is explicit and the tests can drive them the same way.

enum State { TITLE, SKIING, WIPEOUT, RESULTS }

const CALLS := {
	Scoring.Turn.TIGHT: ["RADICAL!", "GNARLY!", "BODACIOUS!", "TOTALLY TIGHT!", "COWABUNGA!"],
	Scoring.Turn.GOOD: ["TUBULAR!", "SWEET!", "RIPPIN'!", "RIGHT ON!"],
	Scoring.Turn.WIDE: ["NICE!", "OK!", "WIDE!"],
}
const MISS_CALLS: Array[String] = ["BUMMER!", "DENIED!", "AS IF!", "NOT!"]
const TURN_SOUNDS := {
	Scoring.Turn.TIGHT: &"tight", Scoring.Turn.GOOD: &"good", Scoring.Turn.WIDE: &"wide",
}
const TURN_LOOKS := {
	Scoring.Turn.TIGHT: PunchText.Look.GOLD, Scoring.Turn.GOOD: PunchText.Look.CYAN,
	Scoring.Turn.WIDE: PunchText.Look.PLAIN,
}
const WATER_PERIOD := 40.0  ## Must match PERIOD in water.gdshader.

@export_group("Rules")
## Boat speeds in km/h. Every run starts at the first, so scores compare; each
## clean pass moves up one. 58 is the sport's top speed; the rest is pure arcade.
## After changing these or the ride, run tools/find_obstacle_spots.gd.
@export var speeds_kmh: PackedInt32Array = [58, 64, 70, 76, 82, 88, 94, 100]
@export_range(1, 9) var misses_allowed: int = 3

@export_group("Obstacles")
## Chance of a swimmer or shark in each pass. The first pass never has one.
@export_range(0.0, 1.0, 0.05) var obstacle_chance: float = 0.6
## From this speed there may be a second one, never in the next gap along.
@export var second_obstacle_from_kmh := 76
@export_range(0.0, 1.0, 0.05) var second_obstacle_chance: float = 0.4
## How long before reaching an obstacle its warning sign may show.
@export_range(1.0, 6.0, 0.1, "suffix:s") var warning_seconds: float = 4.0

@export_group("Pacing")
## Boat travel time before the first gates, and between passes.
@export_range(3.0, 15.0, 0.5, "suffix:s") var first_approach_seconds: float = 7.0
@export_range(3.0, 15.0, 0.5, "suffix:s") var turnaround_seconds: float = 6.5
@export_range(0.5, 10.0, 0.1, "suffix:m/s²") var boat_acceleration: float = 1.6
@export_range(0.5, 5.0, 0.1, "suffix:s") var wipeout_seconds: float = 2.4

@export_group("View")
## Metres that must fit on screen. The skier swings to about 14 m either side.
@export var view_metres := Vector2(33.6, 56.0)
## Kept clear at the bottom of the screen for the slider, in canvas pixels.
@export var slider_space := 215.0
@export_range(0.3, 1.0, 0.05) var title_zoom: float = 0.65

var state := State.TITLE
var score := 0
var speed_index := 0
var misses := 0
var streak := 0

var _passes := 0
var _clean_passes := 0
var _buoys := 0
var _tight := 0
var _pass_buoys := 0
var _pass_tight := 0
var _top_buoys := 0
var _top_kmh := 0
var _state_time := 0.0
var _shake := 0.0
var _camera_y := 0.0
var _pilot := Autopilot.new()

@onready var ride: Ride = $Ride
@onready var course: Course = $Course
@onready var obstacles: Obstacles = $Obstacles
@onready var effects: Effects = $Effects
@onready var water: ColorRect = $WaterLayer/Water
@onready var hud: Hud = $UI/Hud
@onready var title: TitleScreen = $UI/TitleScreen
@onready var results: ResultsScreen = $UI/ResultsScreen
@onready var pause_screen: PauseScreen = $UI/PauseScreen
@onready var popups: Control = $UI/Popups
@onready var wipe: ColorRect = $UI/Wipe


func _ready() -> void:
	course.gate_reached.connect(_on_gate_reached)
	course.buoy_reached.connect(_on_buoy_reached)
	course.countdown_reached.connect(_on_countdown_reached)
	obstacles.hit.connect(_on_obstacle_hit)
	obstacles.dodged.connect(_on_obstacle_dodged)
	hud.pause_pressed.connect(set_paused.bind(true))
	hud.misses_allowed = misses_allowed
	title.start_pressed.connect(start_run)
	results.again_pressed.connect(start_run)
	results.menu_pressed.connect(show_title)
	pause_screen.resume_pressed.connect(set_paused.bind(false))
	pause_screen.restart_pressed.connect(start_run)
	pause_screen.menu_pressed.connect(show_title)

	title.start_kmh = speeds_kmh[0]
	show_title()


func show_title() -> void:
	get_tree().paused = false
	_enter(State.TITLE)
	speed_index = 0
	_pilot.sloppiness = 0.7
	title.show_scores(false)
	title.refresh()
	_begin_ride()


func start_run() -> void:
	get_tree().paused = false
	_enter(State.SKIING)
	_pilot.sloppiness = 0.0  # It now times the coaching hints.
	speed_index = 0
	score = 0
	misses = 0
	streak = 0
	_passes = 0
	_clean_passes = 0
	_buoys = 0
	_tight = 0
	_top_buoys = 0
	_top_kmh = speeds_kmh[0]
	hud.reset()
	_begin_ride()
	hud.callout("HIT IT!", "%d KM/H" % speeds_kmh[speed_index], PunchText.Look.GOLD, 0.9)
	Sfx.play(&"hit_it")


func _enter(new_state: State) -> void:
	state = new_state
	_state_time = 0.0
	title.visible = state == State.TITLE
	hud.visible = state == State.SKIING or state == State.WIPEOUT
	hud.slider.enabled = state == State.SKIING
	results.visible = state == State.RESULTS
	pause_screen.hide()
	if state == State.TITLE or state == State.SKIING:
		_play_wipe()


func _begin_ride() -> void:
	ride.boat_speed = target_speed()
	ride.reset()
	course.clear()
	obstacles.clear()
	effects.clear()
	for popup in popups.get_children():
		popup.queue_free()
	_begin_pass(ride.rope_length + target_speed() * first_approach_seconds)


func _begin_pass(entry_distance: float) -> void:
	_pass_buoys = 0
	_pass_tight = 0
	course.place(entry_distance, target_speed())
	if state == State.SKIING and _passes > 0:
		_scatter_obstacles()


func _scatter_obstacles() -> void:
	if randf() >= obstacle_chance:
		return
	var kmh := speeds_kmh[speed_index]
	var gap := randi_range(0, Course.BUOY_COUNT - 2)
	obstacles.add(course, gap, kmh)
	if kmh >= second_obstacle_from_kmh and randf() < second_obstacle_chance:
		# Any gap but this one and its neighbours, so each has room to recover.
		var others := range(Course.BUOY_COUNT - 1).filter(func(g: int) -> bool: return absi(g - gap) > 1)
		obstacles.add(course, others.pick_random(), kmh)


## The boat's speed for the current level, in metres per second.
func target_speed() -> float:
	return speeds_kmh[speed_index] / 3.6


func set_paused(on: bool) -> void:
	if state != State.SKIING:
		return
	get_tree().paused = on
	if on:
		Sfx.set_ride(0.0, 0.0, 1.0)  # Cut the engine and spray at once.
	pause_screen.visible = on
	hud.slider.enabled = not on


func _notification(what: int) -> void:
	# Losing focus mid-run would cost the player buoys.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if is_node_ready():
			set_paused(true)


func _physics_process(delta: float) -> void:
	_state_time += delta
	if state == State.RESULTS:
		return
	var lean := 0.0
	match state:
		State.TITLE:
			lean = _pilot.lean(ride, course)
		State.SKIING:
			lean = player_lean()
			hud.slider.shown_lean = lean
		State.WIPEOUT:
			if _state_time > 0.55 and ride.skier_visible:
				ride.skier_visible = false
				effects.splash(ride.skier_pos)
				Sfx.play(&"splash")
				_shake = 0.9
			if _state_time > wipeout_seconds:
				_finish_run()
				return

	ride.boat_speed = move_toward(ride.boat_speed, target_speed(), boat_acceleration * delta)
	var from := ride.skier_pos
	ride.step(delta, lean)
	if state != State.WIPEOUT:
		course.check(from, ride.skier_pos)
	if state == State.SKIING:
		obstacles.check(from, ride.skier_pos)
	if state == State.SKIING:
		_update_hint()


## The slider when it is held, otherwise keys or a stick.
func player_lean() -> float:
	if hud.slider.is_held():
		return hud.slider.lean()
	return Input.get_axis(&"lean_left", &"lean_right")


func _on_gate_reached(is_exit: bool, passed: bool) -> void:
	if state == State.SKIING and passed:
		_award(Scoring.gate_points(speed_index), ride.skier_pos)
		Sfx.play(&"gate")
		effects.ring(ride.skier_pos, 4.0, Arcade.GREEN)
		if not is_exit:
			hud.callout("GATES!", "", PunchText.Look.GREEN, 0.3)
	if is_exit:
		_finish_pass()


func _on_buoy_reached(index: int, rounded: bool, outside: float, at: Vector2) -> void:
	if rounded:
		effects.burst(at, 16, 11.0, Vector2.UP * ride.boat_speed * 0.4)
		effects.ring(at, 4.0, Arcade.YELLOW)
	if state != State.SKIING:
		return

	if rounded:
		var turn := Scoring.grade(outside)
		var points := Scoring.buoy_points(turn, streak, speed_index)
		streak += 1
		_buoys += 1
		_pass_buoys += 1
		if turn == Scoring.Turn.TIGHT:
			_tight += 1
			_pass_tight += 1
			_shake = maxf(_shake, 0.35)
		_award(points, at)
		hud.callout((CALLS[turn] as Array).pick_random(), "", TURN_LOOKS[turn], 0.35)
		# The pitch climbs through the pass.
		Sfx.play(TURN_SOUNDS[turn], pow(2.0, index / 12.0))
		_note_top_pass()
	else:
		var near := outside > -2.5
		_lose_one("SO CLOSE!" if near else MISS_CALLS.pick_random() as String, "MISSED BUOY %d" % (index + 1))
	hud.set_streak(streak)


func _on_countdown_reached(count: int) -> void:
	if state == State.SKIING:
		Sfx.play(&"click", 1.0 + 0.15 * (3 - count))


func _on_obstacle_hit(kind: Obstacles.Kind, at: Vector2) -> void:
	effects.splash(at)
	Sfx.play(&"splash")
	var shark := kind == Obstacles.Kind.SHARK
	_lose_one("CHOMP!" if shark else "WATCH IT!", "SHARK ATTACK" if shark else "MIND THE SWIMMER")


func _on_obstacle_dodged(_kind: Obstacles.Kind, at: Vector2) -> void:
	_award(Scoring.dodge_points(speed_index), at)
	Sfx.play(&"gate", 1.2)


## A missed buoy or a collision: both cost the same.
func _lose_one(big: String, small: String) -> void:
	streak = 0
	misses += 1
	_shake = 0.8
	Sfx.play(&"miss")
	hud.set_streak(streak)
	hud.callout(big, small, PunchText.Look.RED)
	if misses >= misses_allowed:
		_wipe_out()


## The sport scores a run as buoys at a speed, such as 4 @ 55 km/h.
func _note_top_pass() -> void:
	var kmh := speeds_kmh[speed_index]
	if kmh > _top_kmh or (kmh == _top_kmh and _pass_buoys > _top_buoys):
		_top_kmh = kmh
		_top_buoys = _pass_buoys


func _finish_pass() -> void:
	_passes += 1
	if state == State.SKIING:
		if _pass_buoys == Course.BUOY_COUNT:
			_clean_passes += 1
			_award(Scoring.pass_points(_pass_tight, speed_index), ride.skier_pos + Vector2(0.0, -4.0))
			var faster := speed_index < speeds_kmh.size() - 1
			if faster:
				speed_index += 1
				hud.pop_multiplier()
			hud.callout("PERFECT PASS!" if _pass_tight == Course.BUOY_COUNT else "CLEAN PASS!",
					"FASTER!  %d KM/H" % speeds_kmh[speed_index] if faster else "TOP SPEED!",
					PunchText.Look.PINK, 1.6)
			Sfx.play(&"level_up")
			effects.burst(ride.skier_pos, 40, 16.0, Vector2.UP * ride.boat_speed * 0.7)
			_shake = 0.6
		else:
			hud.callout("%d OF 6" % _pass_buoys, "SAME SPEED AGAIN", PunchText.Look.CYAN, 1.4)
	_begin_pass(-ride.skier_pos.y + target_speed() * turnaround_seconds)


func _award(points: int, at: Vector2) -> void:
	score += points
	hud.score = score
	var popup := PunchText.make("+" + Scoring.with_commas(points), 46, PunchText.Look.GREEN)
	popup.extrude = false
	popups.add_child(popup)
	var spot: Vector2 = get_viewport().get_canvas_transform() * at
	popup.size = Vector2(240.0, 60.0)
	popup.position = (spot - popup.size * 0.5 - Vector2(0.0, 50.0)).clamp(Vector2.ZERO, popups.size - popup.size)
	popup.punch(1.8)
	var tween := popup.create_tween()
	tween.tween_property(popup, "position:y", popup.position.y - 70.0, 0.9)
	tween.parallel().tween_property(popup, "modulate:a", 0.0, 0.3).set_delay(0.6)
	tween.tween_callback(popup.queue_free)


func _wipe_out() -> void:
	_camera_y = ride.boat_pos.y
	_enter(State.WIPEOUT)
	ride.release_rope()
	hud.set_hint("")
	hud.callout("WIPEOUT!", "THAT'S %d STRIKES" % misses, PunchText.Look.RED, 1.6)


func _finish_run() -> void:
	var run := {
		"score": score, "top_buoys": _top_buoys,
		"top_kmh": _top_kmh, "clean_passes": _clean_passes,
	}
	var place := SaveData.record_run(run)
	var shown := run.duplicate()
	shown.merge({"buoys": _buoys, "tight": _tight})
	_enter(State.RESULTS)
	results.present(shown, place)


## Coaches the player through the first pass of a run.
func _update_hint() -> void:
	if _passes > 0 or _state_time < 1.4:
		hud.set_hint("")
		return
	var advice := _pilot.lean(ride, course)
	var approaching := -ride.skier_pos.y < course.entry_distance
	if course.next_buoy >= Course.BUOY_COUNT or is_zero_approx(advice):
		hud.set_hint("")
	elif approaching:
		hud.set_hint("<<<  PULL OUT LEFT" if advice < 0.0 else "CUT RIGHT!  >>>")
	else:
		hud.set_hint("RIGHT  >>>" if advice > 0.0 else "<<<  LEFT")


func _process(delta: float) -> void:
	hud.buoy_marks = course.marks
	hud.misses_left = misses_allowed - misses
	hud.set_speed(ride.boat_speed * 3.6, Scoring.multiplier(speed_index))
	_update_camera(delta)
	_update_warnings()
	var moving := state == State.SKIING or state == State.WIPEOUT
	var top := speeds_kmh[-1] / 3.6
	Sfx.set_ride(ride.boat_speed / top if moving else 0.0, ride.spray_amount if moving else 0.0, delta)


func _update_camera(delta: float) -> void:
	var screen := get_viewport_rect().size
	var zoom := minf(screen.x / view_metres.x, screen.y / view_metres.y)
	# Follows the boat, until a wipeout, when it drifts to a stop by the skier.
	if state == State.WIPEOUT or state == State.RESULTS:
		_camera_y = lerpf(_camera_y, ride.drawn_skier_pos.y - ride.rope_length * 0.7, 1.0 - exp(-3.0 * delta))
	else:
		_camera_y = ride.drawn_boat_pos.y
	# Straight behind the boat, the skier sits just above the slider.
	var boat_screen_y := screen.y - slider_space - (ride.rope_length + 1.5) * zoom
	if state == State.TITLE:
		# Pulled back, so the demo skier shows between the logo and the panel.
		zoom *= title_zoom
		boat_screen_y = screen.y * 0.39
	_shake = move_toward(_shake, 0.0, delta * 1.8)
	ride.camera.zoom = Vector2.ONE * zoom
	ride.camera.position = Vector2(0.0, _camera_y + (screen.y * 0.5 - boat_screen_y) / zoom)
	ride.camera.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake * _shake

	var view := screen / zoom
	var corner := ride.camera.position + ride.camera.offset - view * 0.5
	var shader := water.material as ShaderMaterial
	shader.set_shader_parameter("origin", Vector2(corner.x, fposmod(corner.y, WATER_PERIOD)))
	shader.set_shader_parameter("view_size", view)


## Flags obstacles that are above the screen or behind the score slab.
func _update_warnings() -> void:
	var signs := PackedFloat32Array()
	if state == State.SKIING:
		var to_screen := get_viewport().get_canvas_transform()
		for obstacle in obstacles.active:
			var spot: Vector2 = to_screen * obstacle.home
			var seconds := (ride.skier_pos.y - obstacle.home.y) / ride.boat_speed
			if spot.y < 150.0 and seconds < warning_seconds:
				signs.append(spot.x)
	hud.warnings = signs


## Diagonal colour bars sweep off the screen when a new scene of play begins.
func _play_wipe() -> void:
	wipe.show()
	var shader := wipe.material as ShaderMaterial
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void: shader.set_shader_parameter("progress", t), 0.0, 1.0, 0.45)
	tween.tween_callback(wipe.hide)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"mute"):
		Sfx.toggle_mute()
		title.refresh()
	match state:
		State.TITLE:
			if title.scores_open():
				if event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"ui_cancel"):
					title.show_scores(false)
			elif event.is_action_pressed(&"ui_accept"):
				start_run()
		State.SKIING:
			if event.is_action_pressed(&"pause"):
				set_paused(true)
			elif event.is_action_pressed(&"restart"):
				start_run()
		State.RESULTS:
			# A moment's grace, so a key held from the run doesn't skip the score.
			if _state_time < 0.5:
				return
			if event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"restart"):
				start_run()
			elif event.is_action_pressed(&"ui_cancel"):
				show_title()
