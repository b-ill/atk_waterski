class_name TitleScreen
extends Control
## Logo, best score, SKI! The autopilot skis underneath.

signal start_pressed

var _logo: Array[PunchText] = []
var _best_score: PunchText
var _best_pass: PunchText
var _prompt: PunchText
var _scores: ColorRect
var _rows: Array[PunchText] = []
var _mute: Button
var _time := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var backdrop := ColorRect.new()
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var burst := ShaderMaterial.new()
	burst.shader = preload("res://ui/sunburst.gdshader")
	backdrop.material = burst
	add_child(backdrop)
	backdrop.anchor_right = 1.0
	backdrop.anchor_bottom = 0.43
	backdrop.resized.connect(func() -> void: burst.set_shader_parameter("pixel_size", backdrop.size))
	burst.set_shader_parameter("pixel_size", backdrop.size)

	_logo.append(_add(PunchText.make("ATK", 230, PunchText.Look.GOLD), 0.0, Rect2(-350, 66, 700, 200)))
	_logo.append(_add(PunchText.make("WATERSKI", 140, PunchText.Look.PINK), 0.0, Rect2(-355, 238, 710, 150)))
	_logo.append(_add(PunchText.make("SIX BUOYS. NO MERCY.", 44, PunchText.Look.CYAN), 0.0, Rect2(-350, 385, 700, 60)))
	for part in _logo:
		part.set_shine(0.8)
		part.rotation = -0.07

	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", Arcade.panel(Color(Arcade.INK, 0.82), Arcade.CYAN, 0.06))
	add_child(panel)
	Arcade.place(panel, Vector2(0.5, 1.0), Rect2(-322, -560, 644, 236))
	_add(PunchText.make("HIGH SCORE", 36, PunchText.Look.PLAIN), 1.0, Rect2(-300, -548, 600, 48))
	_best_score = _add(PunchText.make("", 104, PunchText.Look.GOLD), 1.0, Rect2(-300, -500, 600, 112))
	_best_pass = _add(PunchText.make("", 34, PunchText.Look.CYAN), 1.0, Rect2(-300, -386, 600, 46))

	_add_button("SKI!", 78, Arcade.PINK, Rect2(-230, -298, 460, 124), func() -> void: start_pressed.emit())
	_add_button("BEST SCORES", 34, Arcade.PURPLE, Rect2(-322, -140, 380, 76), show_scores.bind(true))
	_mute = _add_button("", 34, Arcade.PURPLE, Rect2(90, -140, 232, 76), _toggle_mute)
	_prompt = _add(PunchText.make("", 24, PunchText.Look.PLAIN), 1.0, Rect2(-350, -50, 700, 34))
	_prompt.extrude = false

	var version := PunchText.make("V" + str(ProjectSettings.get_setting("application/config/version")), 22, PunchText.Look.PLAIN)
	version.extrude = false
	version.modulate.a = 0.75
	add_child(version)
	Arcade.place(version, Vector2(1.0, 0.0), Rect2(-100, 12, 90, 30))

	_build_scores()
	refresh()


func _add(made: PunchText, anchor_y: float, box: Rect2) -> PunchText:
	add_child(made)
	Arcade.place(made, Vector2(0.5, anchor_y), box)
	return made


func _add_button(text: String, font_size: int, fill: Color, box: Rect2, on_press: Callable) -> Button:
	var made := Arcade.button(text, font_size, fill, on_press)
	add_child(made)
	Arcade.place(made, Vector2(0.5, 1.0), box)
	return made


func _build_scores() -> void:
	_scores = ColorRect.new()
	_scores.color = Color(Arcade.INK, 0.93)
	add_child(_scores)
	Arcade.fill_parent(_scores)
	var heading := PunchText.make("BEST SCORES", 92, PunchText.Look.GOLD)
	_scores.add_child(heading)
	Arcade.place(heading, Vector2(0.5, 0.5), Rect2(-350, -480, 700, 120))
	heading.rotation = -0.05
	var looks: Array[PunchText.Look] = [PunchText.Look.GOLD, PunchText.Look.PINK, PunchText.Look.CYAN]
	for i in SaveData.TOP_RUNS_KEPT:
		var line := PunchText.make("", 58, looks[mini(i, 2)])
		var detail := PunchText.make("", 27, PunchText.Look.PLAIN)
		detail.extrude = false
		_scores.add_child(line)
		_scores.add_child(detail)
		Arcade.place(line, Vector2(0.5, 0.5), Rect2(-340, -320 + i * 122, 680, 70))
		Arcade.place(detail, Vector2(0.5, 0.5), Rect2(-340, -254 + i * 122, 680, 36))
		_rows.append(line)
		_rows.append(detail)
	var back := Arcade.button("BACK", 48, Arcade.PINK, show_scores.bind(false))
	_scores.add_child(back)
	Arcade.place(back, Vector2(0.5, 0.5), Rect2(-150, 350, 300, 96))
	_scores.hide()


func show_scores(on: bool) -> void:
	for i in SaveData.TOP_RUNS_KEPT:
		_rows[i * 2].text = "%d.  ---" % (i + 1)
		_rows[i * 2 + 1].text = ""
		if i < SaveData.top_runs.size():
			var run := SaveData.top_runs[i]
			_rows[i * 2].text = "%d.  %s" % [i + 1, Scoring.with_commas(run["score"])]
			_rows[i * 2 + 1].text = "TOP PASS %d @ %d KM/H, %s     CLEAN PASSES %d" % [
				run["top_buoys"], run["top_kmh"], Arcade.metres(run["top_rope"]), run["clean_passes"],
			]
	_scores.visible = on


func scores_open() -> bool:
	return _scores.visible


func refresh() -> void:
	_best_score.text = Scoring.with_commas(SaveData.best_score())
	if SaveData.top_runs.is_empty():
		_best_pass.text = "PICK YOUR SPEED AND ROPE"
	else:
		var run := SaveData.top_runs[0]
		_best_pass.text = "TOP PASS  %d @ %d KM/H, %s" % [run["top_buoys"], run["top_kmh"], Arcade.metres(run["top_rope"])]
	_mute.text = "SOUND OFF" if SaveData.muted else "SOUND ON"
	var touch := OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
	_prompt.text = "SLIDE THE HANDLE TO LEAN" if touch else "ARROWS OR A / D TO LEAN     ENTER TO SKI     P TO PAUSE"


func _toggle_mute() -> void:
	Sfx.toggle_mute()
	refresh()


func _process(delta: float) -> void:
	_time += delta
	for i in _logo.size():
		_logo[i].scale = Vector2.ONE * (1.0 + 0.025 * sin(_time * 4.4 - i * 0.8))
