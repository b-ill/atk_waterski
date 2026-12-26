extends SceneTree
## Headless checks. Run from the project folder:
##     godot --headless --path . -s tests/run_tests.gd
## Exits with 1 if anything fails. Uses its own save file, never the real one.

const TICK := 1.0 / 60.0
const TEST_SAVE := "user://test_save.cfg"
const SECTIONS := 6
## Game.State values.
const TITLE := 0
const RESULTS := 3

const SPEEDS: PackedInt32Array = [46, 58, 70, 82, 94, 100]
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


## The autopilot rounds every buoy at every boat speed on the tuned ride.
func _test_course_is_skiable() -> void:
	print("Course is skiable at every speed")
	for kmh in SPEEDS:
		var ride: Ride = (load("res://ride.tscn") as PackedScene).instantiate()
		var course := Course.new()
		var pilot := Autopilot.new()
		var widths: Array[String] = []
		var rounded_count := [0]
		course.buoy_reached.connect(func(_i: int, rounded: bool, outside: float, _at: Vector2) -> void:
			widths.append("%.1f" % outside)
			rounded_count[0] += int(rounded))
		ride.boat_speed = kmh / 3.6
		ride.reset()
		course.place(ride.rope_length + ride.boat_speed * 7.0, ride.boat_speed)
		while -ride.skier_pos.y < course.exit_distance() + 5.0:
			var from := ride.skier_pos
			ride.step(TICK, pilot.lean(ride, course))
			course.check(from, ride.skier_pos)
		print("  %3d km/h: metres outside each buoy %s" % [kmh, " ".join(widths)])
		_check(rounded_count[0] == Course.BUOY_COUNT, "%d km/h rounds all six" % kmh)
		ride.free()
		course.free()
	_sections_done += 1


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
	for kmh in SPEEDS:
		var paths: Array[PackedVector2Array] = []
		for step in 65:
			paths.append(Finder.ski_gap(kmh, -16.0 + step * Finder.SWAP_STEP))
		var tightest := INF
		for spot: Vector2 in ObstacleSpots.SPOTS.get(kmh, []):
			var clear: Array[bool] = []
			for path in paths:
				clear.append(not path.is_empty() and Finder.clears(path, spot))
			tightest = minf(tightest, Finder.seconds(Finder.longest_run(clear), kmh))
		print("  %3d km/h: %d spots, least leeway %.2f s" % [kmh, ObstacleSpots.SPOTS[kmh].size(), tightest])
		_check(tightest >= Finder.MIN_WINDOW, "%d km/h obstacles can be avoided (rerun the spot finder)" % kmh)

	var course := Course.new()
	course.place(100.0)
	var obstacles := Obstacles.new()
	var log: Array[String] = []
	obstacles.hit.connect(func(_k: Obstacles.Kind, _at: Vector2) -> void: log.append("hit"))
	obstacles.dodged.connect(func(_k: Obstacles.Kind, _at: Vector2) -> void: log.append("dodged"))
	for offset: float in [0.0, 3.0, 9.0]:
		obstacles.clear()
		obstacles.add(course, 1, 58)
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
	_check(Scoring.grade(0.2) == Scoring.Turn.TIGHT, "close is tight")
	_check(Scoring.grade(3.0) == Scoring.Turn.WIDE, "far is wide")
	var last := 0
	for kmh in SPEEDS:
		var points := Scoring.buoy_points(Scoring.Turn.GOOD, 0, kmh)
		_check(points > last, "a faster boat is worth more")
		last = points
	_check(Scoring.multiplier(46) == 1 and Scoring.multiplier(58) == 3 and Scoring.multiplier(100) == 10, "multipliers")
	_check(Scoring.with_commas(1234567) == "1,234,567", "commas")
	_check(Scoring.with_commas(120) == "120", "no comma under a thousand")
	_sections_done += 1


func _test_save(save: Node) -> void:
	print("Best scores")
	DirAccess.remove_absolute(TEST_SAVE)
	save.load_from_disk()
	for score: int in [500, 900, 100, 700, 300, 800]:
		save.record_run({"score": score, "top_buoys": 3, "top_kmh": 49, "clean_passes": 0})
	_check(save.top_runs.size() == 5, "keeps five runs")
	save.load_from_disk()
	_check(save.best_score() == 900, "best survives a reload")
	_check(int(save.top_runs[4]["score"]) == 300, "sorted, lowest dropped")
	var run := {"score": 0, "top_buoys": 0, "top_kmh": 58, "clean_passes": 0}
	_check(save.record_run(run) == -1, "a zero is not a high score")
	_sections_done += 1


## The real scene: start, ski a clean pass on the autopilot, then stop steering
## and check that the first missed buoy ends the run and saves it.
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
	_check(game.speeds_kmh == SPEEDS, "the tests cover the game's speeds")
	game.obstacle_chance = 0.0
	game.start_run()
	var pilot := Autopilot.new()
	var first_speed: int = game.speed_index
	for i in 60 * 60:
		_steer(pilot.lean(game.ride, game.course) if game.speed_index == first_speed else 0.0)
		game._physics_process(TICK)
		if game.speed_index > first_speed:
			_check(game.score > 0, "points for the clean pass")
		if game.state == RESULTS:
			break
	_steer(0.0)
	_check(game.speed_index == first_speed + 1, "a clean pass speeds the boat up by one step")
	_check(game.state == RESULTS, "one missed buoy ends the run")
	_check(save.best_score() == game.score and game.score > 0, "the score is saved")
	game.start_run()
	_check(game.score == 0, "ski again starts clean")
	game.queue_free()
	await process_frame
	_sections_done += 1


func _steer(lean: float) -> void:
	for side: Array in [[&"lean_left", -lean], [&"lean_right", lean]]:
		if side[1] > 0.0:
			Input.action_press(side[0], side[1])
		else:
			Input.action_release(side[0])
