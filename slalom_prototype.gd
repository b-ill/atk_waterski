extends Node2D
## Slalom feel prototype: boat on rails, skier on a rope, lean to set the edge.
##
## World units are metres; the Camera2D's zoom is the pixels-per-metre scale,
## so everything in _draw() is authored in metres. The boat travels up the
## screen (Vector2.UP), so lean left/right matches screen left/right.
##
## The skier is a hand-integrated point mass, not a physics body:
##   - the ski is a keel: little drag along it, a lot across it
##   - lean sets the ski's angle against the skier's direction of travel
##   - the rope is a one-sided distance constraint, so it can go slack

const BOAT_DIR := Vector2.UP
const GRAVITY := 9.81

@export_group("Boat")
## Metres per second. 16.1 m/s is 58 km/h (36 mph); 15.3 m/s is 55 km/h (34 mph).
@export_range(5.0, 20.0, 0.1, "suffix:m/s") var boat_speed: float = 16.1

@export_group("Rope")
## Pylon to handle. 18.25 m is the longest tournament length; 16, 14.25, 13,
## 12, 11.25, 10.75 are the shortenings.
@export_range(9.0, 23.0, 0.25, "suffix:m") var rope_length: float = 18.25

@export_group("Ski")
## How fast sideways slip across the ski dies away (1/s). Higher = harder
## edge: more pull, more speed across the wake, more slack line at the turn.
@export_range(0.0, 20.0, 0.1, "suffix:1/s") var side_grip: float = 4.0
## How fast speed along the ski dies away (1/s). Sets straight-line rope load
## and how quickly the skier slows on a slack line.
@export_range(0.0, 3.0, 0.01, "suffix:1/s") var glide_drag: float = 0.8
## Cap on the ski's angle to the boat's heading, so it can never swing round
## and point backwards. This is not the full-lean angle: that is derived from
## grip and drag, see _peak_attack_angle().
@export_range(0.0, 180.0, 0.5, "suffix:deg") var max_edge_angle_deg: float = 40.0
## How fast the ski swings toward the held direction, including through
## centre onto the other edge.
@export_range(5.0, 720.0, 5.0, "suffix:deg/s") var edge_change_rate_deg: float = 90.0
## How fast the ski comes back to straight ahead when no direction is held.
@export_range(5.0, 720.0, 5.0, "suffix:deg/s") var edge_return_rate_deg: float = 40.0

@export_group("Wake")
## Visual only: the wake does not affect the skier yet.
## Half-angle of the V the two wake crests make behind the boat.
@export_range(0.0, 20.0, 0.5, "suffix:deg") var wake_half_angle_deg: float = 4.0
## How far behind the boat the wake stays visible.
@export_range(5.0, 150.0, 1.0, "suffix:m") var wake_length: float = 15.0

@export_group("Spray")
## Spray comes from leaning into a sharp turn: it is driven by how fast the
## skier's direction of travel is swinging toward the side they are leaning,
## scaled by how deep the lean is. No spray below the start turn rate, full
## spray at the full turn rate. Cutting across the wake on a hard edge is a
## nearly straight path, so it makes none.
@export_range(-360.0, 360.0, 5.0, "suffix:deg/s") var spray_start_turn_deg: float = 50.0
@export_range(5.0, 360.0, 5.0, "suffix:deg/s") var spray_full_turn_deg: float = 120.0
## Droplets per second at full spray.
@export_range(0.0, 1000.0, 10.0, "suffix:1/s") var spray_rate: float = 400.0
## How fast full spray leaves the ski.
@export_range(0.0, 100.0, 0.5, "suffix:m/s") var spray_speed: float = 9.0
## How far either side of square-to-the-ski the droplets fan out.
@export_range(0.0, 90.0, 1.0, "suffix:deg") var spray_spread_deg: float = 8.0
@export_range(0.1, 3.0, 0.05, "suffix:s") var spray_lifetime: float = 0.9

@export_group("View")
@export_range(2.0, 40.0, 0.5, "suffix:px/m") var pixels_per_metre: float = 10.0
## Spacing of the reference lines on the water.
@export_range(1.0, 50.0, 1.0, "suffix:m") var marker_spacing: float = 10.0
@export_range(0.0, 10.0, 0.1, "suffix:s") var trail_seconds: float = 4.0

