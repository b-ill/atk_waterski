class_name Game
extends Node2D
## The main scene: runs the title, the run itself and the results, and owns
## the score. It steps the ride and the course by hand each physics tick, so
## their order is explicit and the tests can drive them the same way.

## SETUP picks the start; STEPPING_UP picks how the next pass gets harder.
enum State { TITLE, SETUP, SKIING, STEPPING_UP, WIPEOUT, RESULTS }

const CALLS := {
	Scoring.Turn.TIGHT: ["RADICAL!", "GNARLY!", "BODACIOUS!", "TOTALLY TIGHT!", "COWABUNGA!"],
	Scoring.Turn.GOOD: ["TUBULAR!", "SWEET!", "RIPPIN'!", "RIGHT ON!"],
	Scoring.Turn.WIDE: ["NICE!", "OK!", "WIDE!"],
}
const MISS_CALLS: Array[String] = ["BUMMER!", "DENIED!", "HARSH!"]
const TURN_SOUNDS := {
	Scoring.Turn.TIGHT: &"tight", Scoring.Turn.GOOD: &"good", Scoring.Turn.WIDE: &"wide",
}
const TURN_LOOKS := {
	Scoring.Turn.TIGHT: PunchText.Look.GOLD, Scoring.Turn.GOOD: PunchText.Look.CYAN,
	Scoring.Turn.WIDE: PunchText.Look.PLAIN,
}
const WATER_PERIOD := 40.0  ## Must match PERIOD in water.gdshader.

@export_group("Rules")
## The sport's boat speeds in mph, easiest first. The player picks where to start,
## and after each clean pass goes up one or takes a shorter rope. 36 is the
## sport's top speed.
## After changing these or the ride, run tools/find_obstacle_spots.gd.
@export var speeds_mph: PackedInt32Array = [22, 24, 26, 28, 30, 32, 34, 36]
## Overdrive: faster than the sport goes. It opens only on the shortest rope, after
## a clean pass at the sport's top speed, and cannot be picked as a start. Beyond
## 58 the moment to turn gets too short to hit.
@export var overdrive_mph: PackedInt32Array = [38, 40, 42, 44, 46, 48, 50, 52, 54, 56, 58]
## The sport's rope lengths in metres, easiest first: 60, 53, 47 and 43 ft. It goes on to 12 m and beyond, but the
## ski cannot reach the buoys on those. A new length needs an entry in
## Scoring.GRADES.
@export var rope_lengths: PackedFloat32Array = [18.25, 16.0, 14.25, 13.0]

@export_group("Obstacles")
## Chance of a swimmer or shark in each pass. The first pass never has one.
@export_range(0.0, 1.0, 0.05) var obstacle_chance: float = 0.6
## From this many steps above the easiest level there may be a second one, never
## in the next gap along.
@export var second_obstacle_from_step := 6
@export_range(0.0, 1.0, 0.05) var second_obstacle_chance: float = 0.4
## How long before reaching an obstacle its warning sign may show.
@export_range(1.0, 6.0, 0.1, "suffix:s") var warning_seconds: float = 4.0

@export_group("Pacing")
## Boat travel time before the first gates, and between passes.
@export_range(3.0, 15.0, 0.5, "suffix:s") var first_approach_seconds: float = 7.0
@export_range(3.0, 15.0, 0.5, "suffix:s") var turnaround_seconds: float = 6.5
@export_range(0.5, 10.0, 0.1, "suffix:m/s²") var boat_acceleration: float = 1.6
## How fast the rope is taken in when a shorter one is picked.
@export_range(0.2, 5.0, 0.1, "suffix:m/s") var rope_take_in: float = 1.0
## From the exit gates to the choice of a harder pass.
@export_range(0.0, 4.0, 0.1, "suffix:s") var step_up_delay: float = 1.5
@export_range(0.5, 5.0, 0.1, "suffix:s") var wipeout_seconds: float = 2.4

## The speed at which the engine sound tops out.
@export var engine_top_mph := 58.0

@export_group("View")
## Metres that must fit on screen. The skier swings to about 14 m either side.
@export var view_metres := Vector2(33.6, 56.0)
## Kept clear at the bottom of the screen for the slider, in canvas pixels.
@export var slider_space := 215.0
@export_range(0.3, 1.0, 0.05) var title_zoom: float = 0.65

var state := State.TITLE
var score := 0
var speed_index := 0
var rope_index := 0
var streak := 0

