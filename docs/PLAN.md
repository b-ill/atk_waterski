# Plan

The brief: turn the feel prototype into a complete small arcade game. Portrait
web build with touch control, title screen, HUD, full loop, scoring, saved best
scores, boat speed as difficulty worth more points, over-the-top 90s arcade
look. Decisions made without the developer are in [ASSUMPTIONS.md](ASSUMPTIONS.md);
progress is in [WORKLOG.md](WORKLOG.md).

## The loop

1. **Title.** An autopilot skis behind the logo (arcade attract mode). Press SKI!
   Then pick the boat speed and rope length to start at, with the bonus that start pays.
2. **Approach.** "HIT IT!" Pull out to the left as the 3, 2, 1 marks go by a second
   apart, then cut right through the checkered start gates.
3. **Course.** Gates, six buoys alternating right and left, gates. From the second
   pass on there may be a swimmer or a shark between two buoys.
4. **Between passes.** The game stops and asks: faster boat or shorter rope? After 36 mph
   on 43 ft comes overdrive, which speeds up by itself: 38 to 58 mph, then it stays there.
5. **One wipeout** (a missed buoy or a collision) ends the run, then results and
   best scores. Missing a gate only loses its bonus.

## Why it gets hard

Speeds go from 22 to 36 mph in steps of 2, ropes from 60 ft to 43 ft (18.25 to 13 m), both
as in the sport. At 36 mph a full-lean swing clears the buoys by about 10 ft on 60 ft, 6.5
on 53, 3 on 47 and 0.8 on 43. What counts as tight or good scales with the rope
(`Scoring.GRADES`), and turning too early misses. The leeway in when to swap sides goes
from about 2.1 s at the easiest level to 0.9 s at 36 mph on 43 ft, then through overdrive to 0.3 s at 58 mph.

Obstacles only appear at spots listed in `game/obstacle_spots.gd`. The tool that
writes the list skis each gap at each speed and rope 65 times, swapping sides at different
moments, and keeps a spot only if at least half the usual leeway (never under a
quarter second) still clears it and rounds the next buoy.
No spot is fair at 58 mph, so there are none there.

## Structure

| Piece | Job |
| --- | --- |
| `ride.tscn` / `ride.gd` | The tuned physics, boat, skier, rope, wake, spray (was `slalom_prototype`). F6 runs it alone as the feel sandbox. |
| `game.tscn` / `game/game.gd` | Main scene. States, scoring, camera, wiring. |
| `game/course.gd` | Buoy and gate layout, pass/miss judging, drawing. |
| `game/obstacles.gd` | Swimmers and sharks: placing, judging, drawing. |
| `tools/find_obstacle_spots.gd` | Writes the list of fair spots. Rerun after changing the ride, rope, speeds or course. |
| `game/autopilot.gd` | Skis the course for the title screen and the tests. |
| `ui/start_screen.gd`, `ui/step_screen.gd` | Picking the start; picking how each next pass gets harder. |
| `ui/` | Logo and callout text, HUD, lean slider, screens. |
| `autoload/save_data.gd` | Best scores and settings in `user://`. |
| `autoload/sfx.gd` | Sounds and music. |
| `tools/make_audio.gd` | Generates every sound in `audio/`. |
| `tests/run_tests.gd` | Headless checks of physics, course and scoring. |

## Steps

1. Reuse the prototype as a component, without changing its feel
2. Course and judging, proved with the autopilot
3. Game states, scoring, save data
4. Portrait layout, slider, HUD, screens
5. 90s look, sound and music
6. Web export, playtest, write-up
