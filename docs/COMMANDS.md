# Commands you should know

**Updated after every PR or big change** (rule in `CLAUDE.md`). Last updated 2027-01-02 (SNOW SHAKEDOWN, sixth map), after 2027-01-02 (one new test, `test_ground_seams.gd`), after 2027-01-01, late (GREECE SHAKEDOWN has a new road, oaks over it, and fewer and smaller braking boards; no command changed), after the new stage GREECE SHAKEDOWN
(`--map=greece-shakedown`, fifth entry of [B] and of the Tab map row; branch to test: `claude/project-thread-pae7o2`; one new test), after 3D small trees on SHAKEDOWN (Tab "Stage plants" is now grass, ferns and flowers only), after WRC97 v6 as the default car
(`--car=astra` for the one before), after foliage, rocks,
braking boards and spectators on SHAKEDOWN (Tab: Stage plants, Stage braking boards, Stage spectators; bench rows `SCENERY` and
`PLANTS`; one new test), after a stopped car pulls away at part throttle again (one new test), after normal maps on the
whole starting map (Tab "Graphics ground detail" turns them off too), after normal maps on SHAKEDOWN's asphalt and
start tunnel (PR 26),
after cockpit steering wheel
turns 544 deg each way (one new test, Tab "Steering ratio" now also turns the wheel), after pace notes on stages
(PR 22: what each word means is at the bottom of this file, one new test), after solid roof and sides,
0.9 drag and 55/45 as defaults (one new test), after dust trim in the chase view (PR 21: plume bench rows,
Tab "Chase view dust trim"), after gradual punctures (PR 19: [P], one new test,
Tab sliders "Puncture:"), after WRC97 weight, wing, tyre heat and sideways grip (PR 18: one new
test, new Tab sliders), after PR 17: liveries for WRC97 v6 (`--livery=`), looks (Tab: Graphics ground detail, Paint flakes, Paint mirror;
bench row `GROUND`), wheel tracks on SHAKEDOWN (Tab: Stage track grip), SHAKEDOWN pace notes regraded.

All commands run in Terminal on the Mac. `G` below is shorthand for Godot:

```
G="/Applications/Godot.app/Contents/MacOS/Godot"
```

Paste that line once per Terminal window, or type the full path each time.

## Get a branch and play it