var _passes := 0
var _clean_passes := 0
var _buoys := 0
var _tight := 0
var _pass_buoys := 0
var _pass_tight := 0
var _top_buoys := 0
var _top_mph := 0
var _top_rope := 0.0
var _top_step := -1
## Paid with the first clean pass, for starting above the easiest level.
var _head_start := 0
var _step_up_in := -1.0  ## Seconds until the choice comes up; negative when none is due.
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
@onready var start_screen: StartScreen = $UI/StartScreen
@onready var step_screen: StepScreen = $UI/StepScreen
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
	title.start_pressed.connect(show_setup)
	start_screen.start_chosen.connect(_on_start_chosen)
	start_screen.back_pressed.connect(show_title)
	step_screen.faster_pressed.connect(step_up.bind(false))
	step_screen.shorter_pressed.connect(step_up.bind(true))
	results.again_pressed.connect(start_run)
	results.menu_pressed.connect(show_title)
	pause_screen.resume_pressed.connect(set_paused.bind(false))
	pause_screen.restart_pressed.connect(start_run)
	pause_screen.menu_pressed.connect(show_title)

	$UI.add_child(GlyphWarmer.new())
	start_screen.speeds = speeds_mph
	start_screen.ropes = rope_lengths
	show_title()


func show_title() -> void:
	get_tree().paused = false
	_enter(State.TITLE)
	_go_to_start()
	_pilot.sloppiness = 0.4
	title.show_scores(false)
	title.refresh()
	_begin_ride()


## The demo keeps skiing behind the choice of start.
func show_setup() -> void:
	_enter(State.SETUP)
	start_screen.present(SaveData.start_mph, SaveData.start_rope)


func _on_start_chosen(new_speed: int, new_rope: int) -> void:
	SaveData.start_mph = speeds_mph[new_speed]
	SaveData.start_rope = rope_lengths[new_rope]
	SaveData.save_to_disk()
	start_run()


## Sets the level to the start last chosen, or the easiest if it is not offered.
func _go_to_start() -> void:
	speed_index = maxi(speeds_mph.find(SaveData.start_mph), 0)
	rope_index = maxi(rope_lengths.find(SaveData.start_rope), 0)
	if not ObstacleSpots.skiable(boat_mph(), rope_lengths[rope_index]):
		rope_index = 0


## Starts a run from the chosen start. Skiing again keeps it.
func start_run() -> void:
	get_tree().paused = false
	_enter(State.SKIING)
	_pilot.sloppiness = 0.0  # It now times the coaching hints.
	_go_to_start()
	_head_start = Scoring.head_start(step())
	score = 0
	streak = 0
	_passes = 0
	_clean_passes = 0
	_buoys = 0
	_tight = 0
	_top_buoys = 0
	_top_mph = boat_mph()
	_top_rope = rope_lengths[rope_index]
	_top_step = step()
	hud.reset()
	_begin_ride()
	hud.callout("HIT IT!", _level_name(), PunchText.Look.GOLD, 0.9)
	Sfx.play(&"hit_it")


func _enter(new_state: State) -> void:
	var resuming := state == State.STEPPING_UP
	state = new_state
	_state_time = 0.0
	title.visible = state == State.TITLE
	hud.visible = state in [State.SKIING, State.STEPPING_UP, State.WIPEOUT]
	hud.slider.enabled = state == State.SKIING
	start_screen.visible = state == State.SETUP
	step_screen.visible = state == State.STEPPING_UP
	results.visible = state == State.RESULTS
	pause_screen.hide()
	if state == State.TITLE or (state == State.SKIING and not resuming):
		_play_wipe()


func _begin_ride() -> void:
	_step_up_in = -1.0
	ride.boat_speed = target_speed()
	ride.rope_length = target_rope()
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
	course.sweet_spot_width = maxf(Scoring.GRADES[roundi(target_rope() * 100.0)].x, 0.3)
	course.place(entry_distance, target_speed())
	if state == State.SKIING and _passes > 0:
		_scatter_obstacles()


func _scatter_obstacles() -> void:
	if randf() >= obstacle_chance:
		return
	var mph := boat_mph()
	var rope := target_rope()
	var gap := randi_range(0, Course.BUOY_COUNT - 2)
	obstacles.add(course, gap, mph, rope)
	if step() >= second_obstacle_from_step and randf() < second_obstacle_chance:
		# Any gap but this one and its neighbours, so each has room to recover.
		var others := range(Course.BUOY_COUNT - 1).filter(func(g: int) -> bool: return absi(g - gap) > 1)
		obstacles.add(course, others.pick_random(), mph, rope)


## The boat's speed for the current level, in metres per second.
func target_speed() -> float:
	return boat_mph() * Ride.MPH


