# Assumptions and open questions

Decisions made while building without the developer, newest context first where
it matters. Each says where to change it.

## Questions for you

1. **Is it too easy to survive?** With your tuned ride, holding a side always
   swings the skier out to about 15 m, well past the buoys at 11.5 m, at every
   speed up to about 90 km/h. Simulations also show you can switch sides more
   than 20 m late and still round the next buoy at normal speeds. So speed
   alone mostly shortens your reaction time. I made the *score* reward precision
   instead (see Scoring). If you want survival itself to bite, shortening the
   rope is the natural lever, and it is what the sport does after 58 km/h. The
   ride already supports it (`rope_length`), and I left it at 18.25 m because
   you asked for speed as the difficulty.
2. **Do three misses feel right?** In the sport one miss ends the pass and your
   turn. I allowed three so newcomers get a real run.
   `misses_allowed` on the Game node; 1 is the authentic setting.
3. **Is "ATK WATERSKI" the title you want on screen?** I took it from the project
   name. If ATK is somebody's initials, they could also appear on the results or
   the boat. The tagline "SIX BUOYS. NO MERCY." is mine.
4. **Should slow starts score as high as fast ones?** Every pass you clear counts,
   so starting at 43 km/h and climbing beats starting at 70 if you never miss.
   Each starting speed keeps its own best score, which softens this.
5. **Is the slang right for the recipient?** RADICAL, TUBULAR, GNARLY, AS IF and
   so on are in the `CALLS` and `MISS_CALLS` lists in `game/game.gd`. A real
   skier may have better in-jokes.
6. **Where will the web build live?** The export is set up without threads, so
   any plain static host should do. Nothing has been published.

## Assumptions

### Rules
- **Course dimensions** are real: 27 m from gates to buoy 1, 41 m between buoys,
  259 m overall, buoys 11.5 m off centre. The segment lengths match the official
  timing table in the 2018 IWWF rules. The 11.5 m offset is from general
  knowledge; I could not find it in the text of that document.
- **Gates and boat lane** are 1.6 m either side, wider than real, so the buoys
  clear the hull as drawn. Course node, `gate_half_width`.
- **Gates are a bonus, not a must.** In the sport missing the entry gates scores
  zero. Here they are worth points and cost nothing to miss.
- **A graze counts.** Up to 0.4 m inside a buoy still counts as rounding it,
  since the ski is drawn larger than life.
- **Buoy 1 is on the right**, so you pull out left and cut right through the gates.
- **The boat never turns round.** Passes follow each other up an endless lake
  rather than going back and forth.
- **Speeds** go 43 to 58 km/h in the sport's 3 km/h steps, then in steps of 6 up
  to 100, which is fantasy. You may start from any speed up to 70.

### Scoring
- Rounding a buoy: 300 within 1 m, 200 within 2.2 m, 100 beyond. Plus 10 for each
  buoy already in the streak, up to 300.
- Gates 150 each. All six buoys 1,000, or 2,000 if every turn was tight.
- Everything is multiplied by the speed step: x1 at 43 km/h, x2 at 46, up to x13
  at 100. All in `game/scoring.gd`.
- The top five runs are kept, plus the best for each starting speed. There is no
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
- **Web export templates** are not installed, and I did not download them (1.2 GB)
  without your OK. See "Building for the web" in `CLAUDE.md`. Until then the web
  build itself, and performance on a phone, are untested.
