extends SceneTree
## Headless checks. Run from the project folder:
##     godot --headless --path . -s tests/run_tests.gd
## Exits with 1 if anything fails. Uses its own save file, never the real one.

const TICK := 1.0 / 60.0
const TEST_SAVE := "user://test_save.cfg"
const SECTIONS := 6
## Game.State values.
const TITLE := 0
const SETUP := 1
const SKIING := 2
const STEPPING_UP := 3
const RESULTS := 5

const SPEEDS: PackedInt32Array = [22, 24, 26, 28, 30, 32, 34, 36]
const OVERDRIVE: PackedInt32Array = [38, 40, 42, 44, 46, 48, 50, 52, 54, 56, 58]
const ROPES: PackedFloat32Array = [18.25, 16.0, 14.25, 13.0]
const Finder := preload("res://tools/find_obstacle_spots.gd")

var _failures := 0
var _sections_done := 0


func _initialize() -> void:
	# Autoload names are not known while a -s script compiles, so fetch by path.
	var save := root.get_node("SaveData")
	save.path = TEST_SAVE
	_test_course_is_skiable()
	_test_judging()
	_test_obstacles()
	_test_scoring()
	_test_save(save)
	await _test_game_loop(save)
	# A script error abandons its function, which must not look like a pass.
	_check(_sections_done == SECTIONS, "every section ran to its end")
	DirAccess.remove_absolute(TEST_SAVE)
	print("FAILED: %d" % _failures if _failures > 0 else "All tests passed")
	quit(1 if _failures > 0 else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		printerr("  FAIL: ", what)


## The autopilot rounds every buoy on every level the game offers.
func _test_course_is_skiable() -> void:
	print("Course is skiable on every level")
	for rope in ROPES:
		_check(ObstacleSpots.skiable(SPEEDS[-1], rope), "%.2f m is offered at top speed" % rope)
		for mph in SPEEDS:
			if ObstacleSpots.skiable(mph, rope):
				_ski_level(mph, rope)
	for mph in OVERDRIVE:
		_check(ObstacleSpots.skiable(mph, ROPES[-1]), "%d mph overdrive is offered" % mph)
		_ski_level(mph, ROPES[-1])
	_sections_done += 1


func _ski_level(mph: int, rope: float) -> void:
	var ride: Ride = (load("res://ride.tscn") as PackedScene).instantiate()
	var course := Course.new()
	var pilot := Autopilot.new()
	var widths: Array[String] = []
	var counts := [0, 0, 0]
	course.gate_reached.connect(func(_exit: bool, passed: bool) -> void: counts[1] += int(passed))
	course.buoy_reached.connect(func(_i: int, rounded: bool, outside: float, _at: Vector2) -> void:
		widths.append("%.1f" % outside)
		counts[0] += int(rounded)
		counts[2] += int(Scoring.grade(outside, rope) != Scoring.Turn.WIDE))
	ride.boat_speed = mph * Ride.MPH
	ride.rope_length = rope
	ride.reset()
	course.place(ride.rope_length + ride.boat_speed * 7.0, ride.boat_speed)
	while -ride.skier_pos.y < course.exit_distance() + 5.0:
		var from := ride.skier_pos
		ride.step(TICK, pilot.lean(ride, course))
		course.check(from, ride.skier_pos)
	print("  %2d mph, %5.2f m: metres outside each buoy %s" % [mph, rope, " ".join(widths)])
	var level := "%d mph, %.2f m" % [mph, rope]
	_check(counts[0] == Course.BUOY_COUNT, level + " rounds all six")
	_check(counts[1] == 2, level + " makes both gates")
	_check(counts[2] == Course.BUOY_COUNT, level + " can be skied with no wide turns")
	ride.free()
	course.free()


func _test_judging() -> void:
	print("Judging")
	var course := Course.new()
	var log: Array = []
	course.gate_reached.connect(func(is_exit: bool, passed: bool) -> void: log.append([is_exit, passed]))
	course.buoy_reached.connect(func(i: int, rounded: bool, _o: float, _p: Vector2) -> void: log.append([i, rounded]))
	course.place(100.0)
	_check(is_equal_approx(course.length(), 259.0), "course is 259 m long")
	course.check(Vector2(0, -99), Vector2(0, -101))
	_check(log == [[false, true]], "straight through the entry gates")
	log.clear()
	course.check(Vector2(12, -126), Vector2(12, -128))
	_check(log == [[0, true]], "buoy 1 rounded on the right")
	log.clear()
	course.check(Vector2(12, -167), Vector2(12, -169))
	_check(log == [[1, false]], "buoy 2 missed from the wrong side")
	log.clear()
	course.check(Vector2(10, -200), Vector2(10, -400))
	_check(log.size() == 5, "one long tick still judges everything it passed")
	course.free()
	_sections_done += 1


## Every spot an obstacle can take still leaves a way round it on today's ride.
func _test_obstacles() -> void:
	print("Obstacles")
	for level: Vector2i in ObstacleSpots.SPOTS:
		var mph := level.x
		var paths: Array[PackedVector2Array] = []
		for step in 65:
			paths.append(Finder.ski_gap(mph, level.y / 100.0, -16.0 + step * Finder.SWAP_STEP))
		var tightest := INF
		for spot: Vector2 in ObstacleSpots.SPOTS[level]:
			var clear: Array[bool] = []
			for path in paths:
				clear.append(not path.is_empty() and Finder.clears(path, spot))
			tightest = minf(tightest, Finder.seconds(Finder.longest_run(clear), mph))
		_check(tightest >= Finder.MIN_WINDOW, "%s obstacles can be avoided (rerun the spot finder)" % level)

	var course := Course.new()
	course.place(100.0)
	var obstacles := Obstacles.new()
	var log: Array[String] = []
	obstacles.hit.connect(func(_k: Obstacles.Kind, _at: Vector2) -> void: log.append("hit"))
	obstacles.dodged.connect(func(_k: Obstacles.Kind, _at: Vector2) -> void: log.append("dodged"))
	for offset: float in [0.0, 3.0, 9.0]:
		obstacles.clear()
		obstacles.add(course, 1, 36, 16.0)
		var one: Obstacles.Obstacle = obstacles.active[0]
		one.kind = Obstacles.Kind.SWIMMER
		_check(one.home.y < -course.buoy_distance(1) and one.home.y > -course.buoy_distance(2), "sits between its buoys")
		obstacles.check(one.home + Vector2(offset, 9.0), one.home + Vector2(offset, -9.0))
	_check(" ".join(log) == "hit dodged", "struck, dodged, and too far away to count")
	course.free()
	obstacles.free()
	_sections_done += 1


func _test_scoring() -> void:
	print("Scoring")
	for rope in ROPES:
		var limits: Vector2 = Scoring.GRADES[roundi(rope * 100.0)]
		_check(Scoring.grade(limits.x - 0.01, rope) == Scoring.Turn.TIGHT, "close is tight")
		_check(Scoring.grade(limits.y + 0.01, rope) == Scoring.Turn.WIDE, "far is wide")
	_check(Scoring.average_pass() == 2500, "an average pass is 2,500")
	_check(Scoring.head_start(0) == 0 and Scoring.head_start(4) == 10000, "each step up is worth one pass")
	_check(Scoring.with_commas(1234567) == "1,234,567", "commas")
	_check(Scoring.with_commas(120) == "120", "no comma under a thousand")
	_sections_done += 1


func _test_save(save: Node) -> void:
	print("Best scores")
	DirAccess.remove_absolute(TEST_SAVE)
	save.load_from_disk()
	for score: int in [500, 900, 100, 700, 300, 800]:
		save.record_run({"score": score, "top_buoys": 3, "top_mph": 30, "top_rope": 16.0, "clean_passes": 0})
	_check(save.top_runs.size() == 5, "keeps five runs")
	save.load_from_disk()
	_check(save.best_score() == 900, "best survives a reload")
	_check(int(save.top_runs[4]["score"]) == 300, "sorted, lowest dropped")
	var run := {"score": 0, "top_buoys": 0, "top_mph": 36, "top_rope": 16.0, "clean_passes": 0}
	_check(save.record_run(run) == -1, "a zero is not a high score")
	_sections_done += 1


## The real scene: choose a start, ski a clean pass on the autopilot, pick a
## shorter rope, ski that too, then stop steering and check that the first
## missed buoy ends the run and saves it.
func _test_game_loop(save: Node) -> void:
	print("Game loop")
	DirAccess.remove_absolute(TEST_SAVE)
	save.load_from_disk()
	# Untyped: naming the Game class here would compile game.gd before the
	# autoloads it uses exist.
	var game: Variant = (load("res://game.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)  # Stepped by hand below, so it runs flat out.
	_check(game.state == TITLE, "opens on the title")
	_check(game.speeds_mph == SPEEDS and game.overdrive_mph == OVERDRIVE and game.rope_lengths == ROPES, "the tests cover the game's levels")
	game.obstacle_chance = 0.0
	game.show_setup()
	_check(game.state == SETUP and game.start_screen.visible, "SKI! asks for a start")
	game.start_screen.present(26, 16.0)
	game.start_screen.change_speed(1)
	game.start_screen.start()
	_check(game.state == SKIING and game.speed_index == 3 and game.rope_index == 1, "starts where chosen")
	_check(save.start_mph == 28 and save.start_rope == 16.0, "remembers the start")

	var pilot := Autopilot.new()
	_ski_until_state(game, pilot, STEPPING_UP)
	_check(game.state == STEPPING_UP and paused, "a clean pass stops for a choice")
	_check(game.score >= Scoring.head_start(4) + 2500 - 300, "the first clean pass pays the head start")
	var after_first: int = game.score
	game.step_up(true)
	_check(game.state == SKIING and not paused and game.speed_index == 3 and game.rope_index == 2, "the rope is one shorter")
	_ski_until_state(game, pilot, STEPPING_UP)
	_check(is_equal_approx(game.ride.rope_length, 14.25), "the rope was taken in")
	_check(game.score - after_first < Scoring.head_start(2), "the head start is paid once")
	game.step_up(false)
	_check(game.speed_index == 4 and game.rope_index == 2, "the boat is one step faster")
	_ski_until_state(game, null, RESULTS)
	_check(game.state == RESULTS, "one missed buoy ends the run")
	_check(save.best_score() == game.score and game.score > 0, "the score is saved")

	game.start_run()
	_check(game.score == 0 and game.speed_index == 3 and game.rope_index == 1, "ski again keeps the start")
	_ski_until_state(game, null, RESULTS)
	_check(game.score < Scoring.head_start(1), "a miss on the first pass pays no head start")

	save.start_mph = SPEEDS[-1]
	save.start_rope = ROPES[-1]
	game.start_run()
	game.step_screen.hide()
	var asked := false
	for i in 60 * 60 * 6:
		_steer(pilot.lean(game.ride, game.course))
		game._physics_process(TICK)
		asked = asked or game.state == STEPPING_UP
		if game.state != SKIING or game._clean_passes > OVERDRIVE.size() + 1:
			break
	_check(game.state == SKIING and not asked, "overdrive speeds up without asking")
	_check(game.boat_mph() == OVERDRIVE[-1] and not game.can_step_up(), "and stops at its top speed")
	game.speed_index = SPEEDS.size() - 1
	game.rope_index = 2
	_check(not game.can_overdrive() and not game.can_go_faster(), "overdrive needs the shortest rope")
	_steer(0.0)
	game.queue_free()
	await process_frame
	_sections_done += 1


## Skis with the pilot, or hands off without one, until the state comes up.
func _ski_until_state(game: Variant, pilot: Autopilot, wanted: int) -> void:
	for i in 60 * 60:
		_steer(pilot.lean(game.ride, game.course) if pilot else 0.0)
		game._physics_process(TICK)
		if game.state == wanted or game.state == RESULTS:
			break
	_steer(0.0)


func _steer(lean: float) -> void:
	for side: Array in [[&"lean_left", -lean], [&"lean_right", lean]]:
		if side[1] > 0.0:
			Input.action_press(side[0], side[1])
		else:
			Input.action_release(side[0])