## The current level's boat speed. The overdrive speeds follow on from the sport's.
func boat_mph() -> int:
	return mph_at(speed_index)


func mph_at(index: int) -> int:
	var real := speeds_mph.size()
	return speeds_mph[index] if index < real else overdrive_mph[index - real]


func in_overdrive() -> bool:
	return speed_index >= speeds_mph.size()


func target_rope() -> float:
	return rope_lengths[rope_index]


## How many steps the current level is above the easiest one.
func step() -> int:
	return speed_index + rope_index


func _level_name() -> String:
	return "%d MPH   %s" % [boat_mph(), Arcade.feet(target_rope())]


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
	if state == State.RESULTS or state == State.STEPPING_UP:
		return
	var lean := 0.0
	match state:
		State.TITLE, State.SETUP:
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
	ride.rope_length = move_toward(ride.rope_length, target_rope(), rope_take_in * delta)
	var from := ride.skier_pos
	ride.step(delta, lean)
	if state != State.WIPEOUT:
		course.check(from, ride.skier_pos)
	if state == State.SKIING:
		obstacles.check(from, ride.skier_pos)
	if state == State.SKIING:
		_update_hint()
		if _step_up_in >= 0.0:
			_step_up_in -= delta
			if _step_up_in < 0.0:
				# Overdrive has only one way up, so there is nothing to ask.
				if can_overdrive():
					_step_up_overdrive()
				else:
					_offer_step_up()


## The slider when it is held, otherwise keys or a stick.
func player_lean() -> float:
	if hud.slider.is_held():
		return hud.slider.lean()
	return Input.get_axis(&"lean_left", &"lean_right")


func _on_gate_reached(is_exit: bool, passed: bool) -> void:
	if state == State.SKIING and passed:
		_award(Scoring.GATE_POINTS, ride.skier_pos)
		Sfx.play(&"gate")
		effects.ring(ride.skier_pos, 4.0, Arcade.GREEN)
		if not is_exit:
			hud.callout("GATES!", "", PunchText.Look.GREEN, 0.3)
	elif state == State.SKIING:
		# Costs the bonus, nothing more.
		hud.notice("MISSED THE EXIT GATE!" if is_exit else "MISSED THE START GATE!")
		Sfx.play(&"wide", 0.6)
	if is_exit:
		_finish_pass()


func _on_buoy_reached(index: int, rounded: bool, outside: float, at: Vector2) -> void:
	if rounded:
		effects.burst(at, 16, 11.0, Vector2.UP * ride.boat_speed * 0.4)
		effects.ring(at, 4.0, Arcade.YELLOW)
	if state != State.SKIING:
		return

	if rounded:
		var turn := Scoring.grade(outside, target_rope())
		streak += 1
		_buoys += 1
		_pass_buoys += 1
		if turn == Scoring.Turn.TIGHT:
			_tight += 1
			_pass_tight += 1
			_shake = maxf(_shake, 0.35)
		_award(Scoring.TURN_POINTS[turn], at)
		hud.callout((CALLS[turn] as Array).pick_random(), "", TURN_LOOKS[turn], 0.35)
		# The pitch climbs through the pass.
		Sfx.play(TURN_SOUNDS[turn], pow(2.0, index / 12.0))
		_note_top_pass()
	else:
		var near := outside > -2.5
		var remark: String = "SO CLOSE!" if near else MISS_CALLS.pick_random()
		_wipe_out("%s  MISSED BUOY %d" % [remark, index + 1])
		return
	hud.set_streak(streak)


func _on_countdown_reached(count: int) -> void:
	if state == State.SKIING:
		Sfx.play(&"click", 1.0 + 0.15 * (3 - count))


func _on_obstacle_hit(kind: Obstacles.Kind, at: Vector2) -> void:
	effects.splash(at)
	Sfx.play(&"splash")
	_wipe_out("CHOMP!  SHARK ATTACK" if kind == Obstacles.Kind.SHARK else "YOU HIT A SWIMMER!")


func _on_obstacle_dodged(_kind: Obstacles.Kind, at: Vector2) -> void:
	_award(Scoring.DODGE_POINTS, at)
	Sfx.play(&"gate", 1.2)


## The sport names a result by buoys, speed and rope, such as 4 @ 34 mph, 53 ft.
func _note_top_pass() -> void:
	if step() > _top_step or (step() == _top_step and _pass_buoys > _top_buoys):
		_top_step = step()
		_top_mph = boat_mph()
		_top_rope = target_rope()
		_top_buoys = _pass_buoys


