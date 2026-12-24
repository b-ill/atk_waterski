# Plan

The brief: turn the feel prototype into a complete small arcade game. Portrait
web build with touch control, title screen, HUD, full loop, scoring, saved best
scores, boat speed as difficulty worth more points, over-the-top 90s arcade
look. Decisions made without the developer are in [ASSUMPTIONS.md](ASSUMPTIONS.md);
progress is in [WORKLOG.md](WORKLOG.md).

## The loop

1. **Title.** An autopilot skis behind the logo (arcade attract mode). Pick a
   starting boat speed, see your best at that speed, press SKI!
2. **Approach.** "HIT IT!" Pull out to the left, then cut right through the
   entry gates.
3. **Course.** Gates, six buoys alternating right and left, gates.
4. **Between passes.** All six buoys rounded: the boat speeds up and every
   buoy is worth more. Otherwise the same speed again.
5. **Three missed buoys** end the run in a wipeout, then results and best scores.

## Why it gets hard

The hand-tuned skier swings out to about 15 m whenever a side is held, and the
buoys are at 11.5 m. So surviving at normal speed is easy, and the skill is in
turning *early* enough to pass close to the buoy. Points follow that: the closer
to the buoy, the more it is worth, and turning too early misses it.
As the boat speeds up the swing itself gets narrower. Measured with the tuned
values, a full-lean swing is down to about 11.5 m at 100 km/h, so the last speed
is close to the physical limit of the ride.

## Structure

| Piece | Job |
| --- | --- |
| `ride.tscn` / `ride.gd` | The tuned physics, boat, skier, rope, wake, spray (was `slalom_prototype`). F6 runs it alone as the feel sandbox. |
| `game.tscn` / `game/game.gd` | Main scene. States, scoring, camera, wiring. |
| `game/course.gd` | Buoy and gate layout, pass/miss judging, drawing. |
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
