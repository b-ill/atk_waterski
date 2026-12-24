class_name PauseScreen
extends Control
## Shown while the tree is paused, so it has to keep processing itself.

signal resume_pressed
signal restart_pressed
signal menu_pressed

var _mute: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var shade := ColorRect.new()
	shade.color = Color(Arcade.INK, 0.8)
	add_child(shade)
	Arcade.fill_parent(shade)
	var heading := PunchText.make("PAUSED", 130, PunchText.Look.CYAN)
	add_child(heading)
	Arcade.place(heading, Vector2(0.5, 0.5), Rect2(-350, -400, 700, 170))
	heading.rotation = -0.06
	_add_button("KEEP SKIING", 56, Arcade.PINK, -160.0, func() -> void: resume_pressed.emit())
	_add_button("RESTART", 44, Arcade.ORANGE, -30.0, func() -> void: restart_pressed.emit())
	_mute = _add_button("", 44, Arcade.PURPLE, 100.0, _toggle_mute)
	_add_button("MENU", 44, Arcade.PURPLE, 230.0, func() -> void: menu_pressed.emit())
	visibility_changed.connect(_refresh)
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_accept")):
		get_viewport().set_input_as_handled()
		resume_pressed.emit()


func _add_button(text: String, font_size: int, fill: Color, top: float, on_press: Callable) -> Button:
	var made := Arcade.button(text, font_size, fill, on_press)
	add_child(made)
	Arcade.place(made, Vector2(0.5, 0.5), Rect2(-240, top, 480, 96))
	return made


func _toggle_mute() -> void:
	Sfx.toggle_mute()
	_refresh()


func _refresh() -> void:
	_mute.text = "SOUND OFF" if SaveData.muted else "SOUND ON"
