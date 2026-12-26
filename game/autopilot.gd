class_name Autopilot
extends RefCounted
## Skis the course by itself: the title screen's attract mode, and the tests'
## proof that the course can be skied at every boat speed with the tuned ride.
## It plays by the player's rules, only choosing a lean.

## How far before each buoy to swap edges: at 28 mph on a 16 m rope, per extra
## mph up to 36 and then beyond, and per metre of rope longer or shorter than
## that. Fitted against the values saved in ride.tscn: refit if those change much.
const LEAD := 3.3
const LEAD_PER_MPH := 0.225
const LEAD_PER_MPH_OVER_36 := 0.18
const LEAD_PER_METRE_LONGER := 0.55
const LEAD_PER_METRE_SHORTER := 0.9
## The same for the gates, where the aim is the middle rather than the far side.
const GATE_LEAD := 9.4
const GATE_LEAD_PER_MPH := 0.185
const PULL_OUT_SECONDS := 4.6

## Metres of random error added to each turn, so the demo looks human.
var sloppiness := 0.0

var _error := 0.0
var _error_for := -1


func lean(ride: Ride, course: Course) -> float:
	var distance := -ride.skier_pos.y
	var speed := ride.boat_speed
	var mph := speed / Ride.MPH
	var gate_lead := GATE_LEAD + GATE_LEAD_PER_MPH * (mph - 28.0)
	var to_gate := course.entry_distance - distance
	if to_gate > speed * PULL_OUT_SECONDS:
		return 0.0
	if to_gate > gate_lead:
		return -1.0

	var target := course.next_buoy
	if target != _error_for:
		_error_for = target
		_error = randf_range(-sloppiness, sloppiness)
	if target >= Course.BUOY_COUNT:
		# Through the exit gates, then ease back in behind the boat.
		if distance < course.exit_distance():
			return 1.0 if distance > course.exit_distance() - gate_lead else -1.0
		return clampf(-ride.skier_pos.x * 0.15, -1.0, 1.0)

	var side := course.side_of(target)
	var longer := ride.rope_length - 16.0
	var per_metre := LEAD_PER_METRE_LONGER if longer > 0.0 else LEAD_PER_METRE_SHORTER
	var lead := LEAD + LEAD_PER_MPH * (minf(mph, 36.0) - 28.0) + per_metre * longer + _error
	lead += LEAD_PER_MPH_OVER_36 * maxf(mph - 36.0, 0.0)
	return -side if distance > course.buoy_distance(target) - lead else side
