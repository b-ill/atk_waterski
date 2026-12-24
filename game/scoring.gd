class_name Scoring
extends RefCounted
## The points rules, kept free of nodes so the tests can check them.

enum Turn { TIGHT, GOOD, WIDE }

## How far outside the buoy, in metres, still earns each grade.
const TIGHT_WITHIN := 0.4
const GOOD_WITHIN := 0.8

const TURN_POINTS: Array[int] = [300, 200, 100]
const GATE_POINTS := 150
const CLEAN_PASS_POINTS := 1000
const PERFECT_PASS_POINTS := 2000
const STREAK_POINTS := 10
const STREAK_CAP := 30
const BASE_KMH := 58
const DODGE_POINTS := 100


static func grade(outside: float) -> Turn:
	if outside <= TIGHT_WITHIN:
		return Turn.TIGHT
	return Turn.GOOD if outside <= GOOD_WITHIN else Turn.WIDE


## Points grow with boat speed: x1 at 58 km/h and one more for every 6 above it,
## however many steps the boat takes to get there.
static func multiplier(kmh: int) -> int:
	return maxi(1 + roundi((kmh - BASE_KMH) / 6.0), 1)


## `streak` counts the buoys rounded in a row before this one.
static func buoy_points(turn: Turn, streak: int, kmh: int) -> int:
	return (TURN_POINTS[turn] + STREAK_POINTS * mini(streak, STREAK_CAP)) * multiplier(kmh)


static func gate_points(kmh: int) -> int:
	return GATE_POINTS * multiplier(kmh)


static func dodge_points(kmh: int) -> int:
	return DODGE_POINTS * multiplier(kmh)


## Bonus for rounding all six; more if every turn was tight.
static func pass_points(tight_turns: int, kmh: int) -> int:
	var points := PERFECT_PASS_POINTS if tight_turns >= Course.BUOY_COUNT else CLEAN_PASS_POINTS
	return points * multiplier(kmh)


## 12345 -> "12,345"
static func with_commas(value: int) -> String:
	var digits := str(absi(value))
	var out := ""
	for i in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			out += ","
		out += digits[i]
	return ("-" if value < 0 else "") + out
