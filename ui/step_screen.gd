class_name StepScreen
extends Control
## After each clean pass: the next one is harder, and the player picks how.
## Shown while the tree is paused, so it has to keep processing itself.

signal faster_pressed
signal shorter_pressed

## Ignores keys at first: one is often still being tapped from the last buoy.
const GRACE := 0.4

var _faster: Button
var _shorter: Button
var _faster_note: PunchText
var _shorter_note: PunchText
var _marker: Panel
var _on_shorter := false
var _age := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var shade := ColorRect.new()
	shade.color = Color(Arcade.INK, 0.72)
	add_child(shade)
	Arcade.fill_parent(shade)
	var heading := PunchText.make("STEP IT UP!", 120, PunchText.Look.GOLD)
	add_child(heading)
	Arcade.place(heading, Vector2(0.5, 0.5), Rect2(-350, -330, 700, 150))
	heading.rotation = -0.05
	_marker = Panel.new()
	_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ring := Arcade.panel(Color.TRANSPARENT, Arcade.YELLOW, 0.18)
	ring.shadow_size = 0
	_marker.add_theme_stylebox_override("panel", ring)
	add_child(_marker)
	_faster = _add_choice(Arcade.PINK, -1.0, func() -> void: faster_pressed.emit())
	_shorter = _add_choice(Arcade.ORANGE, 1.0, func() -> void: shorter_pressed.emit())
	_faster_note = _add_note(-1.0)
	_shorter_note = _add_note(1.0)


func _add_choice(fill: Color, side: float, on_press: Callable) -> Button:
	var made := Arcade.button("", 46, fill, on_press)
	add_child(made)
	Arcade.place(made, Vector2(0.5, 0.5), _box(side))
	return made


func _box(side: float) -> Rect2:
	return Rect2(side * 172.0 - 152.0, -140.0, 304.0, 200.0)


func _add_note(side: float) -> PunchText:
	var made := PunchText.make("", 34, PunchText.Look.CYAN)
	add_child(made)
	Arcade.place(made, Vector2(0.5, 0.5), Rect2(side * 172.0 - 160.0, 84.0, 320.0, 48.0))
	return made


## Each option is its label and the note under it; an empty label means that way
## is closed, and the note says why.
func present(faster: String, faster_note: String, shorter: String, shorter_note: String) -> void:
	_faster.disabled = faster.is_empty()
	_shorter.disabled = shorter.is_empty()
	_faster.text = "FASTER\nBOAT" if faster.is_empty() else "FASTER\nBOAT\n" + faster
	_shorter.text = "SHORTER\nROPE" if shorter.is_empty() else "SHORTER\nROPE\n" + shorter
	_faster_note.text = faster_note
	_shorter_note.text = shorter_note
	_age = 0.0
	_mark(_faster.disabled)
	show()


func _mark(shorter: bool) -> void:
	if (_shorter if shorter else _faster).disabled:
		return
	_on_shorter = shorter
	Arcade.place(_marker, Vector2(0.5, 0.5), _box(1.0 if shorter else -1.0).grow(14.0))


func _process(delta: float) -> void:
	if visible:
		_age += delta
		_marker.modulate.a = 0.65 + 0.35 * sin(_age * 9.0)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _age < GRACE:
		return
	if event.is_action_pressed(&"lean_left"):
		_mark(false)
	elif event.is_action_pressed(&"lean_right"):
		_mark(true)
	elif event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		Sfx.play(&"click")
		(shorter_pressed if _on_shorter else faster_pressed).emit()
