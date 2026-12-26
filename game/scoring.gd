class_name Scoring
extends RefCounted
## The points rules, kept free of nodes so the tests can check them.
##
## As in the sport, a buoy is worth the same at any boat speed and rope length.
## Going harder pays because each step up, 3 km/h or one rope shortening, stands
## for one more pass skied: starting `n` steps up earns `n` average passes, paid
## when the first pass is skied clean.

enum Turn { TIGHT, GOOD, WIDE }

## Rope length in centimetres -> how far outside the buoy, in metres, still
## earns TIGHT and GOOD. A shorter rope cannot swing as wide, so it is judged
## closer. Fitted against the ride: at full lean and top speed the skier passes
## about 3.1, 2.0, 1.0 and 0.2 m outside.
const GRADES := {
	1825: Vector2(1.1, 2.4), 1600: Vector2(0.7, 1.5), 1425: Vector2(0.4, 0.8), 1300: Vector2(0.0, 0.1),
}
const TURN_POINTS: Array[int] = [300, 200, 100]
const GATE_POINTS := 150
const CLEAN_PASS_POINTS := 1000
const PERFECT_PASS_POINTS := 2000
const DODGE_POINTS := 100


static func grade(outside: float, rope: float) -> Turn:
	var limits: Vector2 = GRADES[roundi(rope * 100.0)]
	if outside <= limits.x:
		return Turn.TIGHT
	return Turn.GOOD if outside <= limits.y else Turn.WIDE


## Bonus for rounding all six; more if every turn was tight.
static func pass_points(tight_turns: int) -> int:
	return PERFECT_PASS_POINTS if tight_turns >= Course.BUOY_COUNT else CLEAN_PASS_POINTS


## A clean pass through both gates with six GOOD turns: 2,500.
static func average_pass() -> int:
	return GATE_POINTS * 2 + TURN_POINTS[Turn.GOOD] * Course.BUOY_COUNT + CLEAN_PASS_POINTS


## Paid with the first clean pass, for the steps skipped by starting harder.
static func head_start(steps: int) -> int:
	return average_pass() * steps


static func with_commas(value: int) -> String:
	var digits := str(absi(value))
	var out := ""
	for i in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			out += ","
		out += digits[i]
	return ("-" if value < 0 else "") + out
