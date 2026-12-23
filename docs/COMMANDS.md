# Commands you should know

**Updated after every PR or big change** (rule in `CLAUDE.md`). Last updated 2026-12-23
(new benchmark sets, and two new Tab panel settings: ground noise texture and 3D resolution).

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
| Undo the whitespace change `--import` leaves in vehicle_m2.gd | `git checkout scripts/vehicle_m2.gd` |

The current test branch is **`claude/project-thread-vrb3mt`** (PRs 5, 8 and 9 combined). Once that PR is
merged there is no test branch: play `main`.

## Run the game

| What | Command |
|---|---|
| Import new assets (run after a pull that adds models, textures or shaders, or if the car looks like the old boxy one) | `"$G" --headless --path ~/rally-sim --import` |
| Play | `"$G" --path ~/rally-sim` |
| Check the code compiles (prints nothing when fine) | `./check.sh` |

## Benchmarks (measure frame cost, nobody driving)

Run them plugged in, on a cool Mac. Each goes fullscreen and quits by itself, and results land in
`~/Library/Application Support/Godot/app_userdata/Rally Sim (M0)/bench-*.txt`.

| What | Command | Time |
|---|---|---|
| Rendering systems (shadows, trees, sky, fog, SSAO, glow, resolution) | `"$G" --path ~/rally-sim -- --bench` | ~7 min |
| Dust plumes (old material, Astra, game shader, square vs 8-sided, big vs normal) | `"$G" --path ~/rally-sim -- --bench --bench-plumes` | ~3 min |
| Depth pre-pass rows (compare two launches, see below) | `"$G" --path ~/rally-sim -- --bench --bench-set=prepass` | ~1.5 min |
| SHAKEDOWN ground noise, original against texture | `"$G" --path ~/rally-sim -- --bench --bench-set=ground` | ~2 min |
| 3D resolution 100 / 89 / 80 / 70% | `"$G" --path ~/rally-sim -- --bench --bench-set=res` | ~3 min |
| Only some rows (names starting with these, comma-separated) | add `--bench-rows=baseline,BIG` | |
| Shorter version of either | add `--bench-quick` | about half |
| Don't quit at the end | add `--bench-stay` | |

The depth pre-pass can only be switched at launch. To launch with it off, put these two lines in a
file called `override.cfg` in the project folder, and delete that file afterwards:

```
[rendering]
driver/depth_prepass/enable=false
```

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
| 1 / 2 / 3 | diff presets: open / viscous / rally |
| R | reset the car (fresh tyres) |
| B | next circuit / stage: dirt circle, rally loop, asphalt ring, SHAKEDOWN |
| C | camera: chase, cockpit, dash, hood |
| V | look back |
| L | time of day: noon, morning, evening, night |
| Tab | tuning panel (first row: car model - Box car, Astra stylised, Astra WRC97; the game starts in WRC97; then 3D resolution 100 / 89 / 80 / 70%; "Graphics ground noise texture" switches SHAKEDOWN's ground between original and texture) |
| H | HUD menu (keys can be rebound inside it) |
| + / - | HUD bigger / smaller |
| P | debug: puncture a tyre |
| G | all surface effects off / on |
| J | performance read-out (fps, frame ms, plume material and size) |
| K | dust plume material: game shader, old material, Astra |
| N | big dust plumes on / off |

The PS4 pad works too. Its layout is in `scripts/world.gd` `_setup_input()`.
