# WRC97 night lighting • Godot 4.4

Targets the current rally-sim main branch with the Tab car selector and the Astra WRC97 coupé. The body GLB stays unchanged. Its Git blob is 6621c3b3055a2ae60107bb9c12aec9f698c2e0f7.

## Install

Copy WRC97_lights.patch into your project root. With the editor closed, run from there

```sh
git apply --check WRC97_lights.patch && git apply WRC97_lights.patch
```

Reopen the project. The patch includes both new source files in scripts/ and edits world.gd and vehicle_m2.gd. The scripts/ copies in this archive are for review. Applying the patch installs them. To revert before making further edits use `git apply -R WRC97_lights.patch`.

Select **Astra WRC97 (real size)** using Tab. Cycle to NIGHT with L or D-pad right. Check the road in cockpit view, then the tail lamps in chase view. Press and release the service brake. Return to noon and brake again. Switch models while at night to check that only the WRC97 has the new lights.

## Behavior

- Night activates both headlamps and round lamps, two forward cones and red running lamps. Brake pressure over 3.5% lights the upper red lenses during all four presets. One short red cone adds ground light at night and strengthens with braking.
- Per-car shader overrides only the Lights surface. No added geometry, no shared material edits, no changes to physics, wheel mounts, cameras or the input map. The other vehicles keep their existing appearance.
- The forward cones are 112 m long with a 22° half-angle. Range is a cutoff. Usable visibility depends on slope, weather, materials and exposure. The rear cone reaches 2.35 m. All three lights have shadows disabled to reduce GPU cost, so some light can pass through obstacles.
- Adjust beam.light_energy, the cone settings and spill.light_energy in scripts/wrc97_lamps.gd. The shader controls lens emission. Visible bloom also depends on the game's glow setting.

## Verification

Godot 4.4 headless ran the patched world and vehicle scripts in an isolated project with the actual body. See test_results.txt. To repeat after import, copy tests/test_wrc97_lights.gd into the game's tests/ folder and run

```sh
godot --headless --path . --script res://tests/test_wrc97_lights.gd
```

The test checks material binding, all four presets, brake response, repeated swaps and cone coverage at sampled ground points. The preview uses Blender with illustrative lighting and an example road. Godot GPU shader output, visual brightness, occlusion and M1 frame rate remain unverified.