| What | Command |
|---|---|
| Go to the project | `cd ~/rally-sim` |
| See which branch you're on and what's changed | `git status` |
| Switch to a PR's branch | `git fetch origin <branch> && git checkout <branch>` |
| Get the latest of the branch you're on | `git pull` |
| Back to the main game | `git checkout main && git pull` |
| Park your own unsaved edits before switching | `git stash push -m "what it is"` |
| Bring them back | `git stash pop` (`git stash list` shows what's parked) |
| `git pull` says "local changes would be overwritten": park them, then pull again | `git stash push -m "before pull" && git pull` |

For SNOW SHAKEDOWN use `~/rally-snow` (Astra's work folder). Get the newest version with `cd ~/rally-snow && git fetch origin && git checkout --detach origin/claude/project-thread-290zhk`. Run `"$G" --headless --path ~/rally-snow --import` once. Tab has driven, fresh and bank depths (m), three studded grip shares, bank stiffness and snowfall (-1 automatic, 0 off). R restores unworked snow.

Previous test branch `claude/project-thread-iwtq8q` (WRC97 v6 as the default car, with SHAKEDOWN's scenery and its new small trees; run the import once first). Once it is merged, play `main`.

## Run the game

| What | Command |
|---|---|
| Import new assets (run after a pull that adds models, textures or shaders, or if the car looks like the old boxy one) | `"$G" --headless --path ~/rally-sim --import` |
| Play | `"$G" --path ~/rally-sim` |
| Play, starting in a given car | `"$G" --path ~/rally-sim -- --car=v6` (or `astra`, `stylised`, `box`) |
| Play, starting on a given map | `"$G" --path ~/rally-sim -- --map=shakedown` (or `greece-shakedown`, `rally-loop`, `asphalt-ring`, `dirt-circle`) |
| Play SNOW SHAKEDOWN | `"$G" --path ~/rally-snow -- --map=snow-shakedown` |
| Play GREECE SHAKEDOWN (run the import above once first) | `"$G" --path ~/rally-sim -- --map=greece-shakedown` |
| Both at once: WRC97 v6 on SHAKEDOWN | `"$G" --path ~/rally-sim -- --map=shakedown --car=v6` |
| WRC97 v6 in a given livery | `"$G" --path ~/rally-sim -- --car=v6 --livery=555` (or `works` = 1998 Monte Carlo, the default; `plain` = no stickers) |
| Check the code compiles (prints nothing when fine) | `./check.sh` |
| Test SNOW SHAKEDOWN (add `--banks-only` after the map to skip full drives, or replace the map with `shakedown` or `rally-loop` to compare 720 ticks with the original path) | `"$G" --headless --path ~/rally-snow --fixed-fps 120 --script res://tests/test_snow_shakedown.gd -- --map=snow-shakedown` |
| Test the pace notes on roads of known shape (prints PASS) | `"$G" --headless --path ~/rally-sim --script res://tests/test_pace_notes.gd` |
| Test the WRC97's weight, wing and tyre heat (prints PASS) | `"$G" --headless --path ~/rally-sim --script res://tests/test_wrc97_handling.gd` |
| Test that every car lands on its roof and sides (prints PASS) | `"$G" --headless --path ~/rally-sim --fixed-fps 120 --script res://tests/test_car_collision.gd` |
| Test how far the cockpit steering wheel turns (prints PASS) | `"$G" --headless --path ~/rally-sim --script res://tests/test_steering_wheel.gd` |
| Test the WRC97 lights (prints PASS) | `"$G" --headless --path ~/rally-sim --script res://tests/test_wrc97_lights.gd` |
| Test SHAKEDOWN's boards, rocks, plants and spectators (prints PASS) | `"$G" --headless --path ~/rally-sim --script res://tests/test_stage_scenery.gd` |
| Test GREECE SHAKEDOWN: road width, bank and valley, trees, switching stages (prints PASS) | `"$G" --headless --path ~/rally-sim --script res://tests/test_greece_shakedown.gd` |
| Test that the road never stops the car dead or launches it, about 20 s (prints PASS) | `"$G" --headless --path ~/rally-sim --fixed-fps 120 --script res://tests/test_ground_seams.gd` |
| Test the punctures (prints PASS) | `"$G" --headless --fixed-fps 120 --path ~/rally-sim --script res://tests/test_puncture.gd` |
| Test that a stopped car pulls away, holds and rolls (prints PASS) | `"$G" --headless --fixed-fps 120 --path ~/rally-sim --script res://tests/test_standstill.gd` |

## Benchmarks (measure frame cost, nobody driving)

Run them plugged in, on a cool Mac. Each goes fullscreen and quits by itself, and results land in
`~/Library/Application Support/Godot/app_userdata/Rally Sim (M0)/bench-*.txt`.

| What | Command | Time |
|---|---|---|
| Rendering systems (shadows, trees, sky, fog, SSAO, glow, resolution) | `"$G" --path ~/rally-sim -- --bench` | ~7 min |
| Close fog only, off against on | `"$G" --path ~/rally-sim -- --bench "--bench-rows=baseline,CLOSE"` | ~2 min |
| SHAKEDOWN's scenery only, on against off | `"$G" --path ~/rally-sim -- --map=shakedown --bench "--bench-rows=baseline,SCENERY,PLANTS"` | ~2 min |
| Snow picture generator | `cd ~/rally-snow && python3 tools/snow/make.py` then repeat the import |
| Snowfall cost against a clear night | `"$G" --path ~/rally-snow -- --map=snow-shakedown --bench "--bench-rows=NIGHT"` (add `--bench-stdout` to any bench for console output only) |
| Snow baseline on mains, cool and idle | `"$G" --path ~/rally-snow -- --map=snow-shakedown --bench "--bench-rows=baseline"` and repeat with `--map=shakedown` |
| GREECE SHAKEDOWN against SHAKEDOWN (run one, then the other) | `"$G" --path ~/rally-sim -- --map=greece-shakedown --bench "--bench-rows=baseline"`, then the same with `--map=shakedown` | ~1 min each |
| Dust plumes (old material, Astra, game shader, square vs 8-sided, big vs normal) | `"$G" --path ~/rally-sim -- --bench --bench-plumes` | ~3 min |
| Dust in the forward chase view only, trim off against on | `"$G" --path ~/rally-sim -- --bench --bench-plumes "--bench-rows=baseline,BIG: chase"` | ~1.5 min |
| Asphalt smoke at a ~20 km/h slide (old material vs plume shader) | `"$G" --path ~/rally-sim -- --bench --bench-smoke` | ~2 min |
| Only some rows (names starting with these, comma-separated) | add `--bench-rows=baseline,BIG` | |
| Shorter version of either | add `--bench-quick` | about half |
| Don't quit at the end | add `--bench-stay` | |

## Frame log (records your drive)

It is **on in every normal launch**: just play and quit normally (not during a
bench). It saves `framelog-<time>.csv` in the same folder as the bench files. To read one:

```
python3 tools/framelog_report.py "$HOME/Library/Application Support/Godot/app_userdata/Rally Sim (M0)/framelog-<time>.csv"
```

## Keys in the game

| Key | Does |
|---|---|
| W / S / A / D or arrows | throttle, brake, steer |
| Space | handbrake |
| E / Q | shift up / down |
| Shift | clutch (manual-clutch mode) |
| I | ignition (restart a stalled engine) |
| T | drive mode |
| 1 / 2 / 3 | diff presets: open / viscous / rally. The WRC97 starts with its centre diff coupled; 1 and 2 let the axles run free, 3 couples them again |
| R | restart from the start line (fresh tyres). On a stage, going 12 m off the road puts you back on it by itself |
| B | next circuit / stage: dirt circle, rally loop, asphalt ring, SHAKEDOWN, GREECE SHAKEDOWN, SNOW SHAKEDOWN (going to another stage shows "LOADING" for a few seconds) |
| C | camera: chase, cockpit, dash, hood |
| V | look back |
| F | close fog on / off: past 100 m, or 20 m below you (above you on a climb), nothing is seen or drawn. Distance and height are in the Tab panel |
| L | time of day: noon, morning, evening, night (the WRC97's headlights come on at night) |
| Tab | tuning panel (first rows: map, then car model - Box car, Astra stylised, Astra WRC97, WRC97 v6; the game starts in WRC97 v6 unless `--car=` says otherwise; then the livery, for WRC97 v6 only) |
| H | menu: map, HUD, resolution, and the tuning panel (its key can be rebound inside it) |
| + / - | HUD bigger / smaller |
| P | debug: a slow puncture in the next tyre, flat in about 40 s ("Puncture: time to flat" in the Tab panel). R gives fresh tyres |
| G | all surface effects off / on |
| J | performance read-out (fps, frame ms, plume material and size) |
| K | dust plume material: game shader, old material, Astra |
| N | big dust plumes on / off |

## Gamepad

A PS4 pad or a wired Xbox One / Series pad. Plug it in before or after starting the game.

| Xbox | PS4 | Does |
|---|---|---|
| RT / LT | R2 / L2 | throttle / brake |
| left stick | left stick | steer |
| left stick click | L3 | look back on / off |
| right stick | right stick | look around |
| right stick click | R3 | change camera |
| A | Cross | gear up |
| X | Square | gear down |
| B | Circle | handbrake |
| Y, tap | Triangle | back onto the nearest road (tyre wear and damage kept, clock keeps running) |
| Y, hold 0.6 s | Triangle | restart the track, same as R |
| View (left of the Xbox button) | Share | drive mode |
| Menu (right of the Xbox button) | Options | open / close the menu |
| LB | L1 | clutch (manual-clutch mode) |
| RB | R1 | ignition (restart a stalled engine) |
| D-pad left / right | same | next circuit / time of day |
| D-pad up / down | same | HUD bigger / smaller |
| (none) | touchpad click | next diff preset |

**While a menu is open:** d-pad up / down moves, left / right changes the value, A selects, B goes
back. Hold the d-pad to run through a long list. The first row picks the map. The tuning panel is inside the menu, under "Car
model and tuning". The game keeps running behind it, but these buttons no longer reach the car.

## What the co-driver says on a stage

| Word | Means |
|---|---|
| 1 to 6, hairpin | how fast the bend is, 6 fastest |
| tightens to 3 / opens to 4 | the bend changes grade on the way round |
| closes / opens | it changes, but stays in its grade |
| crest, over crest | the road behind it is hidden, or the car goes light. "jump" = the wheels leave the ground |
| into | the next bend follows directly, no real braking |
| slowing | get on the brakes before this note is over |
| immediate | the bend you are slowing for, less than 50 m on |
| brake | a straight, then a bend that needs a lot of speed off |
| 50, 100 ... | metres of road to the next note |
