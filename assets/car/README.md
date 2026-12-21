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
