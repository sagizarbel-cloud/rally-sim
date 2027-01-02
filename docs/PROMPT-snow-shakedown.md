# Astra build brief: SNOW SHAKEDOWN

For GPT-6.3 Astra in Codex on the Mac. Written by Claude on 2027-01-02 from sagi's words and two
photos. sagi judges look and feel by driving; Claude tests the build before sagi drives it.

## What sagi asked for

> start working on a shakedown that is like the current one but has snow like these two images, use
> astra for the build, the vision is having the car drift through the snow while digging a little and
> making ruts behind it, having a real feel for the snow where the banks are soft and brake the car and
> interact with it, the car plows the snow as it goes through it, with some small parts of the track
> having fresh deeper snow then others which are driven through with visible ruts already, and at night
> having snow fall down and rush at the headlights as the car drives fast.

The photos are in `/Users/sgyzrbl/rally-sim/snow_brief/`. Look at them before you start and again when you
judge your pictures. They are someone else's photos and the repo is public: never commit them or cut
textures from them.

- `snow-ref-forest.png`: overcast. Snow-laden conifers close to both sides, arching over a
  smooth white road with two faint tracks. Soft rounded verge, almost no contrast in the snow.
- `snow-ref-road.png`: low sun, blue sky. A wide road of packed snow polished by traffic,
  many fine tyre lines along it, long blue tree shadows across it. Loose ploughed banks at knee height,
  lumpy on the sunlit side, smooth and deep under the trees. Bare trunks below, snow on the boughs, dry
  grass and twigs sticking out of the bank.

## The result

A sixth `[B]` entry and Tab map row, **SNOW SHAKEDOWN**, started with `-- --map=snow-shakedown`. It uses
SHAKEDOWN's road (same seed, route and width), so the two can be compared corner by corner. Time trial,
ghost, pace notes, respawn and the other five maps work as they do now.

### 1. The snow is a soft layer with a depth, and one map owns it

- Below the snow is the existing hard ground. Above it lies snow with a depth and a firmness at each
  place. Drawing, grip, drag, spray and sound all read that same map, so what the driver sees is what the
  tyre feels.
- Suggested starting depths, all exposed for tuning: driven road 2 to 4 cm of loose snow on a packed or
  icy base; **fresh patches** 15 to 25 cm; verge banks 40 to 70 cm, deeper on the outside of bends.
- Most of the road has been driven: two main ruts on the racing line (`line_offset_at`, `track_at`) with
  many finer lines around them, as in the second photo. They are wider and cut in bends.
- Fresh patches are small and few: about 8 to 12 of them, 25 to 70 m long, together 10 to 15 % of the
  stage, placed from the seed where drifting snow would really lie (open gaps, lee of a bank, shaded
  dips), with soft ends. Some cover the full width, some only half, so the driver can pick a line. They
  can be seen coming: unbroken and smoother. Keep them out of the last 60 m before a hairpin.

### 2. The car works the snow

Use physical functions, with the constants exposed and their source or "estimate" written beside them.
CRREL's snow mobility reports (95-1 Cold Regions Mobility Models, 95-7 Motion Resistance) and
Bekker/Wong pressure-sinkage are starting points. `scripts/terrain.gd` has a working dig model for dirt.

- **Wheels sink, pack and dig.** Load compresses the snow until it carries the tyre; wheelspin and
  sliding dig further, down to the base. The wheel and the car's ride height follow it smoothly.
- **Ruts stay.** Each tyre leaves a real, lit groove with pushed-up edges, as wide as the tyre's path: a
  narrow line when rolling, a broad swept fan when drifting. They are still there when the driver turns
  round, or comes back later in the same session. `[R]` gives fresh snow, as it gives fresh tyres.
  Driving in an old rut is easier than in fresh snow, and the rut's walls nudge the tyre a little.
- **Snow slows the car.** Packing and pushing snow costs force at each wheel, growing with depth and with
  sideways motion. A fresh patch is felt as a soft pull, more on the side that is deeper.