var boat_pos := Vector2.ZERO  ## The pylon; the hull is drawn around it.
var skier_pos := Vector2.ZERO
var skier_vel := Vector2.ZERO
var edge_angle := 0.0  ## Radians; positive is right. The lean input, smoothed.
var ski_heading := BOAT_DIR  ## Where the ski actually points.
var rope_taut := true
var rope_load_g := 0.0  ## Smoothed, for the readout only.

var _trail := PackedVector2Array()
var _spray_pos := PackedVector2Array()
var _spray_vel := PackedVector2Array()
var _spray_age := PackedFloat32Array()
var _spray_debt := 0.0  ## Fractional droplets carried over to the next tick.
var _turn_rate := 0.0  ## Radians per second, smoothed; positive is turning right.

@onready var camera: Camera2D = $Camera2D
@onready var readout: Label = $Hud/Readout


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.07, 0.25, 0.36))
	_ensure_action(&"lean_left", [KEY_A, KEY_LEFT], -1.0)
	_ensure_action(&"lean_right", [KEY_D, KEY_RIGHT], 1.0)
	_ensure_action(&"restart", [KEY_R], 0.0)
	_reset()


func _physics_process(delta: float) -> void:
	if Input.is_action_just_pressed(&"restart"):
		_reset()

	# Boat: constant speed on a straight line.
	var boat_vel := BOAT_DIR * boat_speed
	boat_pos += boat_vel * delta

	# Edge: input sets a target ski angle, reached at a limited rate. Holding
	# a direction drives the ski at the change rate; letting go lets it come
	# back to straight at the (slower) return rate.
	var lean := Input.get_axis(&"lean_left", &"lean_right")
	var edge_rate_deg := edge_return_rate_deg if is_zero_approx(lean) else edge_change_rate_deg
	var full_lean := _peak_attack_angle()
	edge_angle = move_toward(edge_angle, lean * full_lean, deg_to_rad(edge_rate_deg) * delta)

	# Ski heading: the edge angle is added to the direction the skier is
	# already moving, then capped against the boat's heading.
	var ski_angle := edge_angle
	if skier_vel.length() > 0.5:
		var cap := deg_to_rad(max_edge_angle_deg)
		ski_angle = clampf(BOAT_DIR.angle_to(skier_vel) + edge_angle, -cap, cap)
	ski_heading = BOAT_DIR.rotated(ski_angle)

	# Ski: split velocity into along-ski and across-ski parts and decay each.
	# Exponential decay keeps this stable for any tuning value.
	var vel_before := skier_vel
	var across := ski_heading.orthogonal()
	var glide := skier_vel.dot(ski_heading) * exp(-glide_drag * delta)
	var slip := skier_vel.dot(across) * exp(-side_grip * delta)
	skier_vel = ski_heading * glide + across * slip
	skier_pos += skier_vel * delta

	# Rope: only ever pulls. Past full length, put the skier back on the
	# circle and remove the velocity that was stretching the rope.
	var to_skier := skier_pos - boat_pos
	var distance := to_skier.length()
	var pull_g := 0.0
	rope_taut = distance >= rope_length
	if rope_taut:
		var rope_dir := to_skier / distance
		skier_pos = boat_pos + rope_dir * rope_length
		var stretch_speed := (skier_vel - boat_vel).dot(rope_dir)
		if stretch_speed > 0.0:
			skier_vel -= rope_dir * stretch_speed
			pull_g = stretch_speed / delta / GRAVITY
	rope_load_g = lerpf(rope_load_g, pull_g, 1.0 - exp(-12.0 * delta))

	# Turn rate: how fast the direction of travel swung this tick, ski and
	# rope together, smoothed so a single rope snatch doesn't register.
	var turned := 0.0
	if vel_before.length() > 0.5 and skier_vel.length() > 0.5:
		turned = vel_before.angle_to(skier_vel)
	_turn_rate = lerpf(_turn_rate, turned / delta, 1.0 - exp(-delta / 0.08))

	# Spray: only while turning toward the side being leaned on, and more of
	# it the sharper the turn and the deeper the lean. It is thrown off the
	# ski toward the outside of the turn.
	var spray_intensity := 0.0
	if full_lean > 0.0 and signf(_turn_rate) == signf(edge_angle):
		var turn_range := maxf(spray_full_turn_deg - spray_start_turn_deg, 1.0)
		var sharpness := (rad_to_deg(absf(_turn_rate)) - spray_start_turn_deg) / turn_range
		spray_intensity = clampf(sharpness, 0.0, 1.0) * minf(absf(edge_angle) / full_lean, 1.0)
	var spray_dir := ski_heading.orthogonal() * signf(_turn_rate)
	_update_spray(delta, spray_intensity, spray_dir)

	_trail.append(skier_pos)
	var max_points := int(trail_seconds * Engine.physics_ticks_per_second)
	while _trail.size() > max_points:
		_trail.remove_at(0)


