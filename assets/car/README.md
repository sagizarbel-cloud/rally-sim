# Car model brief (Arc E-d)

The game draws `body.glb` and `wheel.glb` from this folder instead of its primitive-built car when
`use_imported_body` is on (`vehicle_m2.gd`, loaded by `scripts/car_model_import.gd`). A missing file
falls back to the primitive car, so the game never breaks for lack of an asset.

**The rule: the physics does not move.** The model is fitted to the car below, never the reverse.
Wheel mounts, CoM, wheelbase, track and wheel radius are drive-verified calibration.

## The car the model must fit (body frame, metres)

Godot axes: **+Y up, forward = -Z, +X = the car's right.** Origin = centre of the physics box.

| What | Value |
|---|---|
| Physics box (collision) | 1.80 wide × 0.55 tall × 4.20 long, centred on the origin |
| Wheel centres (arches) | x = ±0.82, z = −1.35 (front) and +1.35 (rear) → wheelbase 2.70, track 1.64 |
| Wheel centre height at rest | y ≈ −0.29 (ground ≈ −0.63) |
| Tyre | radius 0.34, width 0.26 |
| Roofline of today's shell | y ≈ 1.05 |
| Driver's eye (cockpit camera) | (−0.35, 0.72, 0.16), left-hand drive |

Reference car: 1997 Subaru Impreza WRC (real: 4.34 long, 1.77 wide, 2.52 wheelbase). Where the
real car and the table disagree, **the table wins**: stretch the body to put the arches on the
wheel centres above.

## What to model

- **body.glb:** exterior shell, glass, lights, wing, bumpers, flares, plus a *hollow* cabin (door
  cards, roof lining, floor). **Do not model** the dash, seats, roll cage, steering wheel or
  gauges: the game keeps its own, because they animate and the cockpit view is tuned against them.
  Keep the windscreen and side-window openings clear of the driver's eye line.
- **wheel.glb:** one wheel (tyre + gold 5-spoke rim) at its own origin. Any axle orientation and
  any size: the game finds the axle (thinnest axis), centres it and scales it to radius 0.34.

## Materials (names matter)

| Blender material | Used for | Notes |
|---|---|---|
| `Livery` | the main paint | recoloured per drive mode by the game, so plain base colour, no baked livery colour in its texture |
| `Flare` (optional) | arch flares | recoloured to a darker livery shade |
| `Glass` | all glazing | Alpha Blend, alpha ≈ 0.2, so the cockpit sees out |
| anything else | trim, lights, rubber | keep the total to **4 to 6 materials** for the body, 2 for the wheel |

Lights can use emission. No normal map on the wheel (it is baked into one shared mesh, which
drops tangents).

## Budget (120 fps on the fanless M1)