- **The body ploughs.** Where the snow is higher than the sump, bumper or sills, those parts push it:
  force follows depth, width, snow density and speed squared, plus a small constant part. Snow is moved
  out of the way, thrown up and piled beside the car. Nothing is deleted without somewhere to go.
- **Banks are soft.** Entering one brakes the car, pulls the nose or tail in, leaves a car-shaped trench
  and throws snow. It must never act as a wall, ramp or launch pad. Leaning a drift on a bank should be a
  usable technique; going in deep at speed should stop the car within a few lengths, not in one tick. The
  car must then be able to get out, or respawn. Trunks and rocks behind the bank stay solid.
- **Sideways on snow.** A sliding tyre piles loose snow against its side and gains some force from it, so
  the car should settle into a long, controllable drift and not spin on ice. Fit studded winter tyres on
  this stage by default: studs dig into the packed base, so scraping the loose snow away gains grip.
  Do not change tyres, mass or the tyre model on any other map: a run there must be unchanged.

Estimated grip to start from, as a share of the existing asphalt value: packed snow with studs 0.45, loose
snow on top 0.35, polished ice 0.30. Give each a Tab slider, and one for bank stiffness, one for fresh
depth and one for snowfall.

### 3. Snow in the air

- Two new effects, and use these names everywhere: **snow spray** (clumps and sheets thrown by the tyres
  and bumper, falls back quickly) and **snow powder** (the fine cloud that hangs behind the car). They
  replace dust plumes and gravel particles on this stage. Amount follows the snow actually moved, so a
  drift or a bank throws much more than a straight run. The powder must not hide the car in chase view.
- **Night snowfall.** At night it snows. The flakes live in the world, not on the screen: standing still
  they drift down with a light wind; at speed they rush at the driver from the point ahead and stretch
  into streaks by their own speed relative to the camera. They light up in the headlight beams, are
  nearly invisible outside them, and never fall inside the cockpit. This should feel like a tunnel of
  snow at 120 km/h and still let the driver read the road: bright flakes very close to the camera must
  not flash white over the picture. Off by day; the Tab slider can turn it on at any hour.
- At night, snow lit by the headlights must look white and not burn out.

### 4. The look

- Match the photos: blue shadows, warm sun, fine glitter only near the camera, soft rounded banks, no
  tiling. Snow should not be pure white: keep room for its relief to show.
- Snow-laden spruces near both sides (snow on top of the boughs, dark green below), some bare birches and
  twigs, dry grass through the bank. Boards, rocks, tunnel mouth, gate and spectators get snow or winter
  clothes where it is cheap, and nothing green or dusty stays. The sealed stretches are packed snow too.
- Detail comes from pictures and shading, not from triangles. Paint the pictures with a script under
  `tools/`, as `tools/stage_scenery/make.py` does. Anything from outside must be CC0 and credited.
- Distant hills, sky and haze become a winter day. All four times of day must work.

## Things in this code that will bite

- Read `CLAUDE.md` first: it holds the project rules and applies to you in full. Then
  `docs/COMMANDS.md`, and in `scripts/`: `stage_def`, `stage_area`, `stage_chunks`, `stage_forest`,
  `stage_scenery`, `ground_map`, `terrain`, `effects`, `vehicle_m2`, `time_trial`, `world`. Search
  `CHANGELOG.md` before debugging.
- GREECE SHAKEDOWN is the pattern for adding a stage: `StageDef.named()`, `time_trial.gd` (`NAMES`,
  `LAT_MAX`, `MAP_FLAGS`), `world.gd`, one shared `StageArea`. Copy new fields in `duplicate_def()`.
- The stage ground has one point every 1.4 m. Tyre ruts need about 5 cm, so the worked snow needs its own
  finer layer near the car, with saved tiles behind it. It must meet the coarse snow without a step, a
  gap or a visible moving edge, in every camera and in the mirror.
- `stage_chunks.gd` builds ground on a time budget from a pure function of place and seed. Keep worked
  snow out of it, or chunks will depend on the order they load.