func _process(_delta: float) -> void:
	camera.zoom = Vector2.ONE * pixels_per_metre
	camera.position = boat_pos - BOAT_DIR * rope_length * 0.45
	readout.text = (
		"Boat %.0f km/h    Skier %.0f km/h\n" % [boat_speed * 3.6, skier_vel.length() * 3.6]
		+ "Rope %.2f m    %s\n" % [rope_length, "load %.1f g" % rope_load_g if rope_taut else "SLACK"]
		+ "Lean %+.0f deg    Ski %+.0f deg to boat    %.1f m off centre\n" % [
			rad_to_deg(edge_angle),
			rad_to_deg(BOAT_DIR.angle_to(ski_heading)),
			skier_pos.x - boat_pos.x,
		]
		+ "Full lean %.1f deg\n" % rad_to_deg(_peak_attack_angle())
		+ "A/D or arrows: lean    R: reset"
	)
	queue_redraw()


func _draw() -> void:
	var half_view := get_viewport_rect().size / pixels_per_metre * 0.5
	var view := Rect2(camera.position - half_view, half_view * 2.0)
	var mark_color := Color(1.0, 1.0, 1.0, 0.12)

	# Reference lines fixed to the water, so speed is readable.
	var y := floorf(view.position.y / marker_spacing) * marker_spacing
	while y < view.end.y:
		draw_line(Vector2(view.position.x, y), Vector2(view.end.x, y), mark_color, 0.1)
		y += marker_spacing
	draw_line(Vector2(0.0, view.position.y), Vector2(0.0, view.end.y), mark_color, 0.1)

	_draw_wake()

	if _trail.size() >= 2:
		draw_polyline(_trail, Color(1.0, 1.0, 1.0, 0.35), 0.25)

	# Spray: droplets grow and fade over their lifetime.
	for i in _spray_age.size():
		var life := _spray_age[i] / spray_lifetime
		draw_circle(_spray_pos[i], lerpf(0.12, 0.4, life), Color(1.0, 1.0, 1.0, 0.75 * (1.0 - life)))

	var rope_color := Color(0.95, 0.85, 0.3) if rope_taut else Color(1.0, 0.35, 0.3)
	draw_line(boat_pos, skier_pos, rope_color, 0.1)

	# Boat: 6.5 m x 2.5 m hull with the pylon a little forward of centre.
	draw_rect(Rect2(boat_pos + Vector2(-1.25, -3.0), Vector2(2.5, 6.5)), Color(0.92, 0.92, 0.9))
	draw_circle(boat_pos, 0.2, Color(0.2, 0.2, 0.2))

	# Skier: the ski shows the current edge angle.
	var ski := ski_heading * 0.85
	draw_line(skier_pos - ski, skier_pos + ski, Color(0.1, 0.1, 0.1), 0.3)
	draw_circle(skier_pos, 0.4, Color(1.0, 0.45, 0.15))


## The boat's wake: a V of two crests spreading from the stern, with a strip
## of prop wash down the middle. The boat runs straight at constant speed, so
## in the boat's frame the wake is a fixed shape and needs no simulation.
func _draw_wake() -> void:
	const SEGMENTS := 24
	const STERN_OFFSET := 3.5  # Pylon to stern, matching the hull drawn in _draw().
	const HULL_HALF_WIDTH := 1.0
	const WASH_LENGTH := 5.5
	var stern := boat_pos - BOAT_DIR * STERN_OFFSET
	var back := -BOAT_DIR
	var side := BOAT_DIR.orthogonal()
	var spread := tan(deg_to_rad(wake_half_angle_deg))
	var foam := Color(1.0, 1.0, 1.0)

	for i in SEGMENTS:
		var d0 := wake_length * i / SEGMENTS
		var d1 := wake_length * (i + 1) / SEGMENTS
		var fade0 := 1.0 - d0 / wake_length
		var fade1 := 1.0 - d1 / wake_length
		var w0 := HULL_HALF_WIDTH + d0 * spread
		var w1 := HULL_HALF_WIDTH + d1 * spread
		var c0 := stern + back * d0
		var c1 := stern + back * d1

		# Flattened water between the crests.
		draw_polygon(
			PackedVector2Array([c0 - side * w0, c0 + side * w0, c1 + side * w1, c1 - side * w1]),
			PackedColorArray([
				Color(foam, 0.10 * fade0), Color(foam, 0.10 * fade0),
				Color(foam, 0.10 * fade1), Color(foam, 0.10 * fade1),
			])
		)
		# The two crests.
		var crest := Color(foam, 0.5 * (fade0 + fade1) * 0.5)
		draw_line(c0 - side * w0, c1 - side * w1, crest, 0.35)
		draw_line(c0 + side * w0, c1 + side * w1, crest, 0.35)
		# Prop wash, close to the boat only.
		if d0 < WASH_LENGTH:
			var wash := Color(foam, 0.45 * (1.0 - d0 / WASH_LENGTH))
			draw_line(c0, c1, wash, lerpf(0.7, 1.6, d0 / WASH_LENGTH))


