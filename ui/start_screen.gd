class_name StartScreen
extends Control
## Between the title and a run: pick the boat speed and rope length to start at,
## and see what a harder start pays.

signal start_chosen(speed_index: int, rope_index: int)
signal back_pressed

const WORDS: Array[String] = ["MELLOW", "SERIOUS", "GNARLY", "INSANE"]
const WORD_LOOKS: Array[PunchText.Look] = [
	PunchText.Look.GREEN, PunchText.Look.CYAN, PunchText.Look.GOLD, PunchText.Look.RED,
]
const PIP_COLORS: Array[Color] = [Arcade.GREEN, Arcade.CYAN, Arcade.YELLOW, Arcade.RED]

## Easiest first. Set by the game.
var speeds: PackedInt32Array
var ropes: PackedFloat32Array
var speed_index := 0
var rope_index := 0

var _speed: PunchText
var _speed_small: PunchText
var _rope: PunchText
var _rope_small: PunchText
var _word: PunchText
var _bonus_label: PunchText
var _bonus: PunchText
var _note: PunchText
var _slower: Button
var _faster: Button
var _longer: Button
var _shorter: Button
var _pips: Control


func _ready() -> void:
	var shade := ColorRect.new()
	shade.color = Color(Arcade.INK, 0.9)
	add_child(shade)
	Arcade.fill_parent(shade)
	var heading := _add(PunchText.make("PICK YOUR START", 84, PunchText.Look.PINK), Rect2(-350, -600, 700, 110))
	heading.rotation = -0.04

	_add_panel(Rect2(-338, -470, 676, 226))
	_add(PunchText.make("BOAT SPEED", 36, PunchText.Look.PLAIN), Rect2(-200, -462, 400, 48))
	_speed = _add(PunchText.make("", 72, PunchText.Look.CYAN), Rect2(-140, -406, 280, 84))
	_speed_small = _add(PunchText.make("", 32, PunchText.Look.PLAIN), Rect2(-140, -316, 280, 44))
	_slower = _add_step("SLOWER", "EASIER", -1.0, -400.0, change_speed.bind(-1))
	_faster = _add_step("FASTER", "HARDER", 1.0, -400.0, change_speed.bind(1))

	_add_panel(Rect2(-338, -218, 676, 226))
	_add(PunchText.make("ROPE LENGTH", 36, PunchText.Look.PLAIN), Rect2(-200, -210, 400, 48))
	_rope = _add(PunchText.make("", 72, PunchText.Look.CYAN), Rect2(-140, -154, 280, 84))
	_rope_small = _add(PunchText.make("", 32, PunchText.Look.PLAIN), Rect2(-140, -64, 280, 44))
	_longer = _add_step("LONGER", "EASIER", -1.0, -148.0, change_rope.bind(-1))
	_shorter = _add_step("SHORTER", "HARDER", 1.0, -148.0, change_rope.bind(1))
	_note = _add(PunchText.make("", 26, PunchText.Look.PLAIN), Rect2(-340, 14, 680, 38))
	_note.extrude = false

	_word = _add(PunchText.make("", 48, PunchText.Look.GREEN), Rect2(-340, 56, 680, 62))
	_pips = Control.new()
	_pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pips)
	Arcade.place(_pips, Vector2(0.5, 0.5), Rect2(-338, 122, 676, 34))
	_pips.draw.connect(_draw_pips)
	_bonus_label = _add(PunchText.make("", 32, PunchText.Look.PLAIN), Rect2(-340, 172, 680, 44))
	_bonus = _add(PunchText.make("", 96, PunchText.Look.GOLD), Rect2(-340, 214, 680, 112))

	_add_button("SKI!", 72, Arcade.PINK, Rect2(-230, 346, 460, 116), start)
	_add_button("BACK", 38, Arcade.PURPLE, Rect2(-120, 494, 240, 76), func() -> void: back_pressed.emit())


func _add(made: PunchText, box: Rect2) -> PunchText:
	add_child(made)
	Arcade.place(made, Vector2(0.5, 0.5), box)
	return made


func _add_panel(box: Rect2) -> void:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", Arcade.panel(Arcade.INK, Arcade.CYAN, 0.0))
	add_child(panel)
	Arcade.place(panel, Vector2(0.5, 0.5), box)