## Reaching the exit gates means all six were rounded: a miss ends the run.
func _finish_pass() -> void:
	_passes += 1
	if state != State.SKIING:
		_begin_next_pass()
		return
	_clean_passes += 1
	var small := ""
	_award(Scoring.pass_points(_pass_tight), ride.skier_pos + Vector2(0.0, -4.0))
	if _head_start > 0:
		score += _head_start
		hud.score = score
		small = "HEAD START BONUS  +%s" % Scoring.with_commas(_head_start)
		_head_start = 0
	elif not can_step_up():
		small = "TOP LEVEL!  KEEP GOING"
	hud.callout("PERFECT PASS!" if _pass_tight == Course.BUOY_COUNT else "CLEAN PASS!",
			small, PunchText.Look.PINK, 1.1)
	Sfx.play(&"level_up")
	effects.burst(ride.skier_pos, 40, 16.0, Vector2.UP * ride.boat_speed * 0.7)
	_shake = 0.6
	if can_step_up():
		_step_up_in = step_up_delay
	else:
		_begin_next_pass()


func _begin_next_pass() -> void:
	_begin_pass(-ride.skier_pos.y + target_speed() * turnaround_seconds)


func can_go_faster() -> bool:
	return speed_index < speeds_mph.size() - 1 or can_overdrive()


## Whether the next step up in speed is an overdrive one, and open.
func can_overdrive() -> bool:
	var next := speed_index + 1
	return (rope_index == rope_lengths.size() - 1 and next >= speeds_mph.size()
			and next < speeds_mph.size() + overdrive_mph.size())


func can_go_shorter() -> bool:
	return (rope_index < rope_lengths.size() - 1
			and ObstacleSpots.skiable(boat_mph(), rope_lengths[rope_index + 1]))


func can_step_up() -> bool:
	return can_go_faster() or can_go_shorter()


## Stops the world until the player picks a faster boat or a shorter rope.
func _offer_step_up() -> void:
	_enter(State.STEPPING_UP)
	get_tree().paused = true
	Sfx.set_ride(0.0, 0.0, 1.0)
	var faster := ""
	var faster_note := "OVERDRIVE AT %s" % Arcade.feet(rope_lengths[-1])
	if can_go_faster():
		faster = "%d MPH" % mph_at(speed_index + 1)
		faster_note = "NOW %d MPH" % boat_mph()
	var shorter := ""
	var shorter_note := "SHORTEST ROPE"
	if can_go_shorter():
		shorter = Arcade.feet(rope_lengths[rope_index + 1])
		shorter_note = "NOW %s" % Arcade.feet(target_rope())
	elif rope_index < rope_lengths.size() - 1:
		shorter_note = "TOO SLOW FOR %s" % Arcade.feet(rope_lengths[rope_index + 1])
	step_screen.present(faster, faster_note, shorter, shorter_note)


func step_up(shorter: bool) -> void:
	if state != State.STEPPING_UP:
		return
	if shorter:
		rope_index += 1
	else:
		speed_index += 1
	get_tree().paused = false
	_enter(State.SKIING)
	_begin_next_pass()
	hud.pop_level()
	hud.callout("HIT IT!", _level_name(), PunchText.Look.GOLD, 0.7)
	Sfx.play(&"hit_it")


func _step_up_overdrive() -> void:
	speed_index += 1
	_begin_next_pass()
	hud.pop_level()
	hud.callout("OVERDRIVE!", "%d MPH" % boat_mph(), PunchText.Look.RED, 0.9)
	_shake = 0.6
	Sfx.play(&"hit_it")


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


## One missed buoy or one collision ends the run.
func _wipe_out(reason: String) -> void:
	_shake = 0.8
	Sfx.play(&"miss")
	_camera_y = ride.boat_pos.y
	_enter(State.WIPEOUT)
	ride.release_rope()
	hud.set_hint("")
	hud.callout("WIPEOUT!", reason, PunchText.Look.RED, 1.6)


func _finish_run() -> void:
	var run := {
		"score": score, "top_buoys": _top_buoys,
		"top_mph": _top_mph, "top_rope": _top_rope, "clean_passes": _clean_passes,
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
	hud.set_level(ride.boat_speed / Ride.MPH, target_rope(), in_overdrive())
	_update_camera(delta)
	_update_warnings()
	var moving := state == State.SKIING or state == State.WIPEOUT
	var top := engine_top_mph * Ride.MPH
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
	if state == State.TITLE or state == State.SETUP:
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
				get_viewport().set_input_as_handled()
				show_setup()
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