## Ages and moves the spray droplets, then throws new ones off the ski in
## proportion to intensity (0 to 1). Droplets live in world space, so they are
## left behind as a curtain on the outside of the turn.
func _update_spray(delta: float, intensity: float, spray_dir: Vector2) -> void:
	var slow := exp(-2.5 * delta)
	var i := 0
	while i < _spray_age.size():
		_spray_age[i] = _spray_age[i] + delta
		if _spray_age[i] >= spray_lifetime:
			# Swap-remove: overwrite with the last droplet and shrink.
			var last := _spray_age.size() - 1
			_spray_pos[i] = _spray_pos[last]
			_spray_vel[i] = _spray_vel[last]
			_spray_age[i] = _spray_age[last]
			_spray_pos.resize(last)
			_spray_vel.resize(last)
			_spray_age.resize(last)
			continue
		_spray_vel[i] = _spray_vel[i] * slow
		_spray_pos[i] = _spray_pos[i] + _spray_vel[i] * delta
		i += 1

	_spray_debt += intensity * spray_rate * delta
	while _spray_debt >= 1.0:
		_spray_debt -= 1.0
		var throw_speed := spray_speed * lerpf(0.4, 1.0, intensity) * randf_range(0.5, 1.0)
		var throw_dir := spray_dir.rotated(deg_to_rad(randf_range(-spray_spread_deg, spray_spread_deg)))
		# Thrown from somewhere along the back half of the ski, straight out
		# from its edge. The droplets take none of the skier's own speed, so
		# the curtain stays square to the ski.
		_spray_pos.append(skier_pos - ski_heading * randf_range(0.0, 0.85))
		_spray_vel.append(throw_dir * throw_speed)
		_spray_age.append(0.0)
	if intensity <= 0.0:
		_spray_debt = 0.0


## The ski angle (radians, against the skier's velocity) that holds the
## skier widest. Side force grows with
## sin(a) * cos(a) and drag with side_grip * sin(a)^2 + glide_drag * cos(a)^2,
## so the widest steady position is at tan(a) = sqrt(glide_drag / side_grip).
## Past that angle the ski brakes more than it drives, so full lean stops here.
func _peak_attack_angle() -> float:
	if side_grip <= 0.0:
		return 0.0
	# Capped at 45 degrees, which is reached when drag equals grip.
	return atan(sqrt(minf(glide_drag / side_grip, 1.0)))


func _reset() -> void:
	boat_pos = Vector2.ZERO
	skier_pos = boat_pos - BOAT_DIR * rope_length
	skier_vel = BOAT_DIR * boat_speed
	edge_angle = 0.0
	ski_heading = BOAT_DIR
	rope_taut = true
	rope_load_g = 0.0
	_trail.clear()
	_spray_pos.clear()
	_spray_vel.clear()
	_spray_age.clear()
	_spray_debt = 0.0
	_turn_rate = 0.0


## Registers an input action from code if the project's Input Map doesn't
## define it. Define the same action name in Project Settings > Input Map
## later and this steps out of the way.
func _ensure_action(action: StringName, keys: Array[Key], stick_direction: float) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, 0.2)
	for key in keys:
		var key_event := InputEventKey.new()
		key_event.physical_keycode = key
		InputMap.action_add_event(action, key_event)
	if stick_direction != 0.0:
		var stick_event := InputEventJoypadMotion.new()
		stick_event.device = -1  # Any controller.
		stick_event.axis = JOY_AXIS_LEFT_X
		stick_event.axis_value = stick_direction
		InputMap.action_add_event(action, stick_event)