func _add_button(text: String, font_size: int, fill: Color, box: Rect2, on_press: Callable) -> Button:
	var made := Arcade.button(text, font_size, fill, on_press)
	add_child(made)
	Arcade.place(made, Vector2(0.5, 0.5), box)
	return made


## A button either side of a value, with what it does to the difficulty below.
func _add_step(text: String, effect: String, side: float, top: float, on_press: Callable) -> Button:
	var harder := side > 0.0
	var made := _add_button(text, 30, Arcade.ORANGE if harder else Arcade.PURPLE,
			Rect2(side * 235.0 - 84.0, top, 168, 88), on_press)
	_add(PunchText.make(effect, 30, PunchText.Look.RED if harder else PunchText.Look.GREEN),
			Rect2(side * 235.0 - 84.0, top + 94.0, 168, 42))
	return made


## Opens at the last start chosen, or the nearest one that is still offered.
func present(kmh: int, rope: float) -> void:
	speed_index = maxi(speeds.find(kmh), 0)
	rope_index = maxi(ropes.find(rope), 0)
	_fit_rope()
	_note.text = ""
	_refresh()


func change_speed(by: int) -> void:
	speed_index = clampi(speed_index + by, 0, speeds.size() - 1)
	var had := rope_index
	_fit_rope()
	_note.text = "TOO SLOW FOR THAT ROPE, SO IT GOT LONGER" if rope_index != had else ""
	_refresh()


func change_rope(by: int) -> void:
	var wanted := clampi(rope_index + by, 0, ropes.size() - 1)
	_note.text = ""
	if ObstacleSpots.skiable(speeds[speed_index], ropes[wanted]):
		rope_index = wanted
	_refresh()


func start() -> void:
	start_chosen.emit(speed_index, rope_index)


## The boat has to be fast enough to swing the skier out to the buoys.
func _fit_rope() -> void:
	while rope_index > 0 and not ObstacleSpots.skiable(speeds[speed_index], ropes[rope_index]):
		rope_index -= 1


func _steps() -> int:
	return speed_index + rope_index


func _most_steps() -> int:
	return speeds.size() + ropes.size() - 2


func _band(step: int) -> int:
	return mini(step * WORDS.size() / (_most_steps() + 1), WORDS.size() - 1)


func _refresh() -> void:
	var kmh := speeds[speed_index]
	_speed.text = "%d KM/H" % kmh
	_speed_small.text = "%d MPH" % Arcade.mph(kmh)
	_rope.text = Arcade.metres(ropes[rope_index])
	_rope_small.text = Arcade.feet_off(ropes[rope_index])
	_slower.disabled = speed_index == 0
	_faster.disabled = speed_index == speeds.size() - 1
	_longer.disabled = rope_index == 0
	var at_shortest := rope_index == ropes.size() - 1
	var too_slow := not at_shortest and not ObstacleSpots.skiable(kmh, ropes[rope_index + 1])
	_shorter.disabled = at_shortest or too_slow
	if too_slow and _note.text.is_empty():
		_note.text = "%s NEEDS A FASTER BOAT" % Arcade.metres(ropes[rope_index + 1])

	_word.text = "DIFFICULTY: %s" % WORDS[_band(_steps())]
	_word.look = WORD_LOOKS[_band(_steps())]
	_pips.queue_redraw()
	_bonus_label.text = "BONUS FOR A CLEAN FIRST PASS" if _steps() > 0 else "START HARDER TO EARN A BONUS"
	_bonus.text = "+" + Scoring.with_commas(Scoring.head_start(_steps())) if _steps() > 0 else "NO BONUS"


func _draw_pips() -> void:
	var count := _most_steps() + 1
	var pitch := _pips.size.x / count
	for i in count:
		var box := Rect2(i * pitch + 3.0, 0.0, pitch - 6.0, _pips.size.y)
		_pips.draw_rect(box, PIP_COLORS[_band(i)] if i <= _steps() else Color(1.0, 1.0, 1.0, 0.16))


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var handled := true
	if event.is_action_pressed(&"ui_accept"):
		start()
	elif event.is_action_pressed(&"ui_cancel"):
		back_pressed.emit()
	elif event.is_action_pressed(&"lean_left"):
		change_speed(-1)
	elif event.is_action_pressed(&"lean_right"):
		change_speed(1)
	elif event.is_action_pressed(&"ui_down"):
		change_rope(-1)
	elif event.is_action_pressed(&"ui_up"):
		change_rope(1)
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()
