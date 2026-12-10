# CLAUDE.md

Guidance for Claude when working in this repository.

## Project

ATKWaterski is a small waterskiing game made as a personal gift for a lifelong
competitive and show skier. Authentic *feel* of the sport matters more than
visual polish: the recipient will notice whether the rope, the pull and the
timing behave like the real thing.

- Target: Windows PC. Playable in a mobile browser is a nice-to-have, not a
  requirement. Don't rule it out casually (prefer single-axis input, keep
  the Compatibility renderer), but don't compromise the PC game for it.
- Scope: deliberately small. One gameplay mode for the first playable.

## Current state

Feel prototype only. `slalom_prototype.tscn` (the main scene) with
`slalom_prototype.gd`: boat on rails, skier as a hand-integrated point mass
on a one-sided rope constraint, lean input setting the ski's edge angle.
2D top-down, world units in metres, GDScript. No course, gates or scoring
yet. Input actions (`lean_left`, `lean_right`, `restart`) are registered from
code, not in the Input Map. Claude has not run it in the engine; the
developer has.

Edge model, decided: lean sets the ski's angle against the skier's direction
of travel. (An earlier model measured it against the boat's heading; it
turned the ski into a brake when the skier was not crossing and has been
removed.) The full-lean angle is derived, not tuned:
`atan(sqrt(glide_drag / side_grip))`, the angle that holds the skier widest.
The same ratio sets how wide the skier can get, so tune feel through
`side_grip` and `glide_drag`. The developer's tuned values live in the scene,
not the script defaults: do not overwrite them.

The wake and the ski's spray are drawn but are visual only; the wake does
not affect the skier.

## Design direction (working plan, not final)

- Long-term idea: 3-event skiing (slalom, jump, trick).
- First playable: slalom only. One pass, six buoys plus entry and exit gates,
  boat on a straight path, placeholder art.
- Core system: the skier as a driven pendulum on a rope behind the boat.
  Jump could later reuse this; trick would be a separate system.
- Open question: control model (edge/lean control with rope physics vs.
  direct steering constrained by the rope). To be settled by prototyping.
- Future: rope length and boat speed should be adjustable in game, not only
  in the editor. Two candidate forms, undecided:
  - Set before each run, as the difficulty setting (as in the sport: speed
    goes up to the maximum, then the rope shortens).
  - Changed during the run, as a gamified extra dimension of input.
  Keep both as plain runtime-settable values so either stays possible.
- The prototype is 2D top-down in GDScript. Whether the finished game stays
  that way is not decided. Ask before assuming.

## Engine and configuration

- Godot 4.7.2 (`config/features` 4.7, GL Compatibility).
- Renderer: `gl_compatibility` on desktop and mobile. Keep it: it is the
  renderer that web export uses.
- Stretch: mode `canvas_items`, aspect `expand`. Lay out UI with anchors and
  containers so it survives arbitrary aspect ratios.
- 3D physics engine is set to Jolt (only relevant if the game goes 3D).
- No .NET/C# set up in the project; scripts are GDScript unless that changes.

## Working with the developer

The developer is an experienced game programmer and designer who is new to
Godot. Skip general game-dev explanations. Do explain Godot-specific idioms,
and how they map to concepts from other engines, when they come up: the
node/scene model, signals, `_process` vs `_physics_process`, resources,
autoloads, `@export`, the import pipeline.

## Conventions

- GDScript: follow the official style guide (snake_case files, functions and
  variables; PascalCase `class_name` and node names; static typing where it
  is cheap).
- Edit `project.godot` through the editor's Project Settings where possible;
  hand edits are for small, well-understood changes.
- Never edit or commit `.godot/` (cache, git-ignored). Do commit `*.import`
  and `*.uid` files alongside the assets and scripts they belong to.
- Text files are UTF-8 with LF line endings (`.editorconfig`,
  `.gitattributes`).
- Keep gameplay tuning values (boat speed, rope length, buoy layout) as
  exported variables or resources, not literals, so they can be tuned in the
  editor. Use real slalom dimensions as the starting point.

## Running

Open the project in the Godot 4.7.2 editor and press F5. From a shell, if
the Godot executable is on PATH:

    godot --path .            # run the game
    godot --path . --editor   # open the editor
    godot --path . --headless --quit   # import assets / check for errors

The executable's name and location on this machine have not been confirmed.
