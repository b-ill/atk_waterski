class_name ResultsScreen
extends Control
## End of a run: the score counts up, then where it landed.

signal again_pressed
signal menu_pressed

const LINES := 4

var _heading: PunchText
var _score: PunchText
var _verdict: PunchText
var _lines: Array[PunchText] = []
var _target := 0
var _shown := 0.0
var _place := -1
var _verdict_due := false
var _time := 0.0


func _ready() -> void:
	var shade := ColorRect.new()
	shade.color = Color(Arcade.INK, 0.8)
	add_child(shade)
	Arcade.fill_parent(shade)
	_heading = _add(PunchText.make("RUN OVER", 110, PunchText.Look.PINK), Rect2(-350, -520, 700, 150))
	_heading.rotation = -0.06
	_score = _add(PunchText.make("0", 150, PunchText.Look.GOLD), Rect2(-350, -360, 700, 180))
	_verdict = _add(PunchText.make("", 60, PunchText.Look.GREEN), Rect2(-350, -180, 700, 84))
	for i in LINES:
		_lines.append(_add(PunchText.make("", 40, PunchText.Look.PLAIN), Rect2(-340, -76 + i * 62, 680, 54)))
	_lines[0].look = PunchText.Look.CYAN
	_add_button("SKI AGAIN", 62, Arcade.PINK, Rect2(-250, 220, 500, 118), func() -> void: again_pressed.emit())
	_add_button("MENU", 44, Arcade.PURPLE, Rect2(-150, 372, 300, 88), func() -> void: menu_pressed.emit())


func _add(made: PunchText, box: Rect2) -> PunchText:
	add_child(made)
	Arcade.place(made, Vector2(0.5, 0.5), box)
	return made


func _add_button(text: String, font_size: int, fill: Color, box: Rect2, on_press: Callable) -> void:
	var made := Arcade.button(text, font_size, fill, on_press)
	add_child(made)
	Arcade.place(made, Vector2(0.5, 0.5), box)


## `run` is the saved record plus the extras "buoys" and "tight".
func present(run: Dictionary, place: int, beat_start_best: bool) -> void:
	_target = run["score"]
	_shown = 0.0
	_place = place
	_verdict_due = true
	_verdict.hide()
	_verdict.set_shine(0.0)
	_verdict.look = PunchText.Look.GREEN
	if place == 0:
		_verdict.text = "NEW HIGH SCORE!"
	elif beat_start_best:
		_verdict.text = "BEST FROM %d KM/H!" % run["start_kmh"]
	elif place > 0:
		_verdict.text = "NUMBER %d ON YOUR LIST" % (place + 1)
	else:
		_verdict.text = "BEST IS %s" % Scoring.with_commas(SaveData.best_score())
	_lines[0].text = "TOP PASS   %d @ %d KM/H" % [run["top_buoys"], run["top_kmh"]]
	_lines[1].text = "BUOYS ROUNDED   %d" % run["buoys"]
	_lines[2].text = "TIGHT TURNS   %d" % run["tight"]
	_lines[3].text = "CLEAN PASSES   %d" % run["clean_passes"]
	_heading.punch(2.5)
	show()


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	_shown = move_toward(_shown, _target, maxf(_target / 1.1, 100.0) * delta)
	_score.text = Scoring.with_commas(roundi(_shown))
	if _verdict_due and is_equal_approx(_shown, _target):
		_verdict_due = false
		_score.punch(1.35)
		_verdict.punch(2.5)
		if _place == 0:
			_verdict.set_shine(1.0)
			Sfx.play(&"high_score")
		else:
			Sfx.play(&"gate")
	if _place == 0 and not _verdict_due:
		var looks: Array[PunchText.Look] = [PunchText.Look.GREEN, PunchText.Look.GOLD, PunchText.Look.CYAN]
		var wanted := looks[int(_time * 6.0) % 3]
		if _verdict.look != wanted:
			_verdict.look = wanted
