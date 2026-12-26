# Assumptions and open questions

## Settled by Bill, 24 December

The title and the slang stay. One missed buoy or collision ends the run (this
replaced three misses). A missed gate gets a message and costs only its bonus. The web version
goes on GitHub Pages. Every run starts at the same speed, the water is calm, the rope is
shorter and keeps one colour, lane markers are bigger, the start is marked, and
there are occasional obstacles.

## Open questions

1. **Should the rope go shorter than 43 ft (13 m)?** In the sport it goes on to 12, 11.25,
   10.75 m and less. There the skier reaches past the handle with arm and body; ours cannot,
   so 12 m misses every buoy. It would need a reach added to the ride.
2. **Should an obstacle end the run?** It counts as a wipeout, like a missed buoy.
3. **Are obstacles frequent enough?** 60% of passes after the first have one, and
   from 6 steps above the easiest level some have two. `obstacle_chance` and its neighbours on the Game node.
4. **Is 22 mph the right slowest speed?** The sport goes slower for children.

## Assumptions

### Rules
- **Course dimensions** are real: 27 m from gates to buoy 1, 41 m between buoys,
  259 m overall, buoys 11.5 m off centre. The segment lengths match the official
  timing table in the 2018 IWWF rules. The 11.5 m offset is from general
  knowledge; I could not find it in the text of that document.
- **Gates** are 3.15 m either side and the boat lane 2.1 m, both wider than real.
  Course node, `gate_half_width` and `lane_half_width`.
- **Gates are a bonus, not a must.** In the sport missing the entry gates scores
  zero. Here they are worth points and cost nothing to miss.
- **A graze counts.** Up to 0.4 m inside a buoy still counts as rounding it,
  since the ski is drawn larger than life.
- **Buoy 1 is on the right**, so you pull out left and cut right through the gates.
- **The boat never turns round.** Passes follow each other up an endless lake
  rather than going back and forth.
- **Speeds** are 22 to 36 mph in steps of 2, the American steps. **Ropes** are 60, 53, 47 and
  43 ft, which are 15, 22, 28 and 32 off a 75 ft line and 18.25, 16, 14.25 and 13 m. The top
  speed and the metric lengths match the 2018 IWWF rules (58 km/h); the mph steps and feet
  are from general knowledge.
- **43 ft needs 28 mph or more**: a slower boat cannot swing the skier out to the buoys.
  The button is greyed out and says so.
- **Overdrive** is 38 to 58 mph in steps of 2, only on 43 ft, and cannot be picked as a start.
  There is only one way up, so it speeds up without stopping to ask. `overdrive_mph`.
- **Difficulty** is the number of steps up, counting speed and rope alike.
- **Ski again** keeps the last start; MENU then SKI! changes it. The start is remembered.
- **Obstacles** warn with a flashing sign while they are still off screen. Passing
  within 4 m without touching earns a small bonus.

### Scoring
- Rounding a buoy: 300 tight, 200 good, 100 wide. The limits scale with the rope, such as
  0.7 and 1.5 m on the 53 ft rope. The streak is still shown but no longer pays, so that a pass is
  worth the same whenever it is skied.
- Gates 150 each. All six buoys 1,000, or 2,000 if every turn was tight.
- No multiplier. An average pass is 2,500: both gates, six good turns and the clean pass
  bonus. Each step above the easiest start pays that much, once, with the first clean pass
  (all six buoys; a missed gate does not lose it). All in `game/scoring.gd`.
- The top five runs are kept, in a new file (`scores_v4.cfg`). Scores from
  earlier rules are not comparable; they are still in the older files but no longer shown. There is no
  name entry. On the web they are stored in that browser only.

### Controls
- The slider is absolute: your thumb's distance from the centre of the screen is
  the lean, and letting go returns to neutral. A drag can start anywhere in the
  lower 45% of the screen. `ui/lean_slider.gd`.
- Keys and gamepad stick still work. P or Esc pauses, R restarts, M mutes.
- Losing window focus pauses the run.
- The first pass of every run shows LEFT and RIGHT between the buoys. The messages before
  the gates confused playtesters and are gone.

### Look and sound
- Text uses Godot's built-in font, fattened and slanted, so there is no font
  licence to track and nothing missing on the web.
- All sounds and music are synthesised by `tools/make_audio.gd`. I could not
  listen to them, only generate them, so please judge the mix yourself.
- The skier is drawn at 2.1 times life size in the game (your sandbox keeps 1.5)
  because a phone screen has to show 32 m of water. Set on the Ride node in
  `game.tscn`.
- No falls apart from the final wipeout, and no one-handed reach, as agreed.

### Project
- `slalom_prototype` was renamed to `ride`. Your tuned values in the scene are
  untouched, and pressing F6 on `ride.tscn` still gives you the sandbox.
- Python is not installed on this PC, so I did not re-run `tools/make_art.py`.
  The buoys, gates and banks are drawn in code rather than added to it.
- **Version number** on the title screen is `config/version` in `project.godot`, 1.4 now.
  Raise it by hand before publishing.
- **Web build** plays in a desktop browser at phone size, by simulated touch. A real
  phone (touch feel, frame rate, sound) is still untested.
- The page is served from a `gh-pages` branch holding only the built files, filled by
  `tools/publish_web.ps1`, so `main` stays free of builds and updates are deliberate.
