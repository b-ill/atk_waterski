# Plan

The brief: turn the feel prototype into a complete small arcade game. Portrait
web build with touch control, title screen, HUD, full loop, scoring, saved best
scores, boat speed as difficulty worth more points, over-the-top 90s arcade
look. Decisions made without the developer are in [ASSUMPTIONS.md](ASSUMPTIONS.md);
progress is in [WORKLOG.md](WORKLOG.md).

## The loop

1. **Title.** An autopilot skis behind the logo (arcade attract mode). Press SKI!
   Every run starts at 58 km/h, so scores compare.
2. **Approach.** "HIT IT!" Pull out to the left as the 3, 2, 1 lines go by a second
   apart, then cut right through the checkered start line and the gates.
3. **Course.** Gates, six buoys alternating right and left, gates. From the second
   pass on there may be a swimmer or a shark between two buoys.
4. **Between passes.** All six buoys rounded: the boat speeds up and every
   buoy is worth more. Otherwise the same speed again.
5. **Three strikes** (missed buoys or collisions) end the run in a wipeout, then
   results and best scores.

## Why it gets hard

The rope is 16 m, the sport's first shortening from 18.25 m. A full-lean swing
clears the buoys by about 2.4 m at 58 km/h and by 1 m at 100. Points reward
passing close: within 0.7 m is best, and turning too early misses the buoy.
The moment to swap sides also narrows, from 1.4 s of leeway to a quarter second.

Obstacles only appear at spots listed in `game/obstacle_spots.gd`. The tool that
writes the list skis each gap at each speed 65 times, swapping sides at different
moments, and keeps a spot only if at least half the usual leeway (never under a
quarter second) still clears it and rounds the next buoy. No spot is fair at
100 km/h, so there are none there.

## Structure

| Piece | Job |
| --- | --- |
| `ride.tscn` / `ride.gd` | The tuned physics, boat, skier, rope, wake, spray (was `slalom_prototype`). F6 runs it alone as the feel sandbox. |
| `game.tscn` / `game/game.gd` | Main scene. States, scoring, camera, wiring. |
| `game/course.gd` | Buoy and gate layout, pass/miss judging, drawing. |
| `game/obstacles.gd` | Swimmers and sharks: placing, judging, drawing. |
| `tools/find_obstacle_spots.gd` | Writes the list of fair spots. Rerun after changing the ride, rope, speeds or course. |
| `game/autopilot.gd` | Skis the course for the title screen and the tests. |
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
