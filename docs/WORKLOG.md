# Work log

## 25 December 2026, green course markings (version 1.5)

Turn buoys and every arrow on the course are green; a rounded buoy still turns yellow. The
arrows to buoy 1 now begin before the start gates, and arrows lead into the exit gates.
The results screen says "#2 ON LEADERBOARD". **Checked:** tests and screenshots.

## 25 December 2026, playtest changes (version 1.4)

The skier rides at 64% of the screen height instead of just above the slider, where thumbs
hid them (`skier_screen_height` on the Game node). The top bar is one slim row and callouts
sit higher. Less water shows ahead of the skier: about 34 m on a 9:16 screen, was 44.
Smaller lane markers, "#2 ON YOUR LIST", no messages before the start gates.
**Checked:** tests; screenshots at 9:16, tall phone and desktop shapes; the web build in a
browser at phone size. **Not checked:** a real phone.

## 25 December 2026, overdrive, mph and feet (version 1.3)

Everything shown is now in mph and feet. The speeds moved to the American 2 mph steps, 22
to 36, rather than odd conversions of the km/h ones. After a clean pass at 36 mph on 43 ft,
overdrive carries on from 38 to 58 mph. **Measured:** at 13 m a pass is possible up to
109 km/h (68 mph), but past 94 km/h (58 mph) the leeway is too short to hit reliably.
**Checked:** the autopilot skis all 40 levels, and a whole run through overdrive; tests;
screenshots. **Not checked:** a person playing it, touch, the web build.

## 25 December 2026, real slalom scoring (version 1.2)

Bill asked for the sport's own speeds, ropes and scoring. SKI! now opens a screen to pick
the starting speed and rope; each step up is worth one average pass, paid with the first
clean pass. After each clean pass the player picks a faster boat or a shorter rope. Speed
multipliers and streak points are gone, and best scores start afresh. Ride physics untouched.
**Measured:** 12 m and shorter miss every buoy at any speed, 13 m works from 46 km/h.
**Checked:** the autopilot skis all 32 levels offered, tests, and screenshots of every
screen by keyboard. **Not checked:** a person playing it, touch, the web build.

## 25 December 2026, easier (version 1.1)

Some players found it too hard. Runs start one step slower, at 46 km/h, and the rope
is one step longer, 16 m. The later speeds are unchanged, so a run has one more step.
Points start at x1 at 46, so 58 is now x3. Turn grades are back to 0.7 and 1.5 m, as when
the rope was last 16 m. Autopilot and obstacle spots refitted. The title screen shows
the version. **Checked:** tests, and screenshots. **Not checked:** a person playing it.

## 24 December 2026, web frame rate

Bill saw poor frame rate on the live page, on a gaming desktop. Measured in headless
Edge on that PC (143 Hz screen, so 7.0 ms a frame): the run took 7.3 ms of script time
a frame, the same at 1080p and 4K, so not a matter of pixels. Each circle, polyline and
polygon was its own draw with a new GPU buffer: 11,800 WebGL calls a frame.

- Circles and stars are now rectangles sharing one texture, chevrons and the wake are
  meshes built once (`game/shapes.gd`), and the course skips what is off screen.
- Letters are rasterised during the title (`ui/glyph_warmer.gd`), which removed 20 to
  30 ms hitches when a callout first appeared.

**After:** 1.5 ms and 1,800 calls a frame. No frame over 10 ms in play; one of about
35 ms remains as the results screen opens. **Checked:** tests, and before and after
screenshots of the same run. **Not checked:** a phone.

## 24 December 2026, web build

Built for the web and added `tools/publish_web.ps1`, which puts the build on the
`gh-pages` branch for GitHub Pages. About 40 MB, about 10 MB when compressed.
**Checked:** in a browser at 375 x 812 from a local server: title, a run steered by
simulated touch, a wipeout, a saved score after reload, no console errors; the script
against a throwaway copy of the repo. **Not checked:** the live page, a real phone,
sound.

## 24 December 2026, faster build-up

The boat now gains 12 km/h per clean pass instead of 6: 58, 70, 82, 94, then the
same 100 cap. A given speed is worth the same points as before. Tests pass.

## 24 December 2026, second round

One wipeout ends a run, 14.25 m rope, wider gates with a thin checkered strip
between them (start and exit), no dashed countdown lines, a message for a missed
gate. Obstacle spots, autopilot and turn grades refitted. Tried 15, 14.5 and
14.25 m: every speed can still be skied at 14.25. **Checked:** tests, and
screenshots of a run including both missed-gate messages. **Not checked:** a
person playing it.

## 24 December 2026, after Bill's first play

Fixed start at 58 km/h, 16 m rope, constant rope colour (it used to turn red when
slack), calm water, bigger lane and gate buoys, a marked start, swimmers and
sharks. Autopilot and turn grades refitted to the shorter rope.

**Measured before choosing the rope:** at 16 m all eight speeds can still be
skied. **Checked:** tests pass, including one that re-proves every obstacle spot
is avoidable on the current ride; screenshots of a multi-pass run in a portrait
window. **Not checked:** a person playing it, touch on a phone, the web build.

## 24 December 2026

**Starting point.** One commit (the v1 prototype) plus uncommitted boat and skier
art. Imported and ran in Godot 4.7.2 without errors, so it was committed first.

**Can the course be skied?** Before building anything on it, simulated the tuned
ride against a real-size course at speeds from 40 to 100 km/h. It can. Findings:
- A full-lean swing reaches about 15 m at normal speeds, against buoys at 11.5 m.
- That shrinks as the boat speeds up: roughly 13 m at 82 km/h, 11.5 m at 100.
- Passing close to the buoy means switching sides 4 m early at 43 km/h, and about
  14 m early at 100. This became the scoring: closer is worth more.

**Built.** Course and judging, autopilot, scoring, saved scores, title with
attract mode, HUD, slider, pause, wipeout, results, generated sound and music,
water and title shaders, icon, Web export preset.

**Changed after looking at it running.** Water calmed down so buoys stand out,
skier drawn larger, title camera pulled back so the demo skier shows, star bursts
redrawn because tiny polygons far from the origin failed to triangulate.

**Checked**
- `tests/run_tests.gd`: every speed skiable, judging, scoring, saving, and a full
  run from title to results. All pass.
- In a 540 x 960 window: a complete run driven by key input, and a clean pass
  driven by touch events on the slider, plus taps on SKI!, the speed arrow, pause,
  resume and menu.
- In a 1280 x 720 window: the layout holds, with lake banks at the sides.
- A seven-minute autopilot run through every speed, with no script errors.

**Not checked**
- The web build. Export stops with "No export template found": the templates are
  not installed on this PC.
- A real phone: touch feel, frame rate, sound.
- How any of it sounds.
- How it feels to a person. The autopilot plays well but has no opinion.