- The wheels are rays on layer 1 and read the chunks. The car's body touches a separate seamless ground
  (`lay_car_ground`, layer 8), made to cure stops and launches at chunk seams. Do not put solid snow on
  either layer: re-cooking a collider under a moving car brings those faults back. Apply the snow as
  forces and as a wheel offset. SHAKEDOWN's existing 28 cm berm is solid: under the snow it must not act
  as a hidden kerb.
- The ground is asked about many times per physics tick (120 Hz). Look the snow up in an array, do no road
  search and make no dictionary per call.
- Shadows on the stage ground are baked into it; the snow layer has to receive the same ones.
- Updating a picture with `Image.set_pixel` per point is slow. Work on packed arrays, upload only the part
  that changed, and do it at most once per drawn frame.
- Snow shaders cover the whole screen on a fanless M1, so each texture read counts. Overlapping see-through
  particles are the other known cost; `shaders/dust_plume.gdshader` does fog once per puff for that reason.

## Boundaries

- New branch `astra/snow-shakedown` from `origin/claude/project-thread-290zhk` (that is `main` plus this brief), in a new
  git worktree `/Users/sgyzrbl/rally-snow`. Commit after each part. Do not push or merge.
- Work only in that worktree and in your own files in `/tmp`. Read from `/Users/sgyzrbl/rally-sim` if you
  must, but change nothing there beyond `git fetch` and `git worktree add`. Leave all other folders alone and never ask for access to them.
- Godot 4.4 only. No network use by the game.
- The other five maps must not change in look, physics or cost.
- Speed comes from cheaper methods, not from lower resolution or switched-off effects. Aim for at most
  1.5 ms per frame over SHAKEDOWN by day, and the same again for night snowfall, on `-- --bench`.

## Order of work

Do it in this order and commit each, so there is something to drive early:

1. The stage itself, white, with its depth map, grip, fresh patches, ruts already there, and scenery.
2. Wheels: sinking, ruts that stay, drag, studs.
3. Body and banks: ploughing and soft stops.
4. Spray, powder and sound.
5. Night snowfall.
6. Speed, then the look against the photos once more.

**Stop after part 3, say "snow part 3 finished", and give the play command.** sagi drives that before
parts 4 to 6 are fixed in place. Carry on with part 4 meanwhile, in separate commits.

## Prove it

Write `tests/test_snow_shakedown.gd` in the style of the other tests; it must fail when the feature it
checks is switched off. With the WRC97 v6, the default car:

- a rolling pass leaves ruts of the expected depth; a sliding pass leaves wider ones; they are still there
  after driving 500 m away and back; `[R]` clears them;
- coasting from 80 km/h: a fresh patch slows the car more than the driven road, and a second pass in the
  same ruts less than the first;
- into a bank at 10, 25 and 45 degrees and at 50, 90 and 130 km/h, both sides, several places: no tick with
  more than 3 g of deceleration from snow alone, no upward speed over 1.5 m/s from the bank, no rollover
  caused by it, and the car stopped or slowed within a believable distance. Report the numbers;
- the amount of snow piled beside the car matches the amount moved, less what was packed (within 15 %);
- a scripted drive of the whole stage reaches the finish without a reset, by day and by night;
- the same scripted run on SHAKEDOWN and the rally loop gives the same path as before your work;
- all existing tests still pass. `check.sh` always tests `/Users/sgyzrbl/rally-sim`, so in the worktree
  run its Godot command with your own `--path`, after one `--import`. Commit `.uid` and `.import` files.

Run `--bench` with the Mac on mains, cool and untouched; if it is not, say so and do not guess a number.
Another build's speed test may be waiting for the same quiet Mac. If a Godot bench is running, wait.

Take pictures in the game and look at each: driver's eye and chase view on the driven road, in a fresh
patch before and after driving it, mid-drift, in a bank, looking back at the ruts, all four times of day, and
night snowfall standing still and at 120 km/h. Set the two photos beside them and fix what is off.

Update `CHANGELOG.md`, `docs/COMMANDS.md` and the names table in `CLAUDE.md`. Do not claim that it feels
right: only sagi can say that.

## When you stop

Give the exact play command, the test results with numbers, the pictures' folder, what is measured and what
is an estimate, anything that failed or was left out, and the three things most worth sagi's attention
while driving.
