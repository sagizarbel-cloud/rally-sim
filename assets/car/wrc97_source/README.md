# WRC97 coupé • revision 2

The package targets the [WRC97 branch](https://github.com/sagizarbel-cloud/rally-sim/tree/claude/project-thread-4h1o93). The original Legacy car and road wheels remain in the project. Save any existing WRC97 assets before copying over files with the same names.

## Install

1. Copy the three files under `assets/car/` into that directory in the game. Keep `body.glb` and `wheel.glb`. The separate `steering_wrc97.glb` is the cockpit wheel.
2. Choose **one** patch. Use `upgrade.patch` if the previous cockpit patch is installed, or `clean.patch` on the original branch. Put that patch at the project root. Run the matching command there. If the check fails, review your local changes to `scripts/vehicle_m2.gd` before merging.
3. Import the files, then select **WRC97 real** (`body_profile = 1`) with `use_imported_body` and `use_wrc97_cockpit` enabled before the car enters the scene. If you overrode the default body path, set it to `res://assets/car/body_wrc97.glb`.

For an upgrade run

```sh
git apply --check upgrade.patch && git apply upgrade.patch
```

For the original branch run

```sh
git apply --check clean.patch && git apply clean.patch
```

Then run

```sh
godot --headless --path . --import
```

Disable `use_wrc97_cockpit` to keep the procedural interior. The patch shortens its upper cage bars only when the WRC97 body is imported. Missing cockpit or steering assets trigger this fallback. The gameplay physics, camera and input map are unchanged.

## Animation bindings

All values come from the vehicle script. The pivots are separate nodes with local origins at the mechanical joints. No animation player or baked loop is required.

| Node | Runtime behavior |
|---|---|
| WRC97_ClusterSocket | Godot (−0.350, 0.554, −0.250) m, X tilt −24°. Both instruments and rev strip scale to 80%. The matching binnacle is 28 mm lower and 45 mm farther into the dash. |
| WRC97_Column | Mounts the separate steering scene at local identity. Its parent supplies the −26° column tilt. |
| WRC97_Steering | The existing steering input spins this instance around local Z. For independent use, instantiate the GLB and rotate its root around Z. |
| WRC97_Throttle / Brake / Clutch | Rotate around local X with the virtual pedal values and inverse clutch engagement. Automatic clutch operation is visible. |
| WRC97_Shifter | H-pattern with 1/2 left, 3/4 centre, 5/6 right and reverse farther right and back. Crosses gates through neutral. |
| WRC97_Handbrake | Follows handbrake action strength with a 28° maximum pull and a smoothed return. |

The reverse position, lever angles and pedal throws are visual choices. The two empty nodes reported by the validator are the instrument and column mounts. Preserve them when re-importing.

## Reproduce

From `source/` run the following with Blender 4.3.2. The script clears the open scene. It creates all three assets, a fit report and seven stills. Use `--no-render` or `--quick` after the output directory to adjust rendering. The existing road wheel is reconstructed for rendering and clearance checks only.

```sh
blender -b --factory-startup --python-exit-code 1 -P build_coupe.py -- ./out
```

For the tests, copy `tests/` into the patched game and run from its root with the original road wheel and Legacy body present.

```sh
godot --headless --path . --script res://tests/test_wrc97.gd -- --snapshot
godot --headless --path . --script res://tests/parked_wrc97.gd
```

The second test uses a flat test slab and 480 physics ticks. For matching results use Jolt at 120 Hz. The snapshot captures Godot dial geometry and sample values at 5,680 rpm, 124 km/h in fourth. To refresh the rendered gauges, copy the printed snapshot path to `source/instruments.json`. Blender draws the labels and lights for the previews. The gear lever is shown in its neutral modelling pose in the close-up.

## Fit and limits

See Comparison.md for the dimensional choices. The body is an original photo-based approximation. It retains plain recolourable paint, the existing five-spoke game wheel, and a clear roof without a protruding vent. Body width is 1,770 mm before the outer arch lips, 1,790 mm over the lips and 2,000 mm including mirrors. The roof reaches 960 mm above the origin, or 1,390 mm above the nominal ground plane.

Both patches applied cleanly to their respective baselines and produced the same script. The GLBs passed Khronos validation with no warnings or errors. Godot 4.4.1 imported the assets and Godot 4.4 ran the headless tests in an isolated project using the branch scripts. All four tyres contacted the ground. The body cleared the wheel meshes at nominal height through ±40° front steering. From measured parked heights, the 10 mm compression sweep cleared through 50 mm with front steering from −34° to +34° in 2° steps. At 60 mm some poses intersect the arch liners. This is a visual limit. No suspension travel was changed. Full-stage gameplay and M1 frame time have not been tested.
