# Assumptions and open questions

## Settled by Bill, 24 December

The title and the slang stay. One missed buoy or collision ends the run (this
replaced three misses). A missed gate gets a message and costs only its bonus. The web version
goes on GitHub Pages. Every run starts at the same speed, the water is calm, the rope is
shorter and keeps one colour, lane markers are bigger, the start is marked, and
there are occasional obstacles.

## Open questions

1. **Is 58 km/h the right place to start?** It is the men's tournament speed. Your
   own runs all started at 70, so it may feel slow to you, but the recipient has
   not practised. First entry of `speeds_kmh` on the Game node.
2. **Should an obstacle end the run?** It counts as a wipeout, like a missed buoy.
3. **Are obstacles frequent enough?** 60% of passes after the first have one, and
   from 82 km/h some have two. `obstacle_chance` and its neighbours on the Game node.
4. **Is the rope short enough?** It is 14.25 m, the sport's second shortening. At the
   next one, 13 m, expect the top speeds to become impossible.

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
- **Speeds** go from 58 km/h, the sport's top speed, in steps of 12 to 94 and then 100, which
  is fantasy.
- **Rope** is 14.25 m, set in `ride.tscn` so the sandbox and the game match.
- **Obstacles** warn with a flashing sign while they are still off screen. Passing
  within 4 m without touching earns a small bonus.

### Scoring
- Rounding a buoy: 300 within 0.4 m, 200 within 0.8 m, 100 beyond. Plus 10 for each
  buoy already in the streak, up to 300.
- Gates 150 each. All six buoys 1,000, or 2,000 if every turn was tight.
- Everything is multiplied by boat speed: x1 at 58 km/h, x3 at 70, x5 at 82, x7 at 94, x8
  at 100. All in `game/scoring.gd`.
- The top five runs are kept, in a new file (`scores_v3.cfg`). Scores from
  earlier rules are not comparable; they are still in `save.cfg` and `scores.cfg` but no longer shown. There is no
  name entry. On the web they are stored in that browser only.

### Controls
- The slider is absolute: your thumb's distance from the centre of the screen is
  the lean, and letting go returns to neutral. A drag can start anywhere in the
  lower 45% of the screen. `ui/lean_slider.gd`.
- Keys and gamepad stick still work. P or Esc pauses, R restarts, M mutes.
- Losing window focus pauses the run.
- The first pass of every run shows coaching ("PULL OUT LEFT", "CUT RIGHT!").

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
- **Web build** plays in a desktop browser at phone size, by simulated touch. A real
  phone (touch feel, frame rate, sound) is still untested.
- The page is served from a `gh-pages` branch holding only the built files, filled by
  `tools/publish_web.ps1`, so `main` stays free of builds and updates are deliberate.