- Body: **≤ 50k triangles** at LOD0 (today's primitive car is ~46k across ~140 parts). Godot
  generates the lower LODs on import.
- Textures: at most one 2048² set per material, PNG or JPG embedded in the .glb.
- Wheel: ≤ 4k triangles (it is drawn four times).

## Export from Blender

File > Export > glTF 2.0, **Format: glTF Binary (.glb)**, Include: Selected Objects, Transform:
**+Y Up** (Blender's default for glTF), Apply Modifiers on, Materials: Export, Images: Automatic.
In Blender, **face the car toward +Y** with Z up: the glTF exporter maps Blender
(x, y, z) to (x, z, −y), so Blender +Y becomes Godot −Z (forward) and +X stays the car's right.
Scale 1 unit = 1 m. Apply all transforms (Ctrl+A > All Transforms) before export.

## Bringing it in

1. Drop `body.glb` / `wheel.glb` here.
2. Run `Godot --headless --path . --import` once (the project never opens the editor).
3. Set `use_imported_body = true` on the car. A size warning in the log means wrong units or axes.

## Prompt for GPT-6.3 Astra (paste into ChatGPT or Codex with Blender available)

> First read the full brief for this model from the repo:
> https://github.com/sagizarbel-cloud/rally-sim/blob/claude/project-thread-4h1o93/assets/car/README.md
> (raw: https://raw.githubusercontent.com/sagizarbel-cloud/rally-sim/claude/project-thread-4h1o93/assets/car/README.md).
> Reference photos are in the repo too, in
> https://github.com/sagizarbel-cloud/rally-sim/tree/claude/project-thread-4h1o93/models/WRX_STi_pictures
> (10 .jpeg files; raw URLs: https://raw.githubusercontent.com/sagizarbel-cloud/rally-sim/claude/project-thread-4h1o93/models/WRX_STi_pictures/<file name>).
> It has the game's axes, the fixed dimensions, material names and the triangle budget. Where this
> prompt and the brief differ, the brief wins.
>
> Write and run a Blender 4.x Python script that models a stylised 1997 Subaru Impreza WRC rally
> car for a real-time game, then exports it as two glTF Binary files: `body.glb` and `wheel.glb`.
> Use metres. Face the car toward Blender +Y. Origin at the centre of a box 1.80 m in X, 4.20 m in Y
> and 0.55 m in Z.
> Place the four wheel arches centred at x = ±0.82, y = ±1.35 (front at +Y), z = −0.29, for a tyre
> of radius 0.34 and width 0.26. Roof at about z = 1.05. Body: exterior, glass, lights, rear wing,
> bumpers, flared arches and a hollow cabin shell only, with no dashboard, seats, roll cage or
> steering wheel; keep a clear sightline from the driver's eye at (−0.35, −0.16, 0.72) through the
> windscreen. Materials named exactly `Livery` (main paint, plain colour), `Flare` (arch flares),
> `Glass` (alpha blend, alpha 0.2), plus at most three more. Body at most 50,000 triangles, wheel
> (tyre plus gold five-spoke rim, at its own origin) at most 4,000. Apply all transforms before
> export. Use the attached reference photos for proportions, but keep the arch positions above
> even where the real car differs. After exporting, report each file's triangle count, material
> names and bounding box.

---

# Realistic profile: WRC97 at true size (`body_wrc97.glb`)

The legacy numbers above make the car ~1.68 m tall and stubby, because they fit the calibrated
physics car rather than the real one. Setting `body_profile = WRC97 real` on the car switches the
physics to the real '97 Impreza WRC's geometry (spec: 4340 long, 1770 wide, 1390 high, wheelbase
2520, track 1510, from juwra.com) and loads `body_wrc97.glb` instead of `body.glb`. Suspension and
the CoM's height above the ground are carried over, so only the geometry changes. `wheel.glb` is
shared by both profiles. **Same materials, budget and export rules as above.**

| What (Blender axes: Z up, car faces +Y) | Value |
|---|---|
| Physics box | 1.77 in X × 4.34 in Y × 0.50 in Z, centred on the origin |
| Overall car | 4.34 long, 1.77 wide (body; flares may reach ~1.80), **1.39 high** |
| Ground | z = −0.43 |
| Roof | z ≈ +0.96 (1.39 above the ground) |
| Wheel centres | x = ±0.755, y = +1.26 (front) / −1.26 (rear), z = −0.09 → wheelbase 2.52, track 1.51 |
| Tyre | radius 0.34, width 0.26 (outer tyre faces at x = ±0.885) |
| Overhangs | front and rear 0.91 each |
| Driver's eye | (−0.35, −0.16, 0.72) → 1.15 above the ground |
| Game's own cockpit, must fit inside | dash top z ≈ 0.55, roll-cage bars at z = 0.80 and x = ±0.74, seats z 0.2–0.7 |

## WRC97 prompt for GPT-6.3 Astra

> First read the brief at
> https://raw.githubusercontent.com/sagizarbel-cloud/rally-sim/claude/project-thread-4h1o93/assets/car/README.md
> and use the section "Realistic profile: WRC97 at true size". Reference photos are in
> https://github.com/sagizarbel-cloud/rally-sim/tree/claude/project-thread-4h1o93/models/WRX_STi_pictures.
>
> Rebuild the car you made before, keeping its style, detail and materials, but at the REAL
> dimensions of the 1997 Subaru Impreza WRC this time, and export it as `body_wrc97.glb` (keep the
> same `wheel.glb`). Blender, metres, Z up, the car facing +Y, origin at the centre of a box
> 1.77 m in X, 4.34 m in Y and 0.50 m in Z. Ground at z = −0.43; roof at z = +0.96, so the car is
> 1.39 m tall. Length 4.34, body width 1.77. Wheel centres at x = ±0.755, y = ±1.26 (front at +Y),
> z = −0.09, for tyres of radius 0.34 and width 0.26, with arches and flares wrapped tightly around
> them. Match the real proportions in the photos: a long low bonnet, a low glasshouse, the
> four-door saloon roofline, the big rear wing and the bonnet scoop. The previous version was too
> short and too tall; the length, roof height and wheelbase above are the fix. Keep the cabin a
> hollow shell with no dash, seats, cage or steering wheel, but leave room inside for the game's
> own: roll-cage bars at z = 0.80 just inside the roof, and the driver's eye at
> (−0.35, −0.16, 0.72) with a clear view through the windscreen. Materials named exactly `Livery`,
> `Flare`, `Glass` (alpha blend, alpha 0.2), plus at most three more; at most 50,000 triangles.
> Apply all transforms before export. Afterwards report the triangle count, material names and
> bounding box, and render a three-quarter front view and a side view.
