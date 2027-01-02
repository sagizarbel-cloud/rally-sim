# Changelog

Newest first. One entry per working day, grouped by what changed and why it mattered — not a
copy of the commit log. **`docs/ROADMAP.md` remains the authoritative state**; this file is the
history of how it got there, so a future session can answer "when did this change, and why?"
without reading every diff.

**Keep it current:** add an entry when a plan phase closes, when a bug is fixed, or when a
measured finding changes what we believe about the car. Feel verdicts belong here too — they are
the only verification this project has for feel, and they are otherwise lost in chat.

**Write entries to be SEARCHED, because that is what this file is for.** Its main job is
forensic: when something breaks, or an old bug comes back, this is where you grep for hints
before touching code. So every entry must name the **symptom in the words you would use while
driving** — "inside rear wheel cooking on gentle turns", "car pogos above 400 km/h", "top speed
capped around 130", "launches on grass feel like ice" — not only the mechanism or the name of the
fix. A symptom you cannot search for is a symptom you will diagnose twice. Record the measured
numbers alongside it (before/after, per-wheel loads, distances), since a recurrence is usually
recognised by the numbers drifting back rather than by the symptom returning in full.

---

## 2027-01-02 SNOW SHAKEDOWN

- Part 1. Same route and width as SHAKEDOWN. No hidden hard berm under the soft verge. Estimated 35 mm driven, 200 mm fresh, 540 mm bank. Seeded hollows and existing traffic set local depth. Drive verdict pending.
- Part 2. Wheels compress and displace snow on a persistent 5 cm grid. A 120 Hz straight launch moved 0.439 m³ by tick 600 (0.326 packed, 0.112 piled). R clears the tiles. Separate winter bests even when road fingerprints match.

- Part 3. Hitting the bank uphill at 130 km/h gave up to 8.24 m/s upward speed even without the berm. The old hillside rose under the first 6 m. Carry the road bed out 7 m before blending it back. Bumper, sump and sill now clear the snow, with horizontal pressure and a shared 2.65 g limit. 72 entries at 88/112/125/175 m, measured until 30% speed loss or 2.5 m beyond edge (before solid trees). On the 7% uphill bend compare vertical speed with grade, see test. A 0.4 s coast from 80 lost 0.96 km/h on driven snow, 7.76 fresh, 1.69 on the repeat. Rolling cut 24 mm, total swept width 0.50 vs 1.05 m sliding.

- Part 4. Snow spray, snow powder and a procedural crunch follow the volume worked per second. No gravel on sealed winter sections.

- Part 5. Night snowfall is world-space with projected relative motion and a car exclusion volume. Tab −1 follows time of day.

- Part 6. A deep bank let the car creep through cells the blade had just cleared. Sampling the leading edge and accounting for stopped momentum and wedge pressure brought 50/90/130 km/h down to walking speed in 14.3/22.3/35.3 m. The revised coast from 80 lost 0.96/12.61/2.68 km/h on driven/fresh/repeat snow. No rollover in 72 angled entries. The 175 m uphill reached 4.624 m/s vertical, 1.057 m/s above the estimated climb. Both timed runs finished in 424.442 s.
- Smoothed dotted piles and gave GPU pages shared borders. The winter trees use a generated picture and bare forks. The M1 at 2880 × 1800 measured 16.99 ms SHAKEDOWN and 16.44 ms winter day. Night snowfall added 1.05–1.42 ms median, 2.30 ms p95. [Test details and limits](docs/SNOW-SHAKEDOWN.md).
- After Astra's build, from pictures next to sagi's photos ("banks look flat", "ruts hard to see", "no snow flying", "headlights burn the road white"):
  - Banks: the ploughed edge rose smoothly and stayed level, so it read as flat ground. It now has a lumpy crest and lower snow behind it, in the physics and the picture alike. Deep stops got shorter: 50 km/h 14.3 to 11.5 m, 90 km/h 22.3 to 20.7 m, 130 km/h 35.3 to 34 m.
  - Ruts: two wandering pairs of ruts on the driven line, darker packed road, stronger shading on the ruts the car cuts. The even "ski piste" lines are broken up.
  - Snow spray and snow powder read only one tick of digging per frame and lumps lit as grey dots. They now sum all the snow moved, keep a third of the car's speed, and are lit like the ground.
  - Night: lamp light on snow and trees rolls off earlier, so ruts stay visible in the beam; flakes in the beam are brighter and streak longer.
  - Checked headless: whole stage at up to 104 km/h in 282 s, no reset, spin or jolt (dry SHAKEDOWN 272 s). From a full-brake dive into the bank, reverse got out in 6 of 6 (2 to 13 s), first gear in 4 of 6. No M1 frame time since these changes, no drive verdict.
- Regression harness cleanup. The standalone collision test printed 144,000 missing action errors despite passing. Register the same inputs as the game and free the setup world in both collision and puncture tests.

## 2027-01-02 (the road no longer launches the car or stops it dead, both shakedown stages)

Grep words: *launches the car in the air*, *stops completely for no reason*, *tires clip the road*, *invisible kerb*, *hits nothing and stops*, *rolls on a smooth road*,
*chunk seam*, *ghost collision*, *nose digs in*.

- **sagi:** "when driving shakedown- mainly on greece, the tires sometimes clip road in a way that launches the car in the air or makes it stop completely with no
  valid reason". Reproduced with a self-driving car in the middle of the road: GREECE SHAKEDOWN at 3629 m, 94 to 62 km/h in one tick and 4.5 m/s upwards; SHAKEDOWN at
  2080 m, 96 to 60 km/h. Both then rolled over.
- **It was the floor, not the tyres** (the wheels are rays). Two causes, both there before GREECE SHAKEDOWN; its narrow road and sharper dips only show them more:
  1. *Seams.* Every 45 m ground chunk is its own collision shape, and the physics engine only smooths edges inside one shape. All the dead stops were 0.00 m from a
     chunk border. The car's body now touches one seamless piece of ground that is copied from the chunks and moves with it (`StageChunks.lay_car_ground`, layer 8).
     The wheels still read the chunks. Cost in the cloud: 11 us a tick on average, 0.6 ms in the tick it moves (every 22 m).
  2. *A box for a floor.* The solid lower body was a box with an upright front 16 cm above the road, so it dug into rises. It now has a flat floor between the axles, and
     a nose and tail that rise 25 cm (`_underbody`), like a rally car's sump guard. All cars. The front lip of the bumper can dip into the ground for a moment.
- Measured with `tests/test_ground_seams.gd` (body pressed 10 cm into the road at 94 km/h, 600 m of each stage): 27 ticks where it was caught before (worst 26 m/s lost in one tick), 6 with only the seamless ground,
  0 with both. It fails on the old code. Eight self-driven rides down the middle, 8.5 km, up to 142 km/h: no jolt at all.
- Still solid, on purpose: tree trunks (from 1.9 m off the gravel), big rocks and the earth bank. Hitting those stops the car.

## 2027-01-01, late (GREECE SHAKEDOWN after the first drive: new road, chase view frames, oaks)

Grep words: *every turn feels the same*, *every turn is a 3 or a 4*, *hairpin feels like a 2*, *no room at the apex*, *chase view drops frames*, *45 fps*,
*braking signs too big*, *too many braking boards*, *rocks on the cliff*, *tunnel of trees*, *branches over the road*, *trees cost fps*.

- **sagi's drive verdict:** "runs very well on the cokcpit view and dash view, on all times of day, the chase view tho does drop frames to about 45fps most
  of the time. it looks good but im not sure about the turn generation, every turn feels like a 3-4 and the hairpin feels more like a 1 or a 2".
- **Turns.** Counted: 48 of 67 bends were a 3 or a 4, none a 1 or a 2. The generator weaves along a line with one wavelength, so it has one radius.
  Stages with `StageDef.paced` are now planned bend by bend (`StageGen._plan_road`): passages of fast, flowing and slow bends, and four legs joined by
  three hairpins. Now 33 bends: 3 hairpins, three 1s, five 2s, eight 3s, two 4s, seven 5s, five 6s, at 34 to 144 km/h by the co-driver's
  speed estimate. Hairpins turn 152 to 158 degrees at 10.7 m (was one, 41 km/h). SHAKEDOWN's road is the same as before.
- **Apex:** the gravel reaches up to 2.2 m further on the inside of a tight bend, from the sight distance a cut road is built for (`apron_at`). Bank, ditch
  and trees stand back with it. Widening elsewhere stops at 3.4 m, or a hairpin is cut straight.
- **Boards, both stages:** 62 % of the size, and only for a hairpin, a 1, a 2, or a bend that tightens to one. SHAKEDOWN keeps three, for its hairpin.
- **Rocks:** on top of the bank, none in its face. **Oaks:** boughs over the road on about 45 % of the stage, 6.4 m up, from alternate sides.
- **Chase view frames.** The tree wall's leaf pictures were full squares tested for holes all over, which also hides nothing behind them from the GPU, and
  they were tested again for shadows. Cut along their outline now, with a solid middle and only the rim tested. Same road, same camera, software
  renderer: the wall 580 -> 165 ms of a 2010 ms frame (-70 %), before the oaks. With the oaks the whole frame is about 30 % below the old wall with none. The dash view
  gains the same. The view along the road is shorter too: 294 m (was 402), so 324 m is loaded and 31 to 43 ground chunks (was 48 to 54).
  **Not measured on the M1**; the software renderer shows which part costs, not the fps.
- Streaming (cloud): no hole and no missing road at 150 and 190 km/h.

## 2027-01-01, evening (GREECE SHAKEDOWN: a second stage, narrow, walled in by trees)

Grep words: *new stage*, *greece*, *narrow road*, *road too wide*, *too much background*, *trees too close*, *valley side*, *steep bank*,
*ditch*, *LOADING when changing map*, *wrong pace notes after changing map*, *stage ends in the sky*, *dark upright line in a tree*.

sagi, on the mock-up: "looks great- i think crowding the trees much closer to the road would help reduce the amount of background visible thus
rendering less object at all times ... or making hedges/shorter trees behind the main row". So the trees hide the far ground, and what they hide
is not built. `scripts/stage_hillside.gd`.

- **Road:** 5.1 km, 3.9 m wide on the straights (SHAKEDOWN 7.5), 5.3 m in the bends, up to 8.9 m at the hairpin. Unsealed all the way.
- **Sides:** ditch, 3 to 4 m earth bank and rising ground on the uphill side, loose lip, grass shelf and valley on the other. The sides follow the
  landform: hill on one side for 2140 m, on the other for 1620 m, level in between. No crash barrier: the valley is a real drop.
- **Wall:** a front row of birch, oak and pine from 1.9 m off the gravel, a hedge, then spruces and pines. 6005 solid trunks, 1227 within 3 m of the
  gravel. Short gaps open on the valley (4 % of the stage), with plain mountain shapes behind them.
- **Less drawn, by design:** the longest view along the road is measured from the wall (402 m), so 432 m of road is loaded and not 725 m. Chase view
  at 800 / 1500 / 2600 / 4000 m, same car: **277-292 draw calls against SHAKEDOWN's 435-474 (-37 %), 255k-295k triangles against 440k-566k (-45 %)**,
  48-54 ground chunks against 148-163. The ground grid is finer (0.94 m) so that the ditch shows. **M1 frame time not measured**; many overlapping leaf
  pictures can cost the GPU more than the triangle count says.
- **Streaming (cloud):** 150 and 190 km/h without a hole or a missing piece of road; 1.4 and 1.8 ms a tick, SHAKEDOWN 1.2 at 150. Past 20 m from the road
  only every fourth ground point is computed, the rest blended (40-80 -> 16-26 us a point).
- **Two stages, one StageArea:** `load_stage()` swaps them in place (3.3 to 3.7 s in the cloud, "LOADING" shown). Pace notes, timing and the Tab stage sliders
  follow. SHAKEDOWN's road, ground, trees and boards hash the same as before.
- **Trees as crossed pictures:** one seen end-on is a dark upright line, so a card thins out as it turns end-on (`thin` in `PLANT_SHADER`, wall only).
  The wall never fades or grows in with distance; only the grass does, leaf by leaf, out to 110 m.
- Found on the way: the hill's outer end stood in the sky seen from across the valley (the ground now falls again behind a crest); a 6 cm
  step at the gravel's edge where the ditch began (both shapes now start from the gravel's own height).
- Not judged yet: grip, pace and whether the trees are too close. That is sagi's drive.

## 2027-01-01, night (SHAKEDOWN's small trees: real shapes, no more growing out of the ground)

Grep words: *trees pop up*, *trees grow out of the ground*, *small trees look flat*, *small trees out of place*, *bush looks like a green boulder*,
*grass dissolves in the distance*.

- **sagi's drive verdict on PR 29: "the scenery adds to the visuals but the growing trees pop up are a distracting and the small trees look a bit
  out of place next to the big 3d ones".** Cause: young spruces, birches and bushes were flat pictures that rose out of the ground 56 to 72 m ahead.
- Now they are plain 3D shapes built like the big spruces (ragged drooping layers), and belong to the forest (`StageForest._young`), so they are in a
  ground chunk at every detail level and come into view with it. Birches and bushes stop at 450 m. Trees over 4 m have a solid trunk; they stand no
  nearer the road than the big ones. Bushes can be driven through.
- Grass, ferns and flowers stay pictures, but fade in leaf by leaf at their full size, each at its own distance (43 to 78 m), instead of rising.
- The first birches and bushes were made of round clumps: balloons on sticks and floating boulders. Don't go back to clumps.
- Tab "Stage plants" and the `PLANTS` bench row now cover the grass, ferns and flowers only.
- Cost in the cloud, against PR 29 at six spots: +15k to 27k triangles (4 to 6 %), +27 to 48 draw calls, streaming 0.84 -> 0.86 ms a tick, worst 1 %
  3.2 -> 3.7 ms, no holes. **M1 frame time not measured.**

## 2027-01-01, evening (WRC97 v6 is the default car; `git pull` refused on the Mac)

Grep words: *pull did not work*, *new scenery not there after the pull*, *local changes would be overwritten*, *which car does it start in*,
*tiny spectator in front of the car at the start*.

- **Default car: WRC97 v6**, in the works 1998 Monte Carlo livery (sagi: "make the monte carlo realistic wrx the default car"). It was Astra's WRC97.
  Same geometry and physics, so handling is unchanged. `--car=astra` starts the old one. Bench runs now draw v6 too: compare with older numbers
  only after adding `--car=astra`.
- **sagi after PR 29 was merged: "trying it didnt work".** The Mac was still 8 commits behind. `git pull` had refused, because two tracked files were
  changed there: `vehicle_m2.gd` (the import turns the leading spaces of two comment lines into tabs) and `project.godot` (left over from trying
  Godot 4.6). The two comment lines are now saved the way the import writes them, so that it has nothing left to change there.
- The shader warm-up drew one tiny spectator, stone and board in front of the chase camera for the first half second. Now too small to see.

## 2027-01-01 (foliage, rocks, braking boards and spectators on SHAKEDOWN)

Grep words: *verge is bare*, *no bushes*, *no stones beside the road*, *distance boards*, *braking marker*, *150 100 50*, *spectators*,
*hit an invisible rock*, *grass pops in*, *plants float*, *board in the wrong place*.

sagi: "add some more foliage, rocks, distance posts to hard breaking zones (150m,100m,50m), maybe some spectators etc.".
All of it is `scripts/stage_scenery.gd`; the pictures are painted by `tools/stage_scenery/make.py`.

- **Plants:** grass, dry grass, ferns, fireweed, blueberry, willow, young birch and spruce, as crossed picture cards (4 triangles each), 290 to 530
  per 45 m of road in the three places counted. Laid out on a worker thread from the ground chunk's own samples. They sink into the ground between
  about 30 and 72 m instead of blinking out. Nothing to hit.
- **Rocks:** one stone shape, scaled and turned. Radius 0.42 m and up is SOLID, like the trunks, and none lies closer than 4.5 m to the road edge.
- **Boards:** before the bends the co-driver gives a braking word to, so they follow the car's own speed profile. On the outside of the bend.
  Left out where they would stand before the previous braking bend. Today's stage: full sets at 1055, 1908, 2519 (hairpin), 2925 and 4504 m,
  only the 50 at 3045 m. They fall when hit and stand again once the car is 300 m away.
- **Spectators:** eight groups behind tape, at the start, the finish and six tight bends, on the higher side. Arms go up when the car is near.
  The forest leaves those places open, so a few spruces are gone there. They are pictures: the car drives through them.
- Tab: "Stage plants", "Stage braking boards", "Stage spectators".
- **Cost, cloud, same drive before and after:** streaming 0.75 -> 0.81 ms a tick, finishing a chunk 0.79 -> 0.95 ms, no holes in the ground.
  At four places, 22 to 29 more draw calls (on about 400) and 54,000 to 72,000 more triangles (on about 450,000).
  **Not measured: frame time on the M1** (`--map=shakedown --bench "--bench-rows=baseline,SCENERY,PLANTS"`). No drive verdict yet.
- **Trap:** `StageForest._u(hash >> 9)` never passes 0.25, because a hash has 31 bits and `_u` reads 24. It made every stone small. The scenery uses
  `_more()` instead. The spruces still have it in their width and brightness, left alone because fixing it changes every tree.

## 2026-12-31 (the car pulls away at part throttle again)

Grep words: *car doesn't move at part throttle*, *stuck in first gear*, *engine hums at 1100 rpm and nothing happens*,
*only drives off at full throttle*, *hill start stuck*, *standstill hold*.

- **Symptom:** from a stop, 30 to 65% throttle often left the car standing in first gear, the engine at about
  1050 to 1156 rpm, mostly uphill and on tarmac. Full throttle drove off, so it showed on a pad trigger and not
  on the keyboard. Came in with the standstill hold (PR 20, 2026-12-29).
- **Cause:** the hold stops a wheel when friction can absorb everything that turns it. It weighed the LIVE road
  force, which balances the engine as soon as the wheel slips a little, so a gentle start always looked "at rest".
- **Fix:** weigh the road force on a wheel at rest (`Fx_rest`). Distance after 4 s, 15% hill on tarmac, 65% throttle:
  0.21 m before, 6.89 m now, 6.81 m with the hold off. Flat tarmac at 30%: 0.01, 4.06, 4.07 m.
- **Unchanged:** brake and handbrake hold an 18% slope (0.00 m), with no pedals the car rolls down it (9.65 m in
  4 s, in gear and in neutral), and after braking from 60 km/h nothing shakes. 30% throttle on a hill of 8% or more
  is too little to climb, with or without the hold.
- **New test:** `tests/test_standstill.gd` covers all of this. The old code fails 8 of its cases.

## 2026-12-29, night (normal maps on the whole starting map)

Grep words: *starting map looks flat*, *rally loop has no stones*, *dirt circle flat colour*, *grass is one colour*, *drag strip plain*,
*guard rail flat*, *ground darker with a custom shader*.

sagi, about the SHAKEDOWN entry below: "i meant the starting map where the dirt loop is, all of it should have normal maps also".

- **Ground:** the rally loop and dirt circle show stones, the grass tufts, the asphalt ring and drag strip chippings. Same pictures as SHAKEDOWN.
  `shaders/stage_ground.gdshader` reads only the pictures of the surfaces a pixel shows; how much of each comes from `GroundMap.blend_at()`,
  which the ground's colour now comes from too. The dirt circle's ruts still darken, and their stones are pressed flat.
- **The worn line** on the rally loop keeps its colour and shows the road's stones at a third of their height.
- **Props:** bark on the trunks (`bark.png`, new), leaves on the crowns, light relief on posts, poles and gates, and the guard rail is lit as a W beam.
  `scripts/surfaces.gd` makes these materials.
- Shapes, grip and base colours are unchanged. Tab "Graphics ground detail" OFF gives the old picture: compared pixel by pixel on the rally loop,
  the grove and the drag strip, at most 2 of 255 levels apart. It is a global shader value now, `ground_detail` in `project.godot`.
- **Trap:** a custom shader lights with Lambert unless it says `diffuse_burley`, which StandardMaterial3D uses. Without it the sunlit ground came
  out up to 18 levels darker at low angles. The tunnel shader from PR 26 had the same fault, and less sheen than before; both fixed here.
- **Not measured: frame time on the M1.** `--bench` only drives SHAKEDOWN, so compare fps on this map with Ground detail ON and OFF. No drive verdict yet.

## 2026-12-29, night (normal maps on SHAKEDOWN's asphalt and the start tunnel)

Grep words: *asphalt looks flat*, *asphalt looks like gravel*, *tunnel is plain grey*, *start area has no texture*, *normal map asphalt*,
*asphalt ripples like water*, *slanted lines on the tunnel wall*.

sagi: "also add normal maps to the asphlat at the shakedown and to the materials at the start area".

- **SHAKEDOWN's asphalt** had no picture of its own: it was a flat grey with 15 % of the gravel's stones showing through. Now
  `assets/ground/asphalt.png` (2.5 m of rolled chippings) gives it relief, light and dark, and worn chipping tops.
  It is only read where the road is sealed, so gravel stretches read no extra picture.
- **The start area** was read as the pad and the tunnel behind the SHAKEDOWN start: three single colours. The pad and the roadway use
  the asphalt picture, the walls and roof `concrete.png` (casting joints, tie holes, bubbles). `shaders/built_surface.gdshader`.
  The finish tunnel and the calibration map's tunnel are the same build, so they changed too. Base colours, shapes and grip are unchanged.
- Tab "Graphics ground detail" OFF turns all of it back to the plain look.
- Found in the pictures: road dents 2 mm high made the asphalt shine like rippled water at a low angle (now 0.5 mm), and a second,
  turned reading of the concrete drew slanted joints on the walls (now asphalt only).
- Checked with cloud screenshots at one time of day. **Not measured: frame time on the M1**
  (`--map=shakedown --bench "--bench-rows=baseline,GROUND"`). No drive verdict yet.

## 2026-12-29, night (cockpit steering wheel turns 544 deg each way)

Grep words: *steering wheel barely turns*, *cockpit wheel rotation*, *wheel lock to lock*, *540 degrees*, *steering wheel spins too fast*.

sagi: "i want to make the wheel turn at lest 540 deg, now it barely turns 180 deg to each side".

- **Cause:** the cockpit wheel was the key or stick input x a fixed 2.4 rad, so it stopped at 137.5 deg each way and ignored the car.
- **Now it is geared to the front wheels**: front wheel angle x `steer_ratio`. The ratio went from 15 to 16, so the 34 deg lock is 544 deg each
  way (1088 lock to lock) at a standstill. The lock is cut with speed as before, so the wheel shows that too: 356 deg at 160 km/h, and more
  on opposite lock in a slide.
- **The car steers exactly as before**; only the picture changed. The ratio also divides the HUD's `steer Nm`, which now reads 6% lower.
- **Hand speed:** the wheel spins at most 1500 deg/s (`steer_wheel_max_rate`, an estimate). A stick goes lock to lock in 0.17 s, which would be
  over 100 deg per frame at 60 fps. The tyres do not wait for it.
- New test `tests/test_steering_wheel.gd` (all four cars). Not driven yet.

## 2026-12-29, evening (solid roof and sides; 0.9 drag and 55/45 are the defaults)

Grep words: *car sinks into the ground upside down*, *roof goes through the ground*, *car can't roll*, *stuck on its roof*,
*collision roof sides*, *visual damage panels*, *top speed lower than before*.

sagi: "i want added colissions for the roof and sides of the car- for the future where we might add visual damage and so the
car could roll", "make the default values for the car 0.9 drag and 55/45 diff (back front)".

- **Cause: only one flat box was solid**, 0.50 m tall, up to about the wheel arches. Upside down the car sank 0.73 to 0.83 m into the
  ground and stayed there on the box's flat top. Now `_build_collision()` adds sides, roof and rear wing, measured off the body meshes
  (WRC97 cars and the two older cars have their own). At rest on its roof at most 0.06 m of any car is in the ground.
- **Rolls carry on.** Thrown through the air at 54 km/h and turning over: every car tumbles across its roof and ends on its wheels, where all
  four ended upside down and sunk in before. WRC97 v6 sideways into a 1.5 m bank at 100 km/h: full 360 deg roll (before: 182 and stuck).
  It still takes a real trip to roll it; sliding on flat ground does not. The tyres' sidewalls are not solid, so a low kerb trips it less than a real one.
- **For visual damage later:** each part is its own node (`SolidLower`, `SolidSides`, `SolidRoof`, `SolidWing`), and a contact can be traced
  to it by name; the new test does that. The damage model itself is unchanged and still counts only horizontal hits.
- **Driving is unchanged by the shapes.** The older cars' turning inertia used to come from the box, so the same figure is now written out
  (2122 / 2175 / 622 kg m2, identical). 60 s on the RALLY LOOP with the old settings: box car 1149.17 m both ways, v6 1140.8 m both ways.
- **Defaults**, all cars: `drag_k` 0.7 to 0.9, `torque_split` 0.5 to 0.55 rear. v6 after 60 s flat out: 217 km/h (was 236); 0 to 100
  5.72 s (5.68). Flick 22 deg (23). A 40 deg slide at 100 km/h takes 3.1 s to catch at half throttle (2.8).
- New test `tests/test_car_collision.gd`. Not driven yet; the cost on the M1 is not measured (3 more simple shapes).

## 2026-12-29 (FPS drops hard on SHAKEDOWN when the DIRT/DUST PLUMES kick up, chase camera only)

Grep words: *fps drop chase camera*, *plumes drop the fps*, *cockpit camera fixes it*, *dust covers the car*,
*dust fills the screen*.

- **Symptom**, user: *"the fps drop hard when having the plumes kick up during the shakedown with the
  chase camera - having cockpit camera fixes it"*.
- **Cause, counted**: the chase camera sits 4 m behind the car, so it flies through its own dust. The big
  plumes are up to ~13 m wide a fraction of a second after birth, so each puff between car and camera fills the
  screen. Full screens of dust blended per frame (cloud probe, four wheels emitting, average / peak; the count
  does not depend on the GPU): 36 km/h 1.1 / 2.4, 65 km/h 2.5 / 5.1, 90 km/h 4.1 / 7.2, 137 km/h 9.0 / 11.4.
  Cockpit ~0.2 at every speed, which is also what the probe reads with next to no dust. The 22 Dec M1 bench
  had +4.9 ms for the 90 km/h case.
- **Fix, the user's idea**: only while the chase camera looks forward, a puff is drawn no wider than
  `plume_near_share` 1.4 x its distance from the camera (`chase_trim` in `dust_plume.gdshader`). Dust stays at
  the wheels and rear bumper, the full cloud starts behind the camera. Same count, life and colour. After:
  36 km/h 0.15, 90 km/h 0.6 / 1.1, 137 km/h 1.2 / 1.8, so about 85% less. Looking back (4.2 against 4.3),
  cockpit, dash, hood and mirror are not trimmed.
- 0.5 and 0.9 were tried first: no dust was visible at the wheels at all. If the car looks too clean raise
  `plume_near_share`; cost grows with its square.
- Tab panel "Chase view dust trim" ON/OFF; `--bench-plumes` has two new rows, trim off and on. **Not done yet:
  the M1 frame time and the drive.** ASPHALT SMOKE uses the same shader but is not trimmed.

---

## 2026-12-29 (the car creeps or slides while standing still)

Grep words: *car can't stop on ice*, *slides standing still*, *creeps with the brake on*, *slides sideways after a spin*,
*rolls on flat ground*.

sagi on the Monte Carlo ice: "the car cant even stop on it when standing still- it just slides".

- **Cause:** not low grip. Both tyre curves are rate laws, so at zero speed they give zero force: slip ratio is divided
  by at least 2 m/s (`slip_ref_speed`) and the sideways force fades out below 1.2 m/s (`LOW_SPEED_LAT_FLOOR`). The brake
  itself also needed the wheel to turn before it resisted. The car crept on every slope, dry road included; ice made it
  2 to 4 times faster.
- **Fix** (`_hold_force`, `tyre_hold`): near zero speed the contact patch sticks and the carcass stretches like a spring,
  up to the same friction limit as the moving tyre. Brakes and rolling resistance now hold a stopped wheel at exactly zero.
  The fade that stops the car being shoved after a slide stays; the hold takes over as it fades.
- **Measured**, metres moved in 10 s on the Monte Carlo build, before and after: foot brake 3.05 and 0.000 pointing down
  an icy slope, 2.52 and 0.001 standing across it, handbrake across it 2.71 and 0.000. No pedals on nearly flat road
  1.07 and 0.000. With no pedals it still rolls down a hill (22.0 and 22.2), as a car should.
- **Unchanged:** 0-58 km/h 2.57 and 2.58 s, 2.87 and 2.86 s. A handbrake spin stops 0.2 s sooner.
- **Caught in testing:** the first version shook a braked car on dry road (speed reversed every tick, up to 12.7 m/s2), because
  the slip curve and the hold both damped the locked wheel. The curve now fades as the hold takes over: 0.01 m/s2 or less.
- **sagi drove it:** "the car now doesnt move after stopping, but it also doesnt move at all when stopping on a steep grass
  hill, and doesnt roll with no inputs in neutral". Grep words: *stuck on a hill*, *won't roll in neutral*, *car glued after stopping*.
  A stopped wheel no longer felt the car's own weight, so rolling resistance alone held it on any slope. The weight along the
  wheel now counts (`t_grade`). Metres rolled in 4 s after releasing the brake on grass: 3% slope 0.00 -> 2.33, 7% 0.00 -> 3.52,
  20% 0.00 -> 11.34, the same in gear and in neutral. With the brake held 0.00 on all of them. Under 1.5% it stays put. My first
  test missed this because it dropped the car on the hill instead of stopping there and letting go.
- **Front wheels flick back and forth on the handbrake** (standing on dry road, +/-1.5 rad/s, 2.4 m/s2 on the body, 0.1 mm of
  movement): one substep of a saturated tyre threw a nearly stopped free wheel past rolling speed and back. It now uses the
  chord slope there. 0.000 m/s2 in 8 of 8 handbrake stops on the asphalt ring and dirt circle. Side effect against hold OFF, full
  throttle on the rally loop: 15.5 -> 15.2 km/h after 1 s, 68.2 and 68.2 after 4 s. Braking from there 23.6 -> 23.9 m.
- Tab panel: "Standstill hold (M2)" ON/OFF for comparing.

## 2026-12-29 (punctures: the tyre leaks, folds and sinks instead of being squashed)

Grep words: *squished wheel*, *oval rim on a flat*, *puncture is instant*, *no grip after a puncture*, *car pulls to the
flat side*, *flat tyre look*, *leaking tyre*.

sagi: "the wheel punctures are outdated, just squishing the wheel doesn't hold up anymore, it should be looking better,
the mechanic also should be changed a bit, the tires should lose the pressure more gradually and have a bit more grip".

- **Pressure is now a quantity.** A hole lets air out by the law for gas through an orifice: half gone after 15 s, 5% left
  at 40 s (`puncture_leak_time`), empty by 50 s. A worn-through tyre empties three times faster. Before, the tyre went
  from fine to flat in one tick.
- **Everything follows from the air left** (`_air_share`: the load the air still carries beside the bare carcass, which is
  10% of the stiffness, from EDC's tyre blow-out study). Grip x0.97 at half pressure, x0.93 at a quarter, **x0.70 when flat
  (was x0.35)**. The corner sinks up to ~64 mm so the car leans 1.4 degrees, steering goes soft, and rolling drag rises from
  0.015 to 0.15 on that wheel, which is what now pulls the car toward the flat. Temperature and wear still count on a flat tyre
  (they were skipped).
- **Look**: `shaders/tyre.gdshader`. The rim stays round. The tread stops at the road plane and the sidewall bulges out by
  the height it lost; the flat stays at the bottom while the wheel turns, and cornering drags the tread sideways.
- **HUD**: the debug panel shows the bar left, then FLAT; the tyre lamp is amber while leaking and red under 35%; the car
  schematic fades to red. The flap sound and the thump fade in with it.
- Measured on a flat test plane with PR 18's car, one tyre empty, a scripted driver keeping it straight, stop from 19 m/s (gravel
  grip 1.0, brake 55%): flat front 30.8 -> 27.3 m, flat rear 26.8 -> 22.4 m, intact 23.0 m. The steering it needs is under 1% of
  lock at a steady 19 m/s and up to 11% under braking. With NO steering at all the pull builds up: 13 m (front) to 41 m (rear)
  sideways after 4 s.
- **Trap found on the way** (on the car before PR 18): with flat grip 0.60-0.65 and drag 0.20, locking all four wheels with a flat REAR
  spun the car 80-115 degrees. If the car swaps ends under braking on a flat, look at those two first.
- An intact car is unchanged: a 15 s driven run is identical and a still is pixel-identical to main.
- When a tyre gets a hole is unchanged: worn through, or [P]. Hard hits still do not puncture (`impact_punctures` off).
- New test `tests/test_puncture.gd`. **Not driven yet**; M1 frame cost not measured.

## 2026-12-29, later (understeer at speed, sudden rear slides, no Scandinavian flick: the sideways grip curve)

Grep words: *very understeery*, *understeers at high speed*, *back breaks loose and slides so much*, *cannot control the
slide*, *Scandinavian flick only with the handbrake*, *FWD impossible to turn*, *steering does not have the full range*.

sagi's drive: "it felt very understeery and when the back broke loose it would slide so much i couldnt control it", "specially
on FWD its almost impossible to swing the car or turn at speed". 55/45 and drag 0.9 felt better. That was most likely the car
from BEFORE the entry below (the Monte Carlo play folder never had it); it measures the same fault with and without that entry.

- **Cause: `Ey` 0.97.** The curve peaked at 16 deg on gravel only on paper: 86% of all sideways grip was there at ONE degree.
  So the front was used up with a touch of steering (more lock did nothing: understeer), the rear ran at 1 deg as if on rails, and
  past that there was nothing left to warn or hold: a sudden slide. There since B4 (2026-08-13), under every car.
  Now `Ey` 0: 18% at 1 deg, 62% at 4, 90% at 8, same peak, same total grip. Slider "Lat grip build-up", 0.95 is about the old car.
- **Opposite lock was cut with speed** (28 of 34 deg at 80 km/h) exactly when a slide needs it. The range is now measured from the
  direction of travel, so steering into a slide reaches the rack's stop. Steering into a corner is unchanged.
- **Centre diff softer**, 120/60 to 20/20. The first value cured the rear heat but dragged slides on. Rear tyre at 90/10 is
  still only 28 C after 8 s on gravel (139 C with no coupling and the old heat).
- **FWD mode carried 70% on the front** after the entry below (66% before it), now 63%.
- **Splitter** added: it cancels what the wing's leverage takes off the front. Only 7 kg at 100 km/h. Front aero was NOT the cause.

Scripted keyboard driver on gravel, no handbrake:

| | before both entries | the entry below | now |
|---|---|---|---|
| flick at 90 km/h, biggest slide, AWD | 1 deg | 4 deg | 23 deg |
| same, FWD | 8 deg | 5 deg | 22 deg |
| same, RWD | 0 deg | 0 deg | 20 deg |
| AWD, catching a 40 deg slide at 80 km/h | 2.1 s | 4.0 s | 2.2 s |
| steady cornering at 130 km/h, full lock | 0.7 g | 0.7 g | 0.7 g |

(The flick: steer away 0.6 s, lift, turn in with a dab of brake, then power and catch. All were caught.) So a deep slide is no EASIER to
catch than on the old car; what changed is that it builds up and can be started on purpose. Total grip in long fast corners is
unchanged. Every car gets the new curve, box car included, so old cornering baselines no longer compare. **Not driven yet.**

---

## 2026-12-29 (the WRC97 gets a real car's weight, a working wing, a centre diff and honest tyre heat)

Grep words: *rear tyres heat up very fast*, *90/10 split*, *back tyres overheating*, *tyres lose grip too often*,
*throwing it around feels lacking*, *wing does nothing*, *weight not pressing the rear*, *car rolls over*.

sagi's drive: "the feel of throwing it around is a bit lacking", "when putting all the power to the back diff
90/10 the back just heats up very fast", and asked how accurate the weight ratios are. They were not:

| | was | now | real 1997 car |
|---|---|---|---|
| weight | 1250 kg | 1380 kg | 1230 kg minimum + ~150 kg crew |
| centre of mass above the road | **0.20 m** (below the wheel centres) | 0.45 m | not published, 0.45 is an estimate |
| front / rear at rest | 50 / 50 | 54 / 46 | not published; a road WRX weighs 58 / 42 |
| yaw inertia | 2288 kg m2 (a box filled evenly to both bumpers) | 2177 | not published |
| front share in full braking, measured | 56% | 66% | |
| rear wing | **none**: M13 was never built, the wing was only a model | 22 kg at 100 km/h, 89 kg at 200 | 0-17 deg blade, no figures published |
| centre diff in AWD | nothing tying the axles | coupled, 120 N.m per rad/s + 60 | electro-hydraulic, often locked (evo) |
| engine | 500 N.m, about 380 hp at the limiter | **not changed** | 470 N.m, 300-310 hp |

**Why the rear cooked.** Full throttle, part lock, 90/10, 8 s from 40 km/h, hottest rear tyre (headless):

| only this changed | gravel | asphalt |
|---|---|---|
| nothing (the old car) | 139 C | 124 C |
| weight | 149 C | 106 C |
| wing | 141 C | 125 C |
| centre diff | 61 C | 30 C |
| tyre heat share | 56 C | 70 C |
| all of them | 23 C | 22 C |

So it was NOT mainly weight or the wing. Held for 20 s the old car reached 346 C and passed 85 C after 4.7 s.
Two real faults: a 90% split with no coupling sends the torque to spinning tyres whatever they do with it, and
the tyre took 100% of the sliding work as heat, where about half goes into the road (gravel share 0.3, an estimate).

- `WRC97_LIVE` in `vehicle_m2.gd` holds the profile. It is applied when the car TYPE changes, so slider edits survive
  a body swap (Astra to v6). **Box car and Astra stylised keep the old values**; a box-car run is identical to
  the previous build with the tyre model off. The heat share applies to every car.
- **The wing** (`_apply_aero`) pushes at the wing itself, behind the rear axle, and uses only the air that meets the
  blade square on, so at 45 deg of slide it has half its load. The body's own rear lift (7 kg at 100 km/h) works
  against it. Honest size: it matters on fast stretches, not in hairpins.
- **Asphalt smoke** thresholds moved with the heat (110/165 C to 65/92.5 C), so the same slide smokes at the same moment.
- **The grip curves were checked and left alone**: past the peak they keep 90-98% of full grip on gravel.
- **It can roll over now.** On the test driver it happened once, off the road: over a bank at 125 km/h beside the
  asphalt ring. With the old 0.20 m centre of mass that was nearly impossible.
- Slower off the line because it is heavier: 0-100 km/h 5.2 s to 5.7 s, speed after 45 s 235 to 233 km/h.
- New Tab sliders: CoM forward, Wing angle, Wing size, Tyre heat share gravel / tarmac. `tests/test_wrc97_handling.gd`.
- **Not driven yet**: feel is sagi's to judge.

---

## 2026-12-29 (Pace notes on stages: crests, braking words, tightens / opens)

Grep words: *no crests in the notes*, *no braking zone*, *hairpin straight after a six*, *slowing*, *immediate*, *into*, *tightens*,
*closes*, *opens*, *co-driver talks too much*, *cuts himself off*, *phantom hairpin at the end of the road*.

sagi: "the notes on shakedown dont include many crests and dont include braking zones- so after a six straight there is less then 50m to
break into a hairpin- in that case it should have a connecting word like- slowing and/or immediate and/or into", "also adding
open/closes, 5 tightens... 3 open to 4".

- **Where the words come from**: a speed profile of the road (`_speed_profile`), worked out once when it is built: grip from the ground map,
  engine power, braking, the driven line. No list of distances. 17 ms per road in the cloud.
- **Crests**: only bumps inside a bend were looked at, so SHAKEDOWN called 3 of its 26. Now a crest is called when a car (1 m) could stand
  unseen within stopping distance at the speed you arrive with, or when it takes 35 % of the car's weight. 18 on SHAKEDOWN. The ones
  left out hide 0.2-1 m. "jump" when the road drops away faster than the car falls (none on SHAKEDOWN).
- **Braking**: `brake` = after a straight of 50 m or more. `slowing` = brake before you are clear of this note, and the bend it is for is
  `immediate`. `into` = the next bend within 1.2 s, no real braking. Said for 25 km/h or more coming off, and not between equal bends.
  Before SHAKEDOWN's hairpin: "right five, slowing, into left six, immediate right hairpin".
- **Shape**: "left five tightens to 4", "right three, opens to 4", "closes" / "opens" when it stays in its grade. 10 on SHAKEDOWN; its
  generated bends are mostly even, Monte Carlo's are not (32 on MC2).
- **Voice**: "slowing" and its bend are one sentence. A call starts early enough that the next few notes are all finished in time, and waits
  for the sentence before instead of cutting it off. Simulated drive at the grip limit on 5 seeds: every note called once, talking
  45-50 % of the time (31 % at 70 % pace), braking words over 0-6 s before the braking point, 0.3 s after it at worst (1.2 s when
  driven 20 % beyond the limit).
- **Screen**: the second line also names what follows ("62 m then immediate RIGHT HAIRPIN").
- Fixed on the way: an open road could end in a phantom hairpin (heading of a segment that does not exist).
- RALLY LOOP and ASPHALT RING notes are bit-identical. Same code reads the Monte Carlo sections (checked by list, not driven).
- `tests/test_pace_notes.gd`: twelve roads of known shape. The voice timing assumes 0.33 s a word (one measured note). **Not driven yet.**

## 2026-12-28 (Pace notes on SHAKEDOWN: hairpin shown 1.5 km early, silence before it, grades too generous)

Grep words: *hairpin called too early*, *no pace notes*, *co-driver silent*, *notes too generous*, *notes too fast*.

sagi: "the pacenotes on shakedown might be a bit too generous now and there is a bug where the hairpin is called 1.5km before it is and no
pacenotes until it arrives".

- **Silence**: no note between 917 m and the hairpin at 2,522 m, nor over the last 850 m. A corner was only the metres tighter than R 90, and
  those had to turn 0.20 rad by themselves; 16 bends of 12-30 degrees failed that. With a driven line a bend now starts at R 200
  (`curv_min_stage`) and is judged on its whole turn (`turn_min_stage`). The call still comes where the corner bites.
- **Too early**: the voice was on time, the SCREEN named the next corner at any distance. Now only within 250 m (`show_ahead`), on every road.
  On an open road, corners behind the car no longer count as coming round again.
- **Too generous**: grades came from an estimate (`line_radius`, half the spare width) that SHAKEDOWN's linked bends have no room for. Now they
  come from the driven line itself (StageGen, the one the wheel tracks follow). The 12 m average also divided by 12 m when it had
  summed as little as 9 m.
- Hairpin/1/2/3/4/5/6: 1/0/0/1/16/12/10 before, 1/0/3/24/14/16/7 now. Longest stretch without a note 1,605 m -> 181 m.
- Headless run of the whole stage at 60, 100 and 140 km/h with a restart half way: all 66 called once, 23-78 m ahead.
- RALLY LOOP and ASPHALT RING lists are bit-identical. Roads without a driven line (Monte Carlo) keep their grading. Not driven yet.

## 2026-12-28 (SHAKEDOWN: two worn wheel tracks along the driven line, with more grip)

Grep words: *ruts*, *wheel tracks*, *driving line*, *more grip on the line*, *dark lines on the road*, *slow launch in the tracks*, *bogs*.

sagi: "can we add ruts along the driving lines where the car would have more grip in? they dont have to be dynamic - could just be an
area of the two tires - but i would like them to be visually represented by bit darker material".

- **The line** (`stage_gen.gd _build_driven_line`): the straightest path the road has room for, solved from the road's own curvature,
  so it runs outside, inside, outside. Median radius 145 m on the centreline, 237 m on the line; outer tyre never under 0.88 m from the
  edge. 50 ms per generated road in the cloud.
- **The tracks**: two bands 0.76 m either side of it (the WRC97's 1.51 m track), `StageArea.track_at()`. The shader draws them from the
  same formula, so what is dark is what grips. Darker, fewer loose stones, and shaded as if 5 cm deep. The ground itself is NOT lower:
  a tyre-wide groove is far below the 1.4 m grid.
- **Grip** +25 % in the middle of a track (1.10 to 1.38; sealed road is 1.52), nothing beside it or on sealed road. Slider "Stage track grip".
- The old dark lines 1.3 m inside each road EDGE are gone from the shader; they were 4.9 m apart, no car fits both. The shallow grooves
  in the ground there are unchanged.
- Measured headless: braking from 69 km/h 22.5 m -> 19.2 m. Flooring it from standstill is SLOWER in the tracks (46.9 -> 41.9 km/h
  after 2 s): less wheelspin lugs the engine. With launch assist on it is faster instead (55.5 -> 57.9).
- The main map, and SHAKEDOWN with the slider at 0, drive identically to before (same scripted drive). Rally loop keeps its own wear line
  (`wear.gd`). Dust colour deliberately stays that of the loose gravel.
- Cost: grip lookup 12.8 -> 16.6 us a wheel in the cloud, one more number per ground vertex. NOT measured on the M1. Not driven yet.

## 2026-12-28 (Looks: car paint, stones on the road, flying gravel, light through the spruces)

Grep words: *car looks flat*, *paint looks like plastic*, *car purple in the evening*, *normal map*, *road looks blurry*,
*stones*, *gravel particles look like beads*, *stones fly the wrong way*, *spruce glow*, *Ground detail*.

sagi: "maybe we can add sub-surface scattering or anything to improve looks? better normal maps? revise dirt particles?"

- **Car paint (v6 only)**, `scripts/car_paint.gd` + `.gdshader`. The model file asked for a clear lacquer, but Godot 4.4's glTF
  import drops it, so the paint was plain matt colour: that is why it looked flat. Now a lacquer over mica
  flakes over pigment, and it mirrors what is there: sky above the tree tops, dark trees, the ground in its own colour, and
  the car's own shadow on it. Before, the flanks mirrored open sky. The trees stand still in the world, so their
  reflection runs along the body as the car drives. Works blue now `Color(0.01, 0.30, 0.60)`. Sliders "Paint flakes", "Paint mirror".
- **SHAKEDOWN's ground had no normal map at all**, only soft noise. Now stones on the road and tufts in the grass, from two pictures
  (`tools/ground_detail/make.py` makes them; slope, brightness and height from one height field). The wheel lines are swept
  flatter, and the grass ends in tufts. Tab "Graphics ground detail" switches it off, and then the pictures are not read.
  The rally loop, asphalt ring and dirt circle are unchanged.
- **Dirt/gravel particles**: angular stones and pinches of grit instead of the dust plume's soft round puff at 7 cm. They leave the way
  the TREAD slides over the ground (`_gravel_throw`: back under wheelspin, forward under locked brakes, sideways out of a slide)
  at 0.55 of that speed, and fall at real gravity (9.81, was 19). `gravel_stones = false` brings the old sprites back.
- **Light through needles**: sub-surface scattering does nothing for metal and paint, but spruce tips against a low sun do let light
  through. A few multiplies in the tree shader; the engine's BACKLIGHT stays off for its per-pixel cost.
- Physics did not move: the same 600 physics ticks of inputs (launch, handbrake turn) end at identical positions to 0.1 mm before and after,
  on SHAKEDOWN and from the default start on the main map. **NOT measured: M1 frame time.** Bench row "GROUND DETAIL off" added
  (`--bench "--bench-rows=baseline,GROUND"`). Not driven yet.

## 2026-12-28 (Liveries for WRC97 v6, dark grey mudguards)

Grep words: *livery*, *stickers*, *555*, *Monte Carlo door plate*, *mudguards blue*, *mud flaps*, *blue line round the
yellow logo*, *lettering missing on the rear window*, *number plate text*, *--livery=*.

sagi after driving v6: "the roll cage, insides and fps seem good", "add the liveries to the car and change the
mudguards to black or grey".

- **Two liveries and plain paint**, Tab panel row "Livery" or `-- --car=v6 --livery=works|555|plain`. `works` (default
  on v6) = the 1998 works car with Monte Carlo plates, traced from photos of 98.021. `555` = the 1997 car with the
  Portuguese plates and R19 WRC, traced from sagi's own photos. Looks only: no physics value is touched.
- **How it works**: one clear-backed sheet per livery (4096 x 3600, 900 pixels per metre of body), laid over the paint as
  the material's detail layer, so the drive-mode colour ([T]) still shows under it. Lettering on glass and number plates is
  a thin cut-out skin in the body file (surface "Decals"). Under a livery the AWD blue is the darker works blue
  (`WORKS_BLUE`); plain keeps the old one.
- **Mudguards** dark grey instead of body blue; new small front number plate. Body 50,523 triangles (was 49,755).
- Faults found and fixed on the way, in case they come back: a **thin blue line all round the yellow** (the logo's shadow
  peeking out from under the yellow's soft edge: the shadow is now kept only where it stands clear), and **SUBARU on the
  rear window missing its middle letters** (large triangles there were skipped by a centre-point test).
- Import: BC7, 19.7 MB of video memory for the one livery in use, about 10 s for the first `--import`.
- NOT measured: M1 frame time with a livery on. Compared with the photos by eye from the same camera places.

## 2026-12-28 (WRC97 v6: a fourth car, built from photos, with a closed cabin)

Grep words: *back of the headlights visible in the cockpit*, *blue paint shows inside the car*, *gap between
dash and windscreen*, *roll cage in the way of the view*, *rear side window big outline*, *--car=v6*, *--map=shakedown*.

sagi on v5 of the photo-built car: "no gaps or bleeds through the interior", "the back of the headlights wont be
visible in the cockpit camera", "fix or discard the roll cage", "the side window on the back has a really big outline".

- **New car**, Tab panel row "WRC97 v6 (from photos)" or `-- --car=v6`: `body_wrc97_v6.glb` (49,755 triangles)
  and `cockpit_wrc97_v6.glb` (18,260, against 14,560 for Astra's). Same geometry profile as Astra's WRC97
  (`WRC97_FILES` in `vehicle_m2.gd`), so **the physics is the same car**; only the look differs. Astra's stays the
  default. The two v6 files are a pair: the body has no inner walls of its own, they are in the cockpit file.
- **Headlamp backs in the cockpit view** are on ASTRA'S body: seen through the slot between dash and windscreen (3 million
  sight lines from each camera, 89 hit the lamps from the cockpit camera and 46 from the dash camera). Not fixed there,
  v6 closes that slot.
- **Closed cabin in v6**: 1.74 million sight lines from 29 head positions, 15 end on something other than interior, window
  border or glass (10 on the blue fold at the roof edge). Its v5 had 688,604.
- **Roll cage** redrawn after photos of the works car (hoop with head pad, door bars, rear cross), clear of the windscreen
  and side window. Tubes placed by eye, not measured.
- **Rear side window**: the wide black border is on the real glass. It was matt, now it is glossy, and that pane is tinted
  50% against 20% for the others so the two read as one window.
- **`--map=shakedown`** (or `rally-loop`, `asphalt-ring`, `dirt-circle`) starts on that map: sagi wants the new car on
  SHAKEDOWN without pressing [B] twice. It does what [B] does, once, after the ghost car is built.
- Checked headless: compile gate in both cars, `tests/test_wrc97_lights.gd` now also swaps to v6 and back. **Not driven yet**,
  and the M1 frame cost is not measured.

---

## 2026-12-22, afternoon (pad layout is sagi's own; Y respawns, the menus work from the pad)

Grep words: *pad buttons*, *gear up on A*, *Y respawn*, *hold Y restart*, *d-pad menu*, *A changes gear
while in the menu*, *handbrake stuck after menu*.

sagi's layout: A gear up, X gear down, B handbrake, Y tap = nearest road, Y hold = restart, right stick
click = camera, left stick click = look back, View = drive mode, Menu = menu, d-pad moves in it. Clutch
and ignition had to give up their buttons and moved to LB and RB. Full list in `docs/COMMANDS.md`.

- **Y** (`pad_respawn.gd`): tap uses `place_at()`, so wear, damage and the clock carry on. Hold (0.6 s)
  sends the ordinary `reset` action, so car, lap timer and dirt patch all restart as with [R].
- **Menus** (`pad_menu.gd`): works on the HUD menu and the tuning panel, which is now an item in that
  menu. Godot's focus navigation is not used because it also listens to the arrow keys and left stick,
  which are steering. The game runs on behind a menu, so d-pad, A and B are taken off the driving
  actions while one is open. Taking them also releases them, or a held handbrake would stick.
- **Map picker** (`map_picker.gd`): first row of both menus, in the car picker's style, on sagi's ask.
  Does what [B] does. Holding left / right does not repeat on it, so it cannot race through maps.
- Checked headless with simulated presses, 42 checks: every button above, menu navigation, and Y tap
  and hold on all four tracks (put back 0.03 m from the centreline or closer, facing along the road).

## 2026-12-22, afternoon (wired Xbox pad: listed but dead, now read directly)

Grep words: *controller doesn't work*, *Xbox pad*, *gamepad detected but does nothing*, *is_joy_known*,
*no gamepad input*.

sagi: "the controller doesnt work yet". Wired Xbox Series X|S pad (045e:0b12), Godot 4.4, macOS 15.0.
The HUD named the pad, the car ignored it.

- **Not a button mapping.** `is_joy_known()` is false, but Godot 4.4 on macOS passes unmapped pads
  straight through, already in its own button names. Adding an SDL mapping would scramble them.
- **macOS drops the input.** In a press test 436 raw reports reached the HID layer and Apple's
  GameController framework delivered **0** events. macOS's own Xbox driver log still called the pad
  idle since it was plugged in, 48 minutes earlier, straight after the presses.
- **Fix:** `tools/xbox_pad/xbox_pad` (small C helper, source beside it) reads the raw reports and
  sends them to `scripts/xbox_pad.gd`, which feeds them in as normal pad events. It stands down if
  macOS starts delivering the input itself, and exits with the game.
- Checked by replaying recorded reports through the real game, headless: throttle 1.0, brake 1.0,
  steering, handbrake and shift all arrived, car reached 79 km/h. Drive verdict: *"the pad drives now"*.

## 2026-12-22, afternoon (WRC97 working lights, from Astra)

Grep words: *headlights*, *brake lights*, *tail lights*, *night*, *lamps*, *WRC97Lamps*.

Astra's "WRC97 Night Kit" applied as written (its patch applied cleanly to main 3cdb3f8; raw
README and test result kept in `assets/car/wrc97_source/lights/`). No new .glb: `wrc97_lamps.gd`
swaps the body's one `Lights` material for `wrc97_lamps.gdshader`, which tells the lamps apart
by vertex position and colour. At NIGHT (L) the headlamps and round lamps glow, two forward
SpotLight3Ds (112 m, 22 deg, no shadows) light the road and a short red cone lights the ground
behind; the upper tail lenses light when the brake pedal is over 3.5 %, at any time of day. Only the
WRC97 gets them; the box and stylised cars are unchanged. Physics untouched.
Not in this kit: reverse lights and blinkers. Cloud checks: compile gate clean, Astra's
`tests/test_wrc97_lights.gd` prints PASS on Godot 4.4, night screenshots show lit lenses, beams
on the road and the red tail glow. Brightness by eye and the M1 cost at night are not yet measured.

## 2026-12-22 (Pace notes graded by the driven line; put back on the road after an off)

Grep words: *pace notes always hairpin one two*, *notes too tight*, *respawn too far*, *stuck off the
road*, *car stuck have to restart*, *fell to the lower hairpin leg*, *upside down*.

Driver on Astra's COL DE TURINI: *"the pacenotes ... are not accurate and seem to always be hairpin/
one/ two tho it feels in a lot of places 3-4"*, and *"after 10-15 meters the car should respawn - on
the track so it wont get stuck"*.

**Pace notes.** Severity came from the single sharpest pair of neighbouring samples. A generated road
is smooth, so that was harmless; a surveyed road has kinks, and one kink made a whole corner a "1".
Reproduced on the real route (OSM centreline, 6.2 km): hairpin/1/2/3/4/5/6 = 13/28/14/17/1/0/0. Stages
now measure curvature as heading change over 12 m, and grade the line the CAR takes, not the road's
centre: `R = r + u cot^2(sweep/4)` for `u` metres of spare width, limited by the straights either side.
"Hairpin" now also needs 120 degrees of turn. Same road: 7/4/19/12/7/11/5, and 7 is the number of
real hairpins on it. RALLY LOOP and ASPHALT RING notes are bit-identical (hash checked).
**SHAKEDOWN changes too**: from mostly 2-3 to mostly 4-6, because its bends turn through few degrees.
Its old notes had been accepted on a drive, so this needs a drive verdict. Lever: `line_use`.

**Close fog (`close_fog.gd`, [F], OFF by default).** sagi: fog everything more
than 20 m below the car, or above it on climbs, and past 100 m, and draw only what is left. Depth fog plus
Godot's height fog (negative density = fog ABOVE a height), camera far plane at the fog's end, backdrop
and sky shader off. Drawn on SHAKEDOWN (cloud, chase view): km 0.4 593k -> 309k triangles, 398 -> 272
draw calls; km 1.74 456k -> 253k, 492 -> 253. Grep words: *trees glow against the fog*, *edge at the end
of the fog*: Godot 4.4 decodes a background colour twice, so it is encoded twice to match the fog.

MEASURED on the M1 (bench, 2880x1800, on battery, drift under 0.05 ms). Median ms a frame:

| | Turini (Astra's first map) | SHAKEDOWN |
|---|---|---|
| baseline | 18.47 | 15.05 |
| close fog 100 m / 200 m | 14.38 / 16.10 | 13.04 / 13.24 |
| no sun shadows | 14.84 | 12.35 |
| no trees (understated on Turini) | 17.00 | 12.64 |
| plain sky | 18.10 | 14.86 |
| 3D at 1080 lines | 9.77 | 8.19 |

Driver before that: "i ran it and it didnt make a big difference". Both hold: vsync caps at 60 fps, and that
drive shared the CPU with other checks. The 1080 row says most of the frame is work per PIXEL, which
fewer triangles do not touch. Resolution is a diagnosis here, not a fix.

**Bumps along the outside of bends, on SHAKEDOWN too.** Grep words: *stair like drops*, *jagged road*,
*bump on the right edge*, *wall tops jump*. `Centreline.nearest_point()` gave an unsigned `lateral` when
the nearest road point was a sample itself (outside of a bend: both projections clamp to it and tie).
Superelevation multiplies by it, so patches of road tilted the wrong way. On SHAKEDOWN, 3 m off centre:
99 height steps over 10 cm within 0.3 m of travel, worst 0.527 m; after the fix 0, worst 0.080 m. On
Astra's Turini, whose centreline is kinked, 0.41-0.55 m. The sign is now set from the start.

**Road reset** (`road_reset.gd`, stages only). More than 12 m outside the road's EDGE, or 3 s on the
roof, puts the car back where it left, facing down the road, stopped. It also catches a car that slides
down a bank onto another leg of a hairpin, where it is never 12 m from "a" road: the arc length jumps
by more than it drove. Damage, tyre wear and punctures are kept, so an off is not a free repair; [R]
still restarts from the start line on fresh tyres. The clock keeps running.
Not driven yet.

---

## 2026-12-22, evening (FPS dips in fullscreen from ASPHALT SMOKE: smoke moved onto the plume shader)

- **Symptom**, user: *"for some reason the plumes dip the fps much more now"*. The frame log
  (framelog-2026-12-22T11-00-36.csv, fullscreen 2880x1800) blamed **asphalt smoke**, not the dirt/dust
  plumes: low-speed tyre-smoke slides at ~20 km/h, 2 emitters, fx_live ~496, chase p95 55 ms / p99
  88 ms against 18 ms with no effects. The morning's 1280x720 run held 60 fps. Dirt/dust plumes were
  only slightly up (median 17.8 / p95 23.5 vs 16.6 / 19.5 on 22 Nov).
- **Cause**: that day's smoke change doubled puff life and puffs per tyre and grew them to 3x, while
  the smoke still used StandardMaterial3D, with Godot's fog run per PIXEL over a square quad. That is
  the exact cost the plume shader removed from the big plumes (run 2: fog was the whole gap).
- **Fix, same picture**: asphalt smoke now draws with `shaders/dust_plume.gdshader` (fog once per
  puff) on the fitted 8-sided card, with its own material at the smoke's render priority. Size, life
  and count are unchanged. `smoke_shader` (export) = false puts the old material back for A/B.
- New bench `-- --bench --bench-smoke`: two rear tyres' fully built burn at 5.5 m/s, old material
  vs shader. Cloud run only proves it runs (software renderer); M1 numbers pending.

## 2026-12-22, afternoon (WRC97 is now the default car)

Grep words: *old dash*, *new dash*, *default car*, *game starts in the wrong car*.

sagi, playing a build off main: "the dash is the old dash - the new dash should replace it in the main
build". Main started in Astra stylised, which uses the game's primitive cockpit and cluster mount.
`car_model` now defaults to 2 (Astra WRC97), so the game starts with Astra's WRC97 cockpit, its
binnacle-mounted cluster and the new dash camera. The stylised and box cars stay in the Tab picker.
Physics note: this makes the WRC97 geometry (wb 2.52, track 1.51, roll 1.74 deg/g vs 1.47) the
default handling. sagi has driven it, but there is no handling verdict on record yet.

## 2026-12-22, later (WRC97 drive: dash view roof-blocked, lowered + wider; cockpit verdict good)

Grep words: *dash camera too high*, *roof blocks the dash view*, *dash view fov*, *can't see the
shifter*, *camera per car model*.

sagi drove the WRC97 (test copy of PR 10): "cockpit view is good - tho the shifter is not visible
... the dashboard view is too high up - the roof is blocking 1/3 of it". The WRC97 roof is true
height (origin +0.96) and its cage bar sits just under it, so the legacy dash eye (0.82) looked into
them. `vehicle_m2.camera_mounts()` now gives each car its interior mounts; world.gd applies them at
start and on every `model_changed`. WRC97 dash: (-0.35, 0.71, -0.14), pitch -14, fov 96 (was 0.82 / z 0.08 /
-12 / 86). sagi compared renders of 10/15/20 cm closer x 9/14/18 deg down and chose 20 cm / 14 deg (at
9 deg the gear number fell off the bottom of a 16:10 screen): roof and cage
out of view, big gauges, bonnet visible. The shifter
sits by the driver's hip, below and right of the eye - a wider FOV does not reach it; the right-stick
look-around does.

## 2026-12-22 (Astra WRC97 true-size car + interior; car model switch at the top of Tab)

Grep words: *car model switch*, *switch car*, *WRC97 model*, *realistic car*, *working shifter*,
*handbrake lever moves*, *pedals move*, *steering wheel model*, *cockpit glb*, *gauges smaller*.

Astra's second car (`body_wrc97.glb` 40,686 tris; `cockpit_wrc97.glb` 14,560 tris with its own roll
cage; `steering_wrc97.glb` 2,600 tris), built to the WRC97 brief from competition dimensions
(JUWRA / Tech Racing Cars: 4340 x 1770 x 1390, wb 2520, track 1510). Its build script and notes are
kept in `assets/car/wrc97_source/` (.gdignore'd).

- **`car_model` (Tab panel, first row):** Box car (legacy) / Astra stylised / Astra WRC97 (real size),
  switched LIVE by `set_car_model()`: the model's children are freed and rebuilt, the car stops and
  is lifted 30 cm to settle. It is now the authority over `use_imported_body` and `body_profile`.
  Default stays Astra stylised (WRC97 is not driven yet).
- WRC97 cockpit: pedals, clutch, handbrake (28 deg, smoothed) and H-pattern shifter follow the car's
  state (`_animate_cockpit`, adapted from Astra's patch); the steering wheel spins via the existing
  code; the gauge cluster mounts on Astra's `WRC97_ClusterSocket` at 80%. Astra's patches were not
  applied as-is - they targeted the branch before the cage removal.
- com_height moves WITH the mounts on a switch (tuning preserved as height above ground), and the
  panel's Reset value moves with it.
- Probe, settled after each switch: stylised ground 0.671 / CoM 0.221 above ground / roll 1.47;
  WRC97 0.444 / 0.214 / 1.74; box 0.662 / 0.212 / 1.47; back to stylised 0.658 / 0.208. Children
  13 -> 11 -> 18 -> 13, so nothing leaks. In gear 3 the lever sits at rot.x -0.235 (forward), as
  designed. Screenshots of WRC97: exterior, side, cockpit all correct.
- Not yet: M1 frame time (the cockpit adds ~17k tris), the drive verdict on WRC97 handling.
## 2026-12-22, later (drive verdicts: asphalt smoke too big; grass dust kicks up like dirt)

- **ASPHALT SMOKE size**, user: *"about 2x bigger at the end of the curve, and fade into 1.5x of the
  end of life"* (the 5x end was too big). Curve is now born 0.25, peak `smoke_peak_mult` 2.0 x the old
  peak at mid-life, then still spreading while it fades to `smoke_fade_grow` 1.5 x that peak (3.0) at
  death. Replaces `smoke_end_mult`/`smoke_knee_share`. Read as "grow to 2x, then 1.5x more while
  fading"; if they meant 1.5x the OLD end, set `smoke_fade_grow` to 0.45.
- **DIRT/DUST PLUMES on GRASS**, user: *"keep the grass about 2x the old size - grass should not kick
  up like dirt and gravel dust do"*. Roots hold the soil, so a plume laid where `ground_map.surface_at`
  is GRASS ends at `plume_grass_end_mult` 2.0 x the old plume (never above the dirt plume's) and is
  thrown up `plume_grass_kick` 0.4 as hard. Dirt and gravel keep the 10x big plume. Caveat: a grass
  and a dirt colour inside one `tint_bin` share an emitter, and its size follows the latest surface.

## 2026-12-22 (plume shader with per-puff fog; asphalt smoke hard to start and slow to stop; dust re-tint fix)

Grep words: *old dust changes colour*, *plume re-tints after it was born*, *smoke from every stab*,
*smoke stops the instant you lift*, *fog costs 5 ms on big plumes*.

- **DIRT/DUST PLUMES now draw with `shaders/dust_plume.gdshader` (default, `[K]` cycles game
  shader / old StandardMaterial3D / Astra).** It is Godot 4.4's own generated code for the old
  material (billboard, keep-scale, 2x2 non-looping frames, 0.5 m proximity fade) except the fog,
  which is Godot's `fog_process()` sum evaluated ONCE PER PUFF in vertex() and handed over via
  FOG. Static A/B against the StandardMaterial3D on lavapipe with 18x the game's fog density:
  **max 1/255 difference** at 9 m and at 60 m. Aerial perspective mixes toward the sky's own
  top/horizon colours (a material cannot read the sky cubemap); colours are passed LINEAR (the first
  try passed sRGB and far plumes came out too bright - max 27/255). The 8-sided card is now on by
  default. **M1 run 3 (battery, drift +1.94 ms - noisy; first baseline drew 441k tris/419 draws vs
  ~400k/346 for every later row, so compare against the CLOSING baseline 17.36 ms):** BIG old material
  30.56 ms (+13.2), **BIG game shader 8-sided 22.22 (+4.9)**, BIG game shader square 23.61, BIG Astra
  8-sided 21.88 (+4.5), normal game shader 8-sided 18.49 (+1.1). The per-puff fog takes ~8 ms off
  the old material and lands level with Astra (0.34 ms gap = noise) while keeping the haze.
- **ASPHALT SMOKE, user request "much harder to create, only longer hotter slides, keeps coming
  after a long burn and fades slowly, ~5x bigger at end but drawing out slower":** heat is now the
  gate (`smoke_frac` returns 0 below `smoke_temp`; friction power alone used to smoke a cold stab)
  and only scales how fast the column builds. Emission comes only from the column, and nothing shows
  until it passes `smoke_onset_build` 0.35. Off the slide the column drains over `smoke_decay_time`
  8 s (was 5), so the tail is (build - 0.35) x 8 s - about 5 s after a full burn, almost none after
  a short one. Visible cloud thins over `smoke_release` 2.5 s (was the shared 1.6). Puffs live 2x
  (6 s) with the particle ceiling doubled to keep the rate, end at 5x the old end size, knee at
  mid-life at 45% of the new end, so they swell steadily. Untested by drive.
- **"Old smoke switching materials after being born" - the dust re-tint, root cause:** `_pick_slot`
  took the stalest emitter for a new ground colour even when its cloud was still alive, re-tinting
  it. 3 emitters per wheel against a 4.6 s life run out on a road edge flicking dirt/grass/wear line.
  Now an emitter is only re-coloured once its last particle is dead; otherwise new dust goes to the
  emitter with the nearest frozen colour. Unused emitters start "long dead" (idle 1e9). Which of
  the four effects the user meant is asked; this is the only re-colour path found.

## 2026-12-21, late night (plume bench run 2: where Astra's 5.6 ms comes from; 8-sided card; frame logger back)

- **`--bench-plumes` rows replaced** (all BIG 10x): game material, Astra shader, game with fog off,
  game with soft fade off, 8-sided card on each material, game fog-off + 8-sided. Run 1's numbers are
  in the entry below.
- **8-sided card (`effects.plume_octagon`, Astra's suggestion 3):** fitted to the atlas - each of 8
  edges pushed out to the furthest pixel with any alpha over all cells, plus one texel - so it keeps
  **61.9% of the square's pixels** and renders the same: a static A/B on lavapipe differs by at most
  4/255 on 559 pixels (game) and 3/255 on 61 (Astra), i.e. bilinear edge rounding. Off by default;
  the bench switches it. Fan wound clockwise from +Z, which Astra's cull-back shader needs.
- **M1 result, run 2 (2880x1800, drift +0.00 ms), median frame vs 15.00 ms baseline:** BIG game
  25.00 ms; **game fog off 19.79** (Astra 20.11); game soft fade off 22.50; game 8-sided 22.86;
  Astra 8-sided **18.75** (fastest); game fog off + 8-sided 19.17. **Astra's whole advantage was
  the FOG it skips** - StandardMaterial3D's per-pixel fog (with aerial perspective) costs ~5.2 ms
  on BIG plumes; the soft fade ~2.5 ms; the 8-sided card saves 1.4-2.1 ms on either material.
  Next candidate that keeps the look: our material as a shader with the fog worked out ONCE PER
  PUFF (per vertex) instead of per pixel - a 4-20 m sprite spans no visible fog gradient at 0.0011/m.
- **Frame logger restored from c7b5a3d** (`scripts/probe_framelog.gd`, `tools/framelog_report.py`)
  for the user's next drive, armed on every normal run, OFF under `--bench`. TEMPORARY: delete with
  its block in `world.gd` once the drive is read.

## 2026-12-21, night (plume bench; chase camera half as far and less pulled back by speed)

**User's first look at the big-plume test:** *"the larger plumes are a big improvement"*; keep the
game's own plume material, not Astra's, but bench both before Astra's is removed.
- **`-- --bench --bench-plumes`** (bench.gd): the same frozen-car forest path, rows = no plumes,
  game material, Astra shader, and both at BIG 10x, then a thermal-check baseline. The frozen car's
  wheels touch nothing (why the normal bench emits no plumes), so `effects.bench_drive()` emits at
  four ground points under the car through the same `_emit()`/sizes/growth curves; settle raised to
  6 s so no particle from the previous row survives. Ran end to end on the cloud software renderer
  (+7 draws with plumes on, render CPU up ~1.9x for BIG).
  **M1 result (4.4, 2880x1800 fullscreen, drift +0.15 ms):** baseline 15.00 ms median / 66.3 fps;
  normal plumes +0.97 ms for BOTH materials (tied); **BIG 10x: game material +10.00 ms (40.1 fps,
  p95 29.8 ms), Astra shader +4.44 ms (51.5 fps, p95 21.3 ms)**. So per-pixel work DOES matter once
  the sprites are this big. Likely why (untested): Astra's shader skips fog and does the soft-fade
  depth maths with one reciprocal instead of a matrix multiply. If the fog skip is the saving, it is
  also the visual difference (far plumes unfogged).
- **Chase camera (`chase_camera.gd`):** distance 8 -> 4 m and height 3.2 -> 1.6 m ("half as close").
  New `speed_lag` 0.25: a plain lerp trailed the car by speed/smooth (5 m at 108 km/h), so the car
  shrank away as you sped up; the camera is now carried by (1 - speed_lag) of the car's velocity
  before the lerp, leaving a quarter of that pull. 1.0 restores the old feel.
- "Started with the old model": the Mac had never imported `assets/car/body.glb` (no entry in
  `.godot/imported`), so the loader fell back to the primitive car. Fix = one `--import`.

## 2026-12-21, evening (Astra's first car model in the game: white tyres fixed, roll cage poking out fixed)

Grep words: *white tyres*, *white wheels*, *grey wheels*, *roll cage sticking out*, *bar through the
windscreen*, *grey slab in cockpit view*, *imported car model*, *Astra model*.

Astra's first `body.glb` / `wheel.glb` (legacy dimensions) are in `assets/car/` and
`use_imported_body` is now ON by default. Body 38,118 tris, 6 materials (Livery, Flare, Glass, Trim,
Metal, Optics), no textures; wheel 3,888 tris (Rubber, Alloy). The primitive car was ~46k.

- **White tyres:** Astra colours Trim/Metal/Optics/Rubber/Alloy with VERTEX COLOURS on white
  materials, and the wheel went through `mesh_merge.gd`, which keeps only position/normal/UV. The
  wheel is now baked by `car_model_import._bake()`, which keeps every vertex array. (The body is
  instanced as imported, so it was never affected.)
- **Roll cage outside the car:** the game's cage bars sat at |x| 0.74, y 0.8; Astra's glasshouse is
  only 0.72 half-wide there, so the bars ran out through the windscreen. A measured-from-the-glass
  fit worked but sagi's call was: **no game cage at all with an imported body** - the cage comes
  back as part of the model, from a future Astra iteration (with custom liveries and working
  head/tail lights and blinkers). The primitive car keeps its cage.
- Screenshots (lavapipe, legacy rally loop): chase, side, both three-quarters, cockpit - car faces
  the right way, livery takes the drive-mode blue, gold rims, tyres dark.
- Known: the body is still the ~1.7 m tall legacy-brief car; `body_wrc97.glb` (WRC97 profile) is
  next. Optics have no emission, so lights do not glow. M1 frame time and drive not checked.

## 2026-12-21, later (WRC97 real-dimension profile; first Astra model looked stubby and tall)

Grep words: *car looks stubby*, *car too tall*, *real dimensions*, *WRC97 profile*, *body_profile*,
*wheelbase changed*, *narrower track*, *more body roll*.

sagi on Astra's first model (built to the legacy brief): "a huge improvement and very good
execution - the dimensions are lacking due to the constraints we gave it". Cause: the legacy car's
body origin sits 0.67 m above the ground, so the brief's roof (origin +1.05) made a ~1.7 m tall car
on a 4.2 m box, against the real 1.39 m x 4.34 m.

- `body_profile` on `vehicle_m2.gd`: Legacy (default, unchanged) or WRC97 real (4.34 x 1.77 x 1.39,
  wheelbase 2.52, track 1.51). Wheel mounts, flares and box now derive from `wheelbase`, `track`,
  `mount_height` exports instead of literals. WRC97 raises the mounts 0.22 m (body sits lower on its
  wheels) and moves com_height up with them, so the suspension and CoM-above-ground carry over.
- Probed after 240 frames, settled: Legacy ground 0.671 below origin, CoM 0.221 above ground, roll
  gradient 1.47 deg/g. WRC97 ground 0.432 below origin, CoM 0.202 above ground, roll gradient
  1.74 deg/g - the narrower track rolls more, which is the physics doing its job, not a bug.
  Corner masses 312.5 kg in both.
- Brief gets a WRC97 section and prompt (`body_wrc97.glb`). **WRC97 is not driven yet** - wheelbase
  and track change handling, so it needs a drive verdict before it is more than an option.

## 2026-12-21 (Arc E-d started: imported car body/wheel loader, GPT-6.3 Astra brief)

Grep words: *imported car model*, *glb car*, *car body from Blender*, *Astra*, *car looks like boxes*,
*car invisible after model swap*, *wheels wrong size*, *livery colour not changing*.

sagi asked to pivot toward GPT-6.3 Astra's "map and model making". Research finding that shapes
the plan: Astra outputs TEXT only (Google's model card lists output "Text"); its 3D work is done by
writing Blender/CAD code, with no native mesh or heightmap output found. So the pivot feeds the
existing pipeline rather than replacing it. sagi chose: car body first, then stage designs.

- `scripts/car_model_import.gd` + `use_imported_body` / `body_model_path` / `wheel_model_path` on
  `vehicle_m2.gd`. OFF by default; a missing .glb falls back to the primitive car.
- Visual only - the physics does not move. Probed with a throwaway test .glb, toggle on vs off:
  mass 1250, CoM (0, -0.45, 0), front-left mount (-0.82, -0.1, -1.35) identical in both. The
  imported wheel (test radius 0.5, axle on X) came out axle-on-Y with AABB 0.68 m = 2 x 0.34, i.e.
  scaled to wheel_radius as designed. The `Livery` material was found and took the drive-mode blue.
- The game's own dash, seats, cage, steering wheel and gauges stay; the model is shell only.
- `assets/car/README.md` is the brief: dimensions the model must fit, material names, budget
  (body <= 50k tris, today's primitive car is ~46k), Blender export axes, and a paste-ready prompt.
- Not yet: a real model, a screenshot of one, the M1 frame-time check, or a drive.

---
## 2026-11-26, later still (FIX: turning round at the tunnel's transition point fell out of the world)

Grep words: *turn around in the tunnel*, *fell out of the tunnel*, *drive back through the swap*,
*reverse in the tunnel*, *tunnel open end*, *one-way gate*.

The bug logged 2026-11-23 ("when reaching the transition point of the tunnel, the user can just
circle back and fall out of it"). **Cause:** the swap gate (400 m into each 800 m tube) was ONE-WAY.
After a swap `_armed` stayed false until the car left every tube, so a car that turned round - or
simply reversed - at the arrival gate drove on into the arrival tube's far half, which nothing swaps
out of, and off its open end into the void. Reproduced headless: in from the calibration map,
reverse at the gate, and the car went on to 501 m deep in the stage-start tube with 1 transition.

**Fix, no wall** (sagi asked to be consulted before walling the tunnel): the gate is now a plane
crossed in EITHER direction - a swap fires whenever the car crosses `gate_depth` going deeper, or is
found past it on arriving in a tube from outside - so no car can be deeper than the gate in any tube.
Turning back returns the car to the tube it CAME from (`_came_from`), so reversing out of the
finish tunnel's arrival leads back to the finish, not on to the calibration map. After the fix, the
same probe: calibration -> stage start -> reverse -> back in the calibration tube at 299 m, heading
out; finish -> stage start -> reverse -> back in the finish tube. The swap's rigid motion is
unchanged, so it should look as seamless backwards as forwards. Awaiting sagi's drive verdict.

## 2026-11-26, later (FIX: trees and tree shadows popping in near the car after a shadow-mode switch)

Grep words: *trees spawn close to the car*, *trees pop in*, *tree shadows pop in*, *after switching
shadow mode*, *missing trees after time of day change*, *visibility range dead band*, *70-90 m*.

The bug logged 2026-11-23 ("the trees (very few) sometime seem to spawn only when really close to
the vehicle ... the same for some random shadows of the trees (more then a few)"). Not the re-bake
dropping trees: a headless probe of every live chunk across LIVE -> HYBRID -> BAKED -> LIVE found
every chunk with trees still carrying its tree nodes, and no full-detail chunk made coarser.

**Cause: the near/far swap's hysteresis has a dead band for NEW trees.** A full-detail chunk carries
`TreesNear` and `TreesShadow` up to `detail_m` (80 m) and `TreesFar` (silhouettes) beyond it, each
with a 10 m margin. Godot (`RendererSceneCull::_visibility_range_check`, read in the 4.4 source)
applies the margin against each instance's OWN last state, and a new instance starts as hidden - so
a new near set needs the camera within 70 m and a new silhouette set needs it beyond 90 m. A chunk
born with its trees 70-90 m away drew no trees and cast no tree shadows until the car came within
70 m. Streaming builds chunks out at `r_detail` (155-230 m), so it almost never happens while
driving; a re-bake (shadow mode or time of day) rebuilds every chunk around the car at once, which
puts a ring of them there.

**Fix** (`stage_forest.gd attach()` / `settle()`): a new chunk's three tree sets are born with NO
margin - each draws on its own side of 80 m from the first frame - and get the 10 m margin three
drawn frames later, once they hold a real state for it to keep. The anti-flicker hysteresis is
unchanged after that. MEASURED (cloud, lavapipe, 640x360, parked 40 m into SHAKEDOWN, rebake): 4
chunks had trees in the band; objects drawn 669 streamed-in vs **666 after the re-bake before the
fix, 669 after it**. Awaiting sagi's drive verdict.

## 2026-11-26 (ENGINE: 4.6.3's extra ~1.5 ms is a flat renderer base cost, not any feature we can switch)

Grep words: *4.6 slower*, *specular occlusion*, *tonemap cost*, *sky reflections cost*, *per-frame base cost 4.6*.

**Decision (sagi, 2026-11-26): stay on Godot 4.4 for now.** The project flag, `check.sh`, CLAUDE.md
and README go back to 4.4; the baseline tools (`tools/baseline/`), the wall-clock bench and its
diagnostic rows, and both sets of baselines stay, so a later engine move can be re-measured with
one command. To retry 4.6: re-apply the engine switch from commit `cfdffaa` and re-run the bench.

Three wall-clock bench runs on the M1 at 2880x1800 (vsync_mode=0, max_fps=0), A -> B -> C with 3 min
idle between, under caffeinate: **A** 4.4 (/tmp/rs-bl44), **B** 4.6.3 (/tmp/rs-bl46, 7db822a),
**C** 4.6.3 with 4.6's new default `rendering/reflections/specular_occlusion/enabled` turned off
(temporary override.cfg, deleted afterwards). Heat drift +0.01 / +0.16 / +0.15 ms. Medians in ms:

| row | A: 4.4 | B: 4.6.3 | C: 4.6.3, spec. occl. off | B - A | C - B |
|---|---|---|---|---|---|
| baseline | 15.01 | 16.46 | 16.38 | +1.45 | -0.08 |
| no sun shadows | 12.42 | 13.67 | 13.59 | +1.25 | -0.08 |
| no trees at all | 12.62 | 14.42 | 14.36 | +1.80 | -0.06 |
| plain sky (Godot's built-in) | 14.73 | 16.16 | 16.13 | +1.43 | -0.03 |
| tonemap linear (diag) | 15.08 | 16.66 | 16.51 | +1.58 | -0.15 |
| no sky reflections (diag) | 14.44 | 15.78 | 15.71 | +1.34 | -0.07 |
| no fog | 14.17 | 15.21 | 15.08 | +1.04 | -0.13 |
| baseline (heat check) | 15.02 | 16.62 | 16.53 | +1.60 | -0.09 |
| baseline (after re-bakes) | 15.01 | 16.62 | 16.47 | +1.61 | -0.15 |

**Ruled out:** specular occlusion (off saves 0.03-0.15 ms, noise), tonemap (linear moves it +0.07 on
4.4, +0.20 on 4.6.3), sky reflections (save 0.57 on 4.4, 0.68 on 4.6.3), and the sky, fog, sun
shadows and trees, which each cost the same on both engines. **The 4.6.3 gap survives every row**
(+1.04 to +1.80 ms), so it is a base cost every 4.6.3 frame pays in its Metal renderer (driver
path, depth prepass, clustering or post passes), and it still scales with pixels (2026-11-24,
evening). The bench cannot isolate it further; a one-frame Xcode Metal capture / Instruments
Metal System Trace on each engine would show which pass grew.

## 2026-11-24, evening (ENGINE: fixed bench re-run - 4.6.3 really is ~1.5 ms / ~10% slower per frame)

Grep words: *4.6 slower*, *fps dropped after the upgrade*, *bench re-run*, *per-pixel cost 4.6*.

Re-run with the wall-clock bench (4e4301d): vsync_mode=0 and max_fps=0 confirmed on both, no more
pile-up at 16.67 ms. 4.4 from /tmp/rs-bl44 (0e751f1 + the new bench.gd), 4.6.3 from /tmp/rs-bl46
(4e4301d), 5 min idle between, Mac kept awake; drift +0.07 / +0.13 ms. Same triangles and draws.

| row (2880x1800 unless noted) | 4.4 median (p5 / p95) | 4.6.3 median (p5 / p95) | change |
|---|---|---|---|
| baseline | 14.98 (11.99 / 17.97) - 66.8 fps | 16.45 (13.12 / 20.28) - 60.5 fps | +1.47 |
| no sun shadows | 12.27 | 13.60 | +1.33 |
| no trees at all | 12.71 | 14.42 | +1.71 |
| no fog | 14.18 | 15.19 | +1.01 |
| + SSAO | 18.14 | 19.93 | +1.79 |
| + glow | 17.65 | 19.43 | +1.78 |
| HYBRID | 15.49 | 17.40 | +1.91 |
| BAKED | 12.83 | 14.64 | +1.81 |
| 3D at 1600 lines | 12.76 | 13.96 | +1.20 |
| 3D at 1080 lines | 8.05 (124.0 fps) | 8.40 (118.4 fps) | +0.35 |

**The extra cost scales with the number of pixels** (+0.35 ms at 1080 lines, +1.20 at 1600, +1.47
at 1800) and barely with the scene (shadows off or trees off move it by a few tenths): 4.6.3 spends
~10% more per pixel on this M1, somewhere in the per-pixel path. Relative costs keep their order
(shadows -2.8, trees -2.0..-2.3, SSAO +3.2..+3.5, glow +2.7..+3.0, BAKED -1.8..-2.2). Physics: see
2026-11-23, night - tiny drift only. Not yet known WHICH per-pixel stage grew.

## 2026-11-24 (ENGINE: GPU bench 4.4 vs 4.6.3 - 4.6.3 draws ~1.4-1.9 ms slower; the bench's own clock was snapped)

Grep words: *4.6 slower*, *fps dropped after the upgrade*, *16.67 ms*, *bench stuck at 60 fps*,
*delta smoothing*, *first launch takes forever*.

Same code (0e751f1 on 4.4, cfdffaa on 4.6.3 - only the project flag differs), Mac M1, fullscreen
2880x1800, noon, uncapped, both runs cool (drift -0.13 / +0.00 ms). Both engines: "Metal 3.2 -
Forward+ - Apple M1 (Apple7)", same triangles and draw calls (369k / 481 at baseline).

| row | 4.4 median | 4.6.3 median |
|---|---|---|
| baseline | 15.23 ms (65.6 fps) | 16.67 (60.1) |
| no sun shadows | 12.44 | 13.89 |
| no trees at all | 12.88 | 14.47 |
| BAKED shadows | 12.88 | 14.81 |
| HYBRID shadows | 15.62 | 17.42 |
| + SSAO | 18.12 | 20.00 |
| + glow | 17.71 | 19.49 |
| 3D at 1080 lines | 8.07 (123.9 fps) | 8.33 (118.6) |

**The 4.6.3 medians sat on exactly 16.67 ms on six rows** (all three baselines among them), i.e. on
the 60 Hz panel's refresh, while 4.4's moved freely (15.23 / 15.10 / 15.15). The bench timed frames
with `delta`, which Godot SMOOTHS (application/run/delta_smoothing, default on) by snapping it to the
refresh period - so those rows cannot say what the frame really cost. **Rows slower than one refresh
cannot be inflated by that, and they show 4.6.3 1.3-1.9 ms slower (SSAO +1.88, glow +1.78, HYBRID
+1.80): that part of the regression is real.** Fix: `bench.gd` now times frames from the wall clock
(`Time.get_ticks_usec()` between frames), re-asks for vsync off after the fullscreen switch, prints
the vsync mode it ended with, and adds p5 per row. Re-run both engines with it before deciding.

Also: the first 4.6.3 bench ran 42 min without finishing (log: "Shader cache miss"); the re-run took
410 s - expect a long first start on 4.6. 4.6.3 warns "Image format RGBFloat not supported by
hardware, converting to RGBAFloat" 42 times from `effects.gd _curve_tex` (harmless).

## 2026-11-23, night (ENGINE: Godot 4.4 -> 4.6.3 - measured; the car did not move, the sky light did)

Grep words: *godot 4.6*, *engine upgrade*, *migration*, *looks brighter after the upgrade*, *sky
ambient brighter*, *lap times changed after upgrade*, *baselines*.

sagi: "before fixing these i want to migrate the build to godot 4.6". PR #4 merged first (sagi's
choice), the move is its own branch. Plan: `docs/PROMPT-godot-46-migration.md` (from the Mac's
"before PR4 drive" stash, not committed). Installed on the Mac BESIDE 4.4:
`/Applications/Godot_4.6.3.app` (official universal build, SHA-512 matches the release sums,
notarised, Gatekeeper accepts it). `check.sh` now looks for the 4.6.3 app first.

**How it was measured.** `tools/baseline/` (new): `capture.gd` runs one scripted test per process,
headless at a fixed 120 Hz, unchanged on either engine; `run.sh` runs the set with one binary;
`compare.py` diffs two result directories. Tests: a standing-start drag run with 25 s of coast-down,
the pogo statistic at 198 / 299 / 468 / 489.6 km/h (spun-up wheels, neutral, 4 s each), a constant-
steer constant-throttle circle on the drag strip's asphalt runoff pad (r 95 m), three laps of each
circuit behind a pure-pursuit harness, SHAKEDOWN streamer counts on arrival and after 60 s, and the
golden ground lattice. **4.4 repeats itself bit for bit** (cloud: all eight; Mac: four re-run), so
every difference below is the engine. Summaries: `docs/baselines-4.4/`, `docs/baselines-4.6.3/`.

| quantity (Mac, M1) | 4.4 | 4.6.3 |
|---|---|---|
| ground lattice sha256 | 80bffdd150893337... | **identical** |
| 0-100 / 0-160 / 0-200 km/h | 5.19 / 10.50 / 17.68 s | identical |
| 402 m / 1000 m | 13.40 / 24.08 s | identical (traces part at 9.5 s, by 3 mm) |
| km/h after 30 s; after 25 s coast | 226.25; 98.84 | +0.0001; -0.0001 |
| pogo % ticks < 15% static load, 198 / 299 / 468 / 489.6 | 0 / 0 / 0.83 / 1.04 | identical |
| skid pad: km/h, yaw rate after 30 s | 64.37, 0.5496 rad/s | 64.24, 0.5466 (paths part at 3.7 s; 8.7 m apart at 30 s) |
| DIRT CIRCLE laps | 20.108 / 20.100 / 20.100 | identical |
| RALLY LOOP laps | 73.267 / 73.217 / 73.200 | 73.267 / 73.233 / 73.192 |
| ASPHALT RING laps | 54.742 / 54.225 / 54.242 | 54.725 / 54.275 / 54.283 |
| SHAKEDOWN streamer: live/built/colliders, arrival and after 60 s | 139/144/16, 184/586/24 | identical |

So: straight-line physics and the ground are the same to the millimetre; turning drifts by a few
hundredths of a second a lap and a few metres over 30 s of circling - small, but real, and it starts
at the spawn settle on the two hilly circuits. The cloud (Linux x86) gives the same picture (its 4.4
lap numbers differ from the Mac's by up to 0.06 s: baselines are per platform). The pogo reference
of 2026-08-13 (4% at 468 km/h) was a different method; these are the new reference.

**The look moved: lit ground about 5-10% brighter on 4.6.3, sky itself unchanged** (cloud stills,
SHAKEDOWN, chase view at 6 m, noon). Isolated by switching one term off at a time on both engines:
the sun's direct light and its shadows are the same, a flat ambient COLOUR is the same, and a plain
one-colour sky gives the same ground - the difference is how 4.6 turns OUR SKY's gradient and
clouds into ambient light (sky ambient on a shaded patch of grass ~+20% in linear terms). Not the
glow change (glow is off unless gfx_high), not fog, not the sky's sun disc, not the sky-reflection
roughness-layers default (8 -> 7; forcing 8 changes nothing). Left as the engine draws it; to restore
the 4.4 look, lower `ambient_light_sky_contribution` - sagi's call on the drive.

Not checked yet: the GPU bench on 4.4 vs 4.6.3 (takes over the screen), the drive checklist in the
plan, and the DualShock 4 on 4.6.

## 2026-12-21 (big dirt/dust plume TEST + GPT-6.3 Astra's plume shader on [K]; nothing adopted)

**Test build, awaiting the user's drive.** Asked for: the dirt/dust plumes "10x larger at end of
life and getting larger much faster", on dirt only for now, compared on both the game's material and
the shader GPT-6.3 Astra wrote. Two live toggles in `effects.gd`, shown on `[J]` and as a toast:
- **`[N]` big-plume test, ON by default.** `_grow_for()` rewrites only the plume's growth curve:
  end diameter x`plume_end_mult` (10), knee `plume_grow_speed` (3) times earlier in the life, and the
  knee at `plume_knee_share` (0.85) of the new end, so most growth is early. Mult 1 + speed 1 gives
  today's curve exactly. Cull box widened to 120 m while on. **This undoes the shrinking tail that
  was a fill-rate fix**, so expect the frame rate to fall: on the cloud software renderer the same
  68 km/h frame went from 145 ms to 484 ms GPU (3.3x). Only a ratio; the M1 `[J]` reading is the one
  that counts. At 68 km/h the 10x plume already swallows the chase camera.
- **`[K]` plume material: game StandardMaterial3D or Astra's `shaders/dust_plume_astra.gdshader`.**
  Astra's file is verbatim apart from a header. It compiles on 4.4 and renders the same as ours. Its
  soft ground fade is a cheaper copy of our existing `proximity_fade` (one reciprocal per pixel instead
  of a matrix multiply). Two known regressions: **no mipmaps** on the atlas (distant shimmer) and
  **`fog_disabled`** (far plumes ignore the aerial fog). If either shows in the drive, that is why.
Astra's engine loop bank (`6.3Astra_results/engine_sounds`, on the Mac only) was also checked: it
rebakes byte-identical, seams clean, 22,050 Hz mono 16-bit, 1,000-7,000 rpm on/off. Not wired in.

## 2026-11-23, later still (two bugs logged, not fixed: trees pop in after a shadow-mode switch; tunnel exit backwards)

Grep words: *trees spawn close to the car*, *trees pop in*, *tree shadows pop in*, *after switching
shadow mode*, *turn around in the tunnel*, *fell out of the tunnel*, *drive back through the swap*.

sagi, driving 23a7965 on the Mac: "when switching between shadow modes ... the trees (very few)
sometime seem to spawn only when really close to the vehicle and also the behavior seems to extend
to the some random shadows of the trees (more then a few). also when reaching the transition point
of the tunnel, the user can just circle back and fall out of it." Both are on the after-arc fix list
in `docs/ROADMAP.md` with suspects. sagi's order: **migrate to Godot 4.6 first, then fix these.**

## 2026-11-23, late (BAKED car shadow verdict: right; under-car darkening added to LIVE and HYBRID)

Grep words: *car shadow verdict*, *under-car darkening*, *contact shadow in live*, *sky occlusion under the car*.

sagi drove 072bbe4 on the Mac in BAKED: "the shadow is the same darkness as the trees shadow / it
stay that darkness wherever it crosses / slight extra darkness is there- add it for the live shadows
too / on morning or evening sun it looks fine- same as the live but with the added darkness straight
below". So the sun-only car shadow is accepted as it is.

Change: the sky occlusion under the car (`car_ao` in `StageChunks.CAR_GLSL`) now runs in every
shadow mode. LIVE's ground material carries the same CAR_GLSL and writes `AO = car_ao(wpos)`; HYBRID
already used the baked material. `car_ao_on` (default on) is separate from `car_on` (the car's SUN
shadow, BAKED only - LIVE and HYBRID get that from the shadow map). `world.gd _update_car_shadow()`
sets `car_inv` on both ground materials every frame. Stage ground only: the legacy map's terrain
does not have it. Cloud side views (LIVE without, LIVE with, BAKED): a soft extra darkening right
under the body and between the wheels, the same in LIVE and BAKED.

## 2026-11-23, evening (BAKED car shadow too dark, darker again over tree shade - now takes only the sun)

Grep words: *car shadow too dark*, *car shadow darker than the trees' shadows*, *double-dark overlap*,
*decal shadow*, *contact shadow*.

sagi on the decal car shadow from the entry below: "on the car shadow tho its much darker then the
other shadows and also make an even darker overlap- an overlap should be mostly where the global
illumination (sky diffusing) is hidden by the car and not on every shadow". Both are what a Decal
does: it blends black over the ground's colour, so it takes the SKY light away as well as the sun
(darker than a real shadow, which only loses the sun), and over a tree shadow it darkens ground that
has no sun left to lose.

Fix: no decal. The BAKED ground shader (`StageChunks.CAR_GLSL`) computes the car's shadow itself.
Each ground pixel near the car (within 30 m) casts a ray toward the sun through the car's body box
and cabin box, in the car's own frame (`car_inv`, set each frame by `world.gd _update_car_shadow()`),
and loses the sun where the ray hits: `sv = min(tree shadow, car_sun)`. Same path as the trees'
shadows, so the same darkness, and min() means an overlap is no darker than either shadow. Sky
light is dimmed only right under the car (`car_ao`: a soft footprint, 45% at most, fading out within
~1.2 m below the body), written to AO so it affects ambient light only. Cloud stills at three times of
day: the car's shadow has the same tone as the trees' beside it, overlaps show no extra darkening,
and at a low evening sun it is thrown ahead along the road as in LIVE. Cost: two box tests per
ground pixel within 30 m of the car; the decal pass is gone. Not yet checked on the Mac.

## 2026-11-23, later (BAKED shadows now match the live ones: a cached sun shadow map; car shadow from the sun)

Grep words: *baked shadows wonky*, *christmas tree shadows*, *shadows stretch at low sun*, *baked
shadow shape does not match*, *car shadow too small*, *sun cache*, *cached shadow map*.

sagi on BAKED: **"when having an extreme angle- such as on afternoon or other sharp angles, the
shadows start to stretch into a Christmas tree shape where every cell stretches horizontally to its
length. they usually don't seem to match the cast on shadow in shape and boundaries at all ... also
the under shadow for the car is too small"**. Side-by-side shots confirmed: live = long sharp
stripes, baked = soft blobs in other places. Causes: (1) shade stored only per ground VERTEX (1.4 m
grid, blended across triangles) - a long thin low-sun shadow became stacked grid bars; (2) trees
modelled as smooth cones with an invented soft edge, not the mesh the live shadow uses; (3) the car
got a fixed 2.4 x 4.9 m oval, dark only inside ~1.1 x 2.2 m, straight down whatever the sun.

- **`sun_cache.gd`: a REAL shadow map, drawn once and kept.** An orthographic camera along the sun
  renders the trees' depth (the same 24-triangle silhouettes the live shadow map uses, sharing the
  chunks' MultiMesh resources) into its own world: 2048^2 RGBA16F over 320 m (0.16 m/texel), depth
  split into coarse+fine channels. The baked ground shader compares against it with a 2x2 PCF;
  beyond the region the per-vertex bake still applies, blended at the edge. Redrawn only when the car
  is 40 m off centre (centred 1.5 s ahead), when new trees stream in (at most every 0.5 s), or when
  the sun changes - not every frame like the live map (~2.6 ms/frame). Centre snapped to whole
  texels so edges do not crawl. Cloud shots: baked now shows the same stripes as live, evening and
  morning (/mnt/project-files/perf/baked-shadows-before-after.png). **Mac cost not measured yet.**
- **Car shadow (world.gd `_update_car_shadow`)**: the hull of the body and cabin boxes projected
  along the sun, as a Decal on the ground layer only (render layer 2 on stage chunks - it used to
  darken the car itself), cached per 4-degree bucket of car-vs-sun angle; alpha 0.6 x shadow opacity
  since a decal also darkens ambient light.

---

## 2026-11-23 (retest clean; [L] / shadow-mode change re-bakes in place - no freeze, no thin ground)

Grep words: *time of day freeze*, *[L] stutter*, *shadow mode switch freeze*, *ground reload*,
*thin ground after switching*, *map edge*, *VOID RESCUE*.

- **sagi's retest of aef8259, BAKED: no mid-stage fall** in 19 min (1043 s on SHAKEDOWN, 38 s at
  150+ km/h, longest 10.8 s, top 218 km/h; framelog-2026-11-23T10-43-17.csv). One `VOID RESCUE`,
  `(949.5, -0.7, -989.9) 80 km/h`: that is 0.3 m past the stage ground's NORTH edge (z1 = -990.2),
  where sagi was looking for the end of the map - the edge itself is open to the void.
  **Decision (sagi, 2026-11-23): keep the map edge open; the VOID RESCUE is the edge's only
  handling** - no wall, no barrier. Don't add one without asking.
- **The [L] / shadow-mode switch was the worst thing left.** `rebake()` unloaded every chunk and
  primed from nothing: freezes of 1.20-1.77 s (182, 442, 497, 1022, 1107 s), and at 140-214 km/h
  live chunks fell to 7-57 for seconds. **Now it re-bakes IN PLACE**: chunks stay (colliders too),
  are only marked stale (`_bake_gen`), and are rebuilt nearest-first; `_have()` treats a stale chunk
  as missing. Headless, BAKED, 170 km/h, three [L] presses: worst frame unchanged (14-24 ms), no
  holes under the car.
- **Measured on the way: a low sun halves the baked build rate.** BAKED at MORNING (28 deg sun)
  holds ~90 live chunks at 170 km/h against ~195 at NOON - longer shadows reach more trees per
  vertex. The ground under the car stays solid (shell first); it is the far field that thins.

---

## 2026-11-22, evening (fell through again in BAKED at 150-170 km/h - the car's own ground was queued last; pad sides walled)

Grep words: *fell through the map*, *fell through the ground*, *VOID RESCUE*, *baked shadows*,
*coarse chunk under the car*, *off the transition pad*, *tunnel approach edge*.

sagi, after bb20a76: **"on about 150-170kmh in baked mode i succeeded in replicating the map fall
through"**. Four `VOID RESCUE` lines (godot2026-11-22T16.59.55.log):
`(-2068.4, 3.1, -1749.7) 80 km/h`, `(-2024.9, -7.0, -4276.5) 84 km/h`,
`(-480.0, 5.3, -3346.0) 158 km/h`, `(-251.4, -5.3, -3224.9) 175 km/h`. Live chunks were a healthy
203-222 before the fast falls and no shadow/time-of-day change was near either.

1. **The fast falls, reproduced headless (BAKED, 170 km/h, s~800): the car's own chunk was coarse
   (lod 2, no collider) with NO job open for it.** `_consider` adds `r_view` to the priority of any
   chunk that exists but is too coarse ("can wait behind one that does not exist at all") - which
   put the car's own ground behind every missing chunk out to the horizon. LIVE built fast enough
   to get there anyway; BAKED did not. A healthy live count does NOT rule this out. Fix: the penalty
   applies only outside `r_solid`. Verified: 4 parallel full-stage runs at 158-180 km/h, BAKED, no
   holes under the car, no falls (before: fell at s~800 in 2 of 3 runs).
2. **The slow falls were off the side of the start and finish tunnel approaches** (both points are
   at the map's west edge, x ~ -2025..-2068). `area_manager.gd` now gives each pad invisible side
   walls from the mouth to past the map edge, plus corner walls beside the tube mouth. Probe: drove
   off the pad sideways at 155 km/h - stopped by the wall, no fall; straight through the tunnel and
   the swap back to the start still works.

---

## 2026-11-22 (fell through the ground mid-stage: shadow bakes held up the car's ground - fixed)

Grep words: *fell through the map*, *fell through the ground*, *fell through the world*, *no
collider under the car*, *coarse chunk*, *baked shadows*, *hybrid shadows*, *streamer falls behind*.

sagi corrected the 2026-11-18 report: the fall was **"in the middle of the map on a random spot where
the road was unbroken"**. Frame log (19:18 drive): at 120-160 km/h the streamer built 6-9 chunks/s
while releasing 1.5-2x that, live chunks 210 -> 120 by the fall. No job stuck, no re-bake nearby.

**Reproduced headless** (real car physics, held at 43 m/s along the road from s = 420): LIVE never
falls; **BAKED fell at s = 788 on unbroken road**, and HYBRID intermittently at the same place.
Two mechanisms, both from the shadow bake added 2026-11-18:
1. **The collider waited for the bake.** A chunk's full-detail rebuild kept its old coarse (lod 2,
   no collider) self until `_finalise`, which in a baked mode comes after the tree gather and the
   worker bake. Caught: car on (-31,-86) at lod 2, `col = null`, its own lod-1 job sitting in "bake".
2. **A far bake blocked the near ground.** Only one job runs at a time and no re-scan happens while
   it is open; a bake keeps a job open for many ticks. Caught: car on (-19,-79) at **lod 4, no
   collider**, while the open job was (-9,-72), ~450 m away.

Fixes, `stage_chunks.gd`:
- `_early_collider()`: the moment a lod-1 job's heights are sampled, its collider goes in; the bake
  runs after. `_finalise` swaps in the chunk's own collider (and trunks) in the same frame.
- `_solid_shell_short()` / `_preempt_job()`: if the ground under the car or 2 s along its motion is
  not solid and the open job is a bake for something else, that job is dropped (its worker finishes
  alone and is reaped by `_reap_orphans`) and the streamer re-scans. At most one drop per 0.25 s.
- Urgent budget: if solid ground runs out within 1 s and the open job is the car's shell, it runs
  at `urgent_budget_ms` (8 ms) per tick instead of a 1 ms slice. A worse frame beats a fall.
- Verified: 4 full-stage runs (HYBRID x2, BAKED x2) run in parallel to slow the build like the Mac:
  **no falls, no holes under the car**; LIVE unchanged (0 drops, 0 urgent steps). Drops per run
  15-53, urgent steps 6-249 - watch for hitches on the Mac in the baked modes.

---

## 2026-11-18, night (fell through the ground mid-stage at 155 km/h - cause open; void rescue)

Grep words: *fell through the map*, *fell through the world*, *falls forever*, *void*, *off the
transition pad*, *finish tunnel*.

sagi: **"fell through the map on the last bit"**, at ~155 km/h near the end of SHAKEDOWN (frame log
19:18 run, t~634 s: dust stops, speed bleeds ~4 km/h/s on drag alone, never recovers). Not the
shadow re-bake: the last one was 76 s earlier and the ground had fully reloaded.

- **CORRECTED 2026-11-22 (sagi): the fall was "in the middle of the map on a random spot where the
  road was unbroken"** - not at the finish. The cause is still OPEN. The frame log has no car
  position, but it shows detailed ground chunks ("live") falling steadily from ~210 to ~71 in the
  ~20 s before the fall, mid-stage, which points at the ground streamer (colliders not built ahead
  of the car), not at the map's edge.
- A separate, real hole found while chasing it (headless probe): past the stage ground's west edge
  the road becomes the 44 m transition pad and the finish tunnel, and off the pad's SIDE there is
  nothing but the collider-less backdrop - leaving it sideways at 155 km/h falls forever. Driving
  the finish, the tunnel and the swap straight at 43 m/s does not fall.
- **Fix:** `world.gd _void_rescue()`. A car that drops `VOID_DROP_M` (25 m) below the last height it
  held without free-falling is put back on the nearest road point (engine/tyres reset as [R]) and
  prints `VOID RESCUE: car fell from (x, y, z) ...` to the log, so the next fall names its spot.
  Probe: drove off the pad at 155 km/h, rescued 1.1 s later at s = 5092 on the road.
- Still open: the pad edge itself could get a physical bank or barrier so you can't leave it.

---

## 2026-11-18, evening (bench 3: BAKED shadows save the whole shadow cost; HYBRID saves nothing)

Grep words: *bench*, *baked shadows fps*, *hybrid no faster*, *shadow pass cost*, *bench ran
windowed 1280x720*, *screen locked*.

Bench on 367da4c, Mac fullscreen 2880x1800, noon, SHAKEDOWN from 369 m at 25 m/s, uncapped.
Heat drift +0.00 ms (first vs last baseline). Rows shared with the 96f3d9c bench repeat within
~0.3 ms. File on the Mac: `bench-2026-11-18T16-10-54.txt`.

- **An earlier attempt was invalid:** the Mac was on the lock screen, so macOS refused fullscreen
  and the game ran in a 1280x720 window. Always check the report's `window=` line is ~2880x1800.
- baseline **15.00 ms** (66.9 fps avg), 369k tris, 481 draws.
- **shadows BAKED: 12.50 ms (-2.50)**, p95 13.19, i.e. the same as no sun shadow at all (12.40,
  -2.60). The bake recovers the whole shadow-pass cost.
- **shadows HYBRID (live 40 m + baked): 15.19 ms (+0.19)**, and a 40 m live range alone is +0.28.
  So the cost is in *running a shadow pass at all*, not in its reach or its caster count (trees
  casting no shadow: -0.14).
- Shadow diagnostics: 2048 map -1.11, hard filter -0.42, 1 split -0.19.
- Glow levels 4-7 only: +3.52 vs full glow +2.71, so trimming levels is not the glow fix.
- SSAO +3.18, glow +2.71, fog -0.83, plain sky -0.42, sway 0.00, no trees -2.50.
- 1600 lines 12.71 ms (78.7 fps); 1080 lines 8.06 ms (124 fps).
- After the re-bakes the scene draws 400k tris vs 369k at start (+31k) with no time cost; the bake
  leaves something extra drawn - unexplained, to look at.

---

## 2026-11-18, later (baked shadows: HYBRID and BAKED shadow modes; forest-floor AO)

Grep words: *baked shadows*, *shadow mode*, *hybrid shadows*, *trees too pale/grey*, *no sun
through the trees*, *evening all in shade*, *contact shadow*, *stutter when switching time of day*.

The perf plan's step 4/5 (sagi: "lets have two options- one with completely baked and one with
what you suggested"). Tab panel "Graphics shadow mode": LIVE (unchanged, still the default) /
HYBRID / BAKED.
- **What is baked.** When a ground chunk is built, every spruce that can shade it is tested
  against each vertex for the current sun direction:
  - **Trees:** cones of the crown's size. The trees come from the new pure, cached
    `StageForest.chunk_trees()`, so trees in chunks not yet built still cast. Each tree also gets
    a per-instance sun visibility from its neighbours.
  - **Forest-floor AO:** the darkening under crowns, carried to the engine as `AO`. That is the
    job SSAO was paid 2.9 ms a frame to approximate.
  - **The look:** the ground and the trees use a `light()` with Godot's own Burley diffuse, and
    take the darker of the live and the baked shadow.
- **HYBRID:** the live shadow map reaches only `gfx_shadow_live_m` (40 m): the car and the
  nearest trees, crisp and moving. Beyond that, the bake.
- **BAKED:** no shadow map at all. The car gets a soft Decal contact shadow.
- **Bugs met on the way, so a regression is recognisable:**
  - **Baked trees came out pale grey.** Cause: a hand-written specular term. Fix: removed. Also,
    without the shadow map's self-shadowing the inner boughs were lit, so a radial self-shadow
    from the unit-height mesh now darkens them.
  - **Evening was all shade.** Cause: Lambert instead of Burley lost the grazing sun, and solid
    cones over-occluded. Fix: a 0.82 crown fill and 0.85 opacity per crown.
  - **Pixel checks** against LIVE match within a few levels on lit and shaded ground at noon and
    evening. Baked shadows are softer: one value per 1.4 m vertex.
- **Cost of the bake (cloud CPU, per chunk):** noon ~8 ms, morning ~23, evening ~38. It runs on a
  **WorkerThreadPool** thread, so it cannot hitch a frame. On the main thread it was 33-100 ms at
  low sun. prime() bakes inline, because the car stands on those chunks.
- A time-of-day change in HYBRID or BAKED re-bakes the stage ground: the car's shell at once, the
  window streams back over a second or two.
- The bench has two new rows, "shadows HYBRID" and "shadows BAKED". They park the car while the
  ground re-bakes, so every row still measures the same stretch.

---

## 2026-11-18 (dark green square fixed; 3D resolution option; a benchmark that measures each system)

Grep words: *big dark green square*, *square with no hitbox*, *clips the start area*, *backdrop*,
*resolution*, *1080p*, *2560x1600*, *benchmark*, *--bench*, *overheating*, *throttling*,
*engine damage power loss*, *steering pull*.

- **"A big square with dark green color all over the map, which sometimes clips the starting area,
  and has no hitbox"** (sagi). It was Arc E's backdrop, the distant-forest sheet under SHAKEDOWN. It
  is 1.6x the 4 km area, so it reached z = +200 and lay over the legacy map's south half, at
  SHAKEDOWN's elevation, with no collider. Checked along the whole stage: it never pokes through
  SHAKEDOWN's own ground (18,711 samples, worst 2.8 m below). Fix: it is drawn only while the car
  is on, or within two chunks of, the stage ground. Before/after screenshots from 400 m over the
  legacy map show the sheet gone.
- **3D resolution option** in the HUD menu (H): window (native), 1600 lines, 1080 lines. It is saved,
  and the fps line shows the 3D render size. Fullscreen on the MacBook Air renders 2880x1800 (the
  macOS scaled backing size), but the panel is 2560x1600. This is the user's request (step 2 of
  the perf plan), not a hidden render-scale default: the default stays native.
- **`--bench`** (`scripts/bench.gd`, launch with `Godot --path . -- --bench`). It replays one fixed
  path through the forest (noon, chase cam, uncapped, fullscreen) once per configuration, changing
  one thing each time, and writes `user://bench-<time>.txt`. The configurations are:
  - baseline
  - no sun shadows
  - trees cast no shadow
  - no trees
  - no sway
  - built-in sky
  - no fog
  - + SSAO
  - + glow
  - 1600 lines
  - 1080 lines
  - baseline again

  Metal reports no GPU time, so the difference against the baseline is each system's cost. The
  repeated baseline catches thermal drift. A cloud run showed what the triangles are: trees are
  only ~160k of ~680k per frame. The ground chunks are the rest.
- **Where the triangles go.** Measured with a cloud probe: chase cam, 300 m into SHAKEDOWN, noon, parked.
  "Primitives" counts every pass, so the shadow map's share is included. Before the fix:

  | Share | Primitives | Draw calls |
  |---|---|---|
  | Total | 589k | 559 |
  | Legacy map, 3 km away and drawn for nothing | 222k | 88 |
  | Trees | 159k | 119 |
  | Shadow pass | 81k | 49 |
  | Stage ground chunks | 78k | 123 |
  | Other (gates, tunnel, marks) | 34k | 83 |
  | Car | 13.5k | 94 |
  | Backdrop | about 0 | |

  **Fix: the legacy map and the reactive patch are hidden** while the car is more than 150 m
  inside the stage ground. Their collision stays. After the fix: **365k primitives, 468 draw calls
  (-38%)**. Main carried the same waste, so this was never a PR #4 regression. The car's 94 draw
  calls for 13.5k triangles are separate meshes, worth merging later.
- **FIRST BENCH ON THE MAC** (c884130, before the legacy-map fix; fullscreen 2880x1800,
  Forward+, noon, uncapped; file bench-2026-11-18T10-12-15.txt on the Mac). Baseline median
  **15.48 ms (64.9 fps)**. Thermal drift -0.20 ms, so the run is clean. Each row changes one thing
  against the baseline:

  | Config | Median vs baseline |
  |---|---|
  | No sun shadows | -2.83 |
  | Trees cast no shadow | -0.19 |
  | No trees | -2.44 |
  | No sway | -0.20 |
  | Built-in sky | -0.32 |
  | No fog | -0.89 |
  | + SSAO | +3.04 |
  | + glow | +2.58 |
  | 1600 lines | -2.38 (13.10 ms) |
  | 1080 lines | -7.14 (8.33 ms, 118 fps) |

  Reading: the cost is per PIXEL, not per triangle. Removing 174k tree triangles saves 2.4 ms;
  removing pixels saves far more. Shadows cost 2.8 ms, almost none of it the trees' casters, so it
  is the per-pixel shadow lookup plus the ground in the shadow map. Baking the sky is dropped
  (0.3 ms). The drives' 18-23 ms against this 15.5 ms is the dust plumes, heat and route. The bench
  slides a frozen car, so it emits no plumes. Physics and scripts (~4-5 ms of CPU) run in parallel
  with the GPU, so they do not add to the frame.
- **Overheating confirmed** (sagi, 2026-11-18): "you hypothesis of the over heating causing
  performance loss is right - noticeably about 10-20% loss of fps". The frame log of a 14-minute
  run shows the slowest 5% of frames falling from about 50-57 fps to 38-41 in the last 2-3 minutes,
  in light scenes of only about 450k triangles. Compare builds only from a cool Mac, over the same
  length of run.
- **Engine damage power loss and steering pull default to 0** ("they get in the way and annoy me
  when testing"): `damage_power_loss` 0.45 -> 0, `damage_steer_pull` 0.22 -> 0. Both are still in the
  Tab panel. Damage grip loss is unchanged.

---

## 2026-11-17, late (toward a 120 fps GPU baseline; first-30-seconds stutter; pace-note height)

Grep words: *stutter on entering SHAKEDOWN*, *first 30 seconds slow*, *shader compile hitch*,
*120 fps*, *vsync hides headroom*, *GPU ms*, *SSAO and glow are the cost*, *notes too high/low*.

Drive 3 (fullscreen 2880x1800, commit 05221be, framelog-2026-11-17T15-51-04.csv on the Mac),
fps by time of day with SSAO+glow toggled during the run: noon 47, morning 52, evening 59,
night 56. User verdict: "seems the ssao+glow are the main things causing the performance
issues". 160 m shadows measured about +4 ms over 100 m. The first-30-seconds slowness after
[B] coincided with shader compilation at 80-83 s into the log (first time the chunk, backdrop and
forest materials are drawn), partly overlapping the noon segment.

Changes (not yet driven):
- **Shader warm-up**: `world.gd _warm_shaders()` draws tiny copies of the chunk, backdrop and
  forest near/far materials in front of the chase cam for 0.5 s at boot, so their pipelines
  compile before the stage is entered rather than during the first seconds of the run.
- **Cheaper per-pixel cost**: the value-noise hash in the ground/backdrop/sky shaders is now an
  arithmetic hash (no `sin()`); the forest BACKLIGHT term is gone; the near-tree detail range is
  80 m (was 110); the sun uses 2 shadow splits (was 4). Cloud probe at 300 m: 528 -> 487 draw
  calls, 676k -> 587k primitives, look unchanged.
- **Measuring tools**: HUD menu (H) gets a GPU ms readout beside fps (shown only where the driver
  reports it; Metal may report 0) and an "Uncapped fps (vsync off)" toggle, because a 60 Hz
  vsync cap hides any headroom toward the 120 fps target. Not saved between runs.
- **Pace-note height**: slider in the HUD menu, saved in user://hud.cfg.

Plan: reach a 120 fps baseline fullscreen with SSAO+glow off, then add them back on top.

---

## 2026-11-17 (Arc E opens: roadside spruces, a road-window streamer, and the washed-out look fixed)

Grep words: *washed out*, *road looks white*, *pale grass*, *flat colours*, *low poly look*,
*trees*, *spruces*, *forest*, *hit a tree*, *void past the trees*, *dark ground at the horizon*,
*too many chunks loaded*, *chunks behind me still loaded*, *fog*, *haze*, *clouds*, *SSAO*.

Not yet driven. Everything below was verified by compile gate, headless probes and Forward+
screenshots in the cloud (lavapipe); feel, real-GPU frame time and the look on the Mac's screen
still need the drive.

**Why the stage looked washed out - it was a bug, not a missing feature.** The chunk shader's
grass/road/seal colours were declared without `source_color` AND passed as `Vector3`, so the sRGB
colours were used as linear light: the gravel (0.58 sRGB) drew as ~0.79 on screen, near white,
and the grass went pale. Fixed both halves (hint + pass a `Color`; a `Vector3` skips the sRGB
conversion even with the hint). The legacy ground's `StandardMaterial3D` read its vertex colours as
linear too; it now sets `vertex_color_is_srgb`. MEASURED pixels in the same chase view: road
0.80 -> 0.67, verge 0.73 -> 0.49. If the stage goes pale again, check these two first.

**The look (`world.gd`, `stage_chunks.gd`).** Filmic tonemapping (the linear mapper clipped sunlit
surfaces to white); ambient cut to 0.55 of each time-of-day preset so the sun can shade; exponential
haze tinted by the horizon colour (~60% at the 800 m road horizon); a sky SHADER with sun disc and
fbm clouds lit by the sun colour (no TIME, so its radiance only re-bakes on [L]); sun shadows out to
160 m; the ground shader gained value-noise detail at 0.4 / 5 / 30 m, darker compacted WHEEL LINES
`rut_pos` inside each edge, a noisy verge edge, and needle litter and moss under the trees. SSAO and
a soft glow sit behind a new Tab checkbox, `gfx_high` (default ON) - the one item whose GPU cost
could not be priced off the Mac.

**Spruces (`stage_forest.gd`, new).** Tall Norway spruces, 16-29 m, one per 33 m^2 before clearings,
from 5 m outside the carriageway edge, thickening over 7 m, with ~100 m-scale clearings from a
seeded noise field and no trees within 70 m of either road end (the tunnel mouths). Each tree's
position, height, lean, yaw and tint is a hash of a GLOBAL lattice cell and the stage seed, so the
same seed always grows the same forest and chunks partition it exactly at any LOD. Trees are grown
from the chunk's own height and edge-distance samples (no extra road search) and hang off the chunk's
mesh, so they hide, cache and free with it. Full-detail chunks carry a ~180-triangle spruce to 110 m
and a 24-triangle silhouette beyond (visibility ranges); the shadow map is drawn from the silhouette
only. Trunks are solid wherever the chunk has its height collider: one StaticBody per chunk with all
its trunks (22 bodies / 857 trunks at a typical spot), built complete before it enters the tree so
Jolt assembles it once. A gentle wind sway in the vertex shader. Tab: `stage_forest` (on rebuild).

**The streamer is a ROAD WINDOW (`stage_chunks.gd`).** Beyond the full-detail disc, only chunks within
`stage_band_chunks` (new Tab slider, default 2 = 90 m of forest) of the road between `road_behind`
and `road_ahead` metres of ROAD from the car are wanted; both lengths derive from the chunk budget,
which now buys road length (default: 791 m ahead, 198 m behind). Work is ordered by metres of road to
reach it, so forward road is built first. A coarse 96x96 backdrop of the base terrain, shaded as
distant canopy and dropped below the true ground by its measured worst over-shoot (9.7 m on the
default seed), fills everything outside the window (build 17 ms). MEASURED, default seed, 1500 m at
30 m/s from the start line:

|                       | before | after |
|---|---|---|
| chunks resident       | ~600 (peak 637) | ~190 (peak 197) |
| chunk builds          | 1909   | 881   |
| scan cost, mean       | 2.28 ms | ~1.0 ms |

Render, chase view 300 m into the stage, exact lavapipe counts: before 520 draw calls / 473 k
triangles (bare grass); after 544 / 700 k with the forest (976 k before the shadow-silhouette trick).

**The earlier half of this pass (6 commits by the previous session, golden probe byte-identical):**
grip resolved once per wheel per tick; SHAKEDOWN gravel answers road class without a road search
(roughness 738 -> 199 us a tick); the four surface effects ask the ground only for what they use;
pace notes find the nearest route point on a grid (354 -> 6 us); the hidden rear-view mirror no
longer renders the world a second time in chase view; HUD text one Label per line; the car merged
into a few meshes (569 -> 127 draw calls) and the legacy ground cut into 4x4 render tiles. Legacy
chase view: 1,213 draw calls / 2.55 M triangles -> 448 / 0.60 M.

**DRIVE VERDICT (2026-11-17, PR #4 build, frame logger armed; log
`framelog-2026-11-17T14-06-42.csv`, 675 s, 34,211 frames):** *"trees solid, rally loop feels the
same, time of day all look very good - maybe the night shadows are too strong"*. SSAO not toggled
(it defaults ON, so it was on throughout). *"performance do seem to suffer"* - which the log pins to
FULLSCREEN, not to this branch:

| 1280x720 window | middle frame | late (>25 ms) per 1000 | draw calls | physics scripts |
|---|---|---|---|---|
| before (Nov 16, main), SHAKEDOWN | 16.66 ms | 3.0 | 1364 | 4.01 ms |
| PR #4, SHAKEDOWN | 16.66 ms | 5.4 | 619 | 3.45 ms |
| PR #4, legacy map | 16.67 ms | 1.4 | 497 | - |

After going fullscreen at t=305 s (2880x1800, 5.6x the pixels): legacy map still ~60 fps (22 late
per 1000); **SHAKEDOWN GPU-bound at ~38 fps** (middle frame 26 ms, 635 late per 1000, 1.19 M
triangles vs 0.61 M windowed). No fullscreen "before" exists, so pixels vs the 160 m shadows vs SSAO
is not yet separated. [B] arrival still freezes 0.2-0.4 s (known prime() item); one 35 ms physics
stall at t=22 s.

**Follow-ups the same day (not yet driven):** a render-scale (FSR upscale) slider was added and then
REMOVED on the user's call - *"just swiping optimization problems under the rug"*; resolution
scaling is for much later, at much higher fidelity. The fullscreen cost is to be found and fixed
instead: first a fullscreen drive on main for the missing "before", then shadows/SSAO. NIGHT
shadows lightened: the ambient cut now scales with sun strength (night
keeps 0.95 of its fill, day 0.55) and the sun's `shadow_opacity` is 0.6 at night. If night looks
flat or day looks pale, those two lines in `world.gd` `_apply_tod()` are where to look.

**FULLSCREEN COMPARISON (2026-11-17, second drive, main at 2880x1800; log
`framelog-2026-11-17T15-34-52.csv`):** main held a steady 60 fps on SHAKEDOWN at every time of day
(1.68 late frames per 1000 over 478 s). PR #4 at the same size ran 38-42 fps, GPU-bound: noon
26.4 ms middle frame, 712 late per 1000, 70% of late frames waiting on the GPU - with FEWER draw
calls than main (974 vs 1244). So the cost is PER PIXEL, and only shows at Retina fullscreen. Night
was no worse than the other times, so it is not the night shadows. Response (B, not yet driven):
SSAO + glow now default OFF (full-screen passes); sun shadow range back to main's 100 m and softer
blur 1.0, with a Tab slider `gfx_shadow_m` (40-200 m) to A/B it; the cloud sky computes in the
half-resolution sky pass (a quarter of the pixels) with only the sun disc at full resolution. The
user ruled out render-scale upscaling as a fix. If fullscreen is still under 60, the next suspects
are the ground shader's per-pixel noise and tree overdraw.

**HUD menu (drive request, same day):** the test read-outs and the key help are folded behind a
menu on `[H]` (rebindable inside it, keys or pad buttons). Default shows only fps and the
track + time line, each with a tick box; a button cycles Minimal / All / key help only (bottom
left, wrapped) / test metrics only (top left). Saved in `user://hud.cfg`.

**If something regresses:** trees floating or sunk = the bilinear read in `StageForest.grow()` (apron
index is +1); a tree on the road = `clearance` vs the edge-distance field; ground popping in ahead =
`road_ahead` or the `_consider()` priority; the dark plane at the horizon back = the backdrop not
built (`_build_backdrop` runs from `configure()`).

## 2026-11-16, evening (D4 closed on the drive - the hiccups are gone)

Grep words: *hiccups*, *stutter after [B]*, *freeze a few seconds after arriving on the stage*,
*physics stall*, *jolt step spike*, *late frame*, *GPU-bound with lots of dust*.

**D4 is done.** The confirmation drive for the streamer fix (entry below): driver, *"i think it
looks better"*. The frame log agrees: 110 s logged, 107 s on SHAKEDOWN at up to 120 km/h, **27
late frames (>25 ms) in 6536, 4.1 per 1000, and none blamed on the streamer's scan or finalise.**
At 70-120 km/h it was 1.3 late frames per 1000.

What the late frames WERE, by ms lost:
- **710 ms - one Jolt step stall, 6.6 s after `[B]`** (t=16.7 s, 44 km/h): two physics ticks each
  ~150 ms over normal, worst tick 152.3 ms, 9 late frames. In the Jolt step itself, not
  `vehicle_m2` or the streamer's scripts. **New; on the after-arc fix list.** The driver did not
  feel it: *"no i dont think i felt a freeze after pressing B"* - probably hidden inside the
  arrival. It starts the same frame as the co-driver's second spoken note (TTS 16.38-17.37 s; the
  other 15 notes caused nothing), so the TTS call is a suspect too. Unproven guess: Jolt digesting the colliders added during the initial fill.
- 276 ms in 5 bursts - "after draw", the OS event pump (one was Cmd on quitting).
- 261 ms - the window opening (WINMODE).
- **254 ms - the known `prime()` freeze on arriving** (worst tick 198.3 ms, finalise 17.5 ms for
  16 chunks). Already on the fix list.
- 64 ms in 5 bursts - draw blocked in present, GPU-bound, each with 300-700 particles on screen
  (dirt/dust plumes most likely), 6-14 ms over. Minor.

Streamer while driving: 15.2 chunks built/s, 17.6 scans/s at **2.04 ms typical, 8.07 worst**,
finalise 0.43 ms/frame typical, **band re-marked 2 times in 107 s** (was ~2/s), r_solid 77-92 m.
**A normal SHAKEDOWN frame:** physics 4.01 ms in 2 ticks (vehicle_m2 2.42, effects 0.51, jolt
0.33, stage_area 0.04), idle 1.08 (pace_notes 0.45), render CPU 1.36. Legacy map: physics 2.39.
That is the "before" for the Godot 4.6 migration. If any of these numbers drift back up, the
streamer's bookkeeping is the first suspect - see the entry below.

The frame logger, `tools/framelog_report.py` and `tools/probe_streamer_equivalence.gd` were
removed; **restore them from commit c7b5a3d** for a before/after around the engine change.

## 2026-11-16 (the hiccups were the streamer's own bookkeeping - and D6's drive verdicts)

Grep words: *hiccups*, *micro-stutter with no fps drop*, *stutter worst in the first 20 seconds
after [B]*, *judder at speed on SHAKEDOWN*, *game stutters when another window is in front*,
*frame-time spike*, *late frame*, *chunk radius wobbling*.

**D4's one open item - "the game has hiccups sometimes", no fps drop, "worst in the first 20 sec" -
has a measured cause and a fix. Awaiting one drive to confirm; feel cannot be verified here.**
It was not GPU upload of new chunk meshes (the 2026-08-31 hypothesis), not the number of LOD
levels, and not the retire cache (2026-11-12). It was main-thread work the streamer did on ticks
when it had nothing to build.

### How it was finally seen: cut the frame into what the engine executes

Three drives had been logged with one number per frame, the engine's `delta`. That says WHEN a
frame was long and never WHERE the time went, and it turned out to be wrong in two ways besides:
`delta` is **clamped at 8 physics steps (66.7 ms)**, so a 70 ms stall and a 300 ms one logged the
same; and `Performance.TIME_PHYSICS_PROCESS` is the **worst tick of the last SECOND**, republished
once a second, which had been read as a per-frame figure.

`scripts/probe_framelog.gd` (temporary) now times each frame on the wall clock in the engine's own
sections - **idle scripts | pre | draw (render and the vsync wait) | post | physics ticks** - and
splits the script time PER SYSTEM by slotting marker nodes between the world's children (equal
priority means tree order, so a marker after system X runs after X and its subtree; the log
records zero order violations). Beside that: the five `PIPELINE_COMPILATIONS_*` counters, the
viewport's measured render time, window focus, every key and pad button as an event line, and a
fixed calibration loop timed each frame (if the same loop takes 3x longer, the CPU itself slowed).
`tools/framelog_report.py` reads the log and blames each late frame on a section and a system.

**What a normal frame costs on this machine (M1 Air, 60 Hz, 1280x720 window), in ms of 16.7:**

| | legacy map | SHAKEDOWN |
|---|---|---|
| physics, 2 ticks | 2.36 | 4.01 |
| - the car (`vehicle_m2`) | 1.49 | 2.40 |
| - `time_trial` | 0.07 | 0.71 |
| - effects | 0.36 | 0.42 |
| - Jolt's own step | 0.31 | 0.32 |
| `_process` scripts (`pace_notes` alone is 0.40-0.43) | 0.74 | 1.01 |
| between scripts and draw | 1.72 | 0.64 |
| render CPU | 1.03 | 1.27 |

(Those are AFTER the fix and with the car PARKED - a baseline, not a driving figure. Everything
else in the frame is the vsync wait.)

### Defect 1 - an idle streamer cost more than the car

`StageChunks.update()` re-asked the whole question on every tick that had no job in flight: walk
all 338 resident chunks for unloads, then all 1521 cells of the view window for wants. Measured in
the running game, per frame:

| state | streamer before | after |
|---|---|---|
| car PARKED on the start line, nothing left to build | **4.32 ms** | 0.01 |
| far field filling after `[B]` | 4.80 | 2.22 |
| car on the LEGACY map, where no chunk can be wanted | **2.25 ms** | 0.01 |

So a quarter of every frame went on confirming nothing had changed, on both maps - the calibration
bed had been paying 2.25 ms a frame for a stage it was 3 km away from since D4 landed. And it was
backwards under load: a late frame runs up to 8 catch-up ticks, and each one re-ran the scan.

**Fix:** what should be built or dropped is a function of two things only - which chunks are
resident, and where the car is. So it is asked once per LATTICE CELL the car stands in (1.4 m, the
ground's own resolution) and kept as a sorted work list and a drop list; the ticks that follow take
the next entry. A car out of reach of the area skips the question (exact: past
`max(r_view, 2 r_detail + span) + span` from the area box `lod_for()` answers 0 for everything).
View-window cells that are neither near the car nor on the road band - about 1000 of the 1521 -
are settled by one dictionary lookup before any distance is computed, which took a scan from
2.43 ms to 1.69.

**Proved to be the same streamer, not a similar one.** New against the old per-tick scan (fed the
same cell-centre position), compared call for call along a driven path - parked, pulling away,
40 m/s, 100 m off the road and back, stopped, turned round, flat out at 66 m/s, a 2 km teleport:
**5500 calls, 1676 chunks built, 502 restored from the cache, 0 differences** in the resident set,
LODs, colliders or cache order. 1023 scans instead of 5500. It works because a chunk's priority
depends only on its OWN state and distance, so the list IS what a rescan from the same cell would
choose, in the same order (ties keep scan order: the sort key is priority in micrometres above the
scan index).

### Defect 2 - the measured vertex cost tracked the MIX of chunks, not the machine

`_derive()` turns `_us_per_vertex` into the lead distance. It was fed
`max(this chunk's average, previous * 0.98)` over EVERY chunk. Off-road chunks cost ~1 us/vertex
and road chunks ~12, so eleven cheap chunks decayed it 20% and the next road chunk snapped it
back. Measured over a 5 s park and 1500 m at 30 m/s:

| | before | after |
|---|---|---|
| re-derives | **131** (2.4 a second) | 1 |
| `r_solid` | 65-100 m (72-103 m in the game) | 77-86 m |
| `r_detail` | 130-200 m | 155-172 m |
| corridor band re-marked | **130 times, 3.9 ms each** | once |
| streamer calls over 3 ms | 528 of 6600 | 129 |
| worst streamer call | 9.3 ms | 6.1 ms |

EVERY re-derive re-marked the whole far-field band - 218 centreline samples and ~18,000 dictionary
writes inside one physics tick - and about every other one also moved the band's edge by a whole
chunk row (4% more chunks built over the probe than with the radii held still). In the game a
frame that carries a re-mark shows a 5.5-7 ms scan against 2.0-2.2 without, which made **8-10 ms
physics ticks about five times a second during the fill after `[B]`** (24 re-derives in the 5 s
fill) and about twice a second while driving (104 in 50 s at 30 m/s). That is the shape of the
report.

**Fix:** only the kind of chunk the lead distance is ABOUT may move the figure - full detail, every
vertex paying the search (`sample_at()` marks the ones that did not with `StageArea.OFF_CORRIDOR`,
so the job already knows) - and the figure is the worst cost seen TWICE among the last five of
those: once could be a build the OS interrupted, twice is the machine. The band is re-marked only
when its reach in whole chunks changes, which is exact - it is marked in whole chunks.

**This also explains a 2026-09 entry.** The chunk-budget sweep "reported ~1500 chunks at EVERY
budget" when run headless, was written off as "streaming numbers are only meaningful in the
configuration that renders", and the vertex cost was noted "swinging between 4.6 and 22.5 us".
That was this estimator. Headless sweeps now separate cleanly: budget 128 → 138 resident chunks,
256 → 337, 512 → 562, 1024 → 592 (the Tab HELP text quotes these now; 256 and 1024 are unchanged
from the windowed sweep, the two in between had been measured mid-wobble).

### The same self-test, before and after, in the running game

Physics per frame (streamer's share), then the worst single physics tick, in ms:

| state | before | after |
|---|---|---|
| legacy map, parked | 4.55 (2.25), worst 3.62 | **2.36 (0.01), worst 1.59** |
| far field filling | 8.53 (4.80), worst 10.28 | **5.54 (2.22), worst 5.29** |
| parked on the stage | 8.14 (4.32), worst 4.81 | **4.00 (0.01), worst 3.69** |

The fill after `[B]` takes 3.9 s instead of 5.0. A deliberate 40 ms block of the main thread now
costs a 47-56 ms frame instead of 61-73, because the catch-up ticks behind it are cheaper.

### What was wrong in the earlier readings - mine included

- **"The hitches track the first ~40 s of a session, even on the legacy map."** No. The game had
  been launched from a shell BEHIND another app. A covered window is not vsynced: that run
  free-ran at ~137 fps for 28 s, and the long frames in it were the window being brought forward.
  **Launch it so it comes to the front** (`open -n -a /Applications/Godot.app --args --path ...`),
  and the logger now records focus so a run like that is flagged rather than analysed.
- **Losing focus mid-run is its own hitch, and it is the OS.** One self-test lost focus by
  accident: 50-60 ms frames at the switch, then a **638 ms frame with 557 ms of it blocked in
  present**, then several frames of 8 catch-up ticks with the calibration loop running 2-3x slow.
  Bursts of long frames at 0-20 km/h at the END of two of the driven runs are probably this - the
  driver stopping to quit - but that is a guess; the new log's focus and key events will say.
- **"It was chunk creation, confined to the first 20 s."** Stated after the second drive and not
  supported: the same analysis by session time shows the hitch rate does not follow the rate chunk
  meshes are created (0 late frames per 1000 across a minute that built 562 meshes).
- **A whole measured drive was destroyed by the compile gate.** The logger was default-on to one
  fixed path, and `./check.sh` runs the game headless for 60 frames - so the gate truncated the
  second drive's log, and the "backup" taken afterwards was a copy of the wreckage. The logger now
  refuses to run headless and never writes the same file twice. Only that run's printed analysis
  survives.

### Not claimed, and still open

- Whether this is everything the driver feels. A parked self-test cannot drive, so the at-speed
  case is inferred from per-tick costs. **The drive decides**, and the report will name whatever is
  left - the streamer's remaining spikes are a scan (1.7 ms, only when the car has moved to a new
  cell AND a job has just finished) and a full-detail chunk's finalise.
- Every tile on the path is still built about twice (1.99 builds per tile with steady radii),
  arriving at LOD 4, then 2, then 1. The 2026-11-12 "68% of churn is a different LOD" finding
  stands. The driver offered to cut a LOD level *if it were the limiting factor*; it is not, so it
  was not cut.
- Arriving on SHAKEDOWN - `[B]` or the tunnel - freezes for **208-215 ms**: `prime()` builds the
  16-chunk collidable shell in one tick and ignores the retire cache. On the after-arc fix list.
- No pipeline was compiled after startup in any self-test (counters flat at canvas 4, surface 24,
  draw 0; only background specializations moved),
  but those runs raised no dust or smoke. The drive log will show whether first use of an effect
  compiles one.

### D6 drive verdicts (2026-11-16) - three of four pass

- Gravel over tarmac mid-corner: *"is felt (i dont think before i see it, not sure what you meant
  here)"*. **Pass.** The "before you see it" wording was badly posed and is withdrawn - the patch is
  drawn in its own colour, so it is seen first. What was meant: the grip change arrives through
  the car and would be noticed by a driver not looking for it.
- Audio and dust change with the surface: *"wasn't tested enough but dust seems good"*. Dust
  provisionally good; **audio open**, and it cannot be judged until §6b's "tyre audio only fires on
  the handbrake" is fixed, so it rides with the bug run.
- Tarmac sections change how you drive them: *"tarmac does change the driving feel"*. **Pass.**
- Corner berm now on the outside: *"is better we will need to tweak it for a more precise
  generation - add this item"*. **Better**; added to the after-arc fix list with the warning that
  the ridge is about one lattice vertex wide, so tuning its numbers cannot make it precise.

---

## 2026-11-12 (D4's hiccup test could not have worked; the retire cache was smaller than the live set)

Picking the project back up after a two-month pause. The tree was left dirty mid-flight, with ~60
lines of instrumentation aimed at D4's one open item - the reported hiccups. Finished and committed
that work, then used it to check the TEST before spending a drive on it. The test was broken.

**§9's proposed discriminator was false.** It said: drive out, turn round, come back; the LRU cache
makes the second pass create almost nothing, so smooth-on-return means it IS chunk creation.
**Measured: the return pass rebuilt 101% of the outbound.** The user would have driven a minute and
learned nothing. Two causes, both measured:

**1. `cache_max` was a hard-coded 256 - smaller than the live set it exists to back** (338 chunks at
the default budget). Its own comment claimed "coming back costs nothing", which was simply untrue.
It is now DERIVED as 4x the resident budget, which is where the measured knee is:

| cache_max | return pass rebuilds | memory | cached |
|---|---|---|---|
| 256 (shipped) | **101% of outbound** | 156 MB | 256 |
| 1024 (now derived) | **38%** | 180 MB | 1024 |
| 2048 | 30% | 251 MB | self-limits at ~1155 |

x4 is most of the benefit for about a third of the extra memory, and the cache IS the memory ceiling
§5 probe 2 cares about, so it is deliberately not "as big as possible". This was also a
"derive bounds, never pick them" violation sitting in plain sight.

**2. 68% of all chunk churn is a tile being rebuilt at a DIFFERENT LOD, not new ground arriving** -
1553 LOD changes against 739 new tiles over a 1200 m out-and-back. The cache is keyed (x, z, lod),
so the same ground at a new detail is a miss **by construction**. That is the deeper reason a return
pass can never be free while three LOD levels exist, and no cache size fixes it.

**RULED OUT by measurement, so nobody re-tries it: more LOD hysteresis.** At 1, 2 and 3 chunk spans
the total build count is **1148 / 1164 / 1160 - flat**. The transitions are not band-edge dithering,
they are genuine detail changes as the car drives past ground, so widening the band cannot remove
them. The knob was reverted rather than shipped: a tunable that measurement says does nothing is
worse than no tunable.

**What the drive test is now:** open `[J]` and drive a stretch. The overlay reports resident chunks,
cache size and **worst build ms**. A hiccup that coincides with a spike in `worst build ms` is CPU
build cost; a hiccup while the overlay stays calm is GPU upload on first draw - which no CPU timing
can see, and which points at the LOD-level count as the remaining lever. Fewer LOD levels changes
how the stage looks, so that one is the driver's call rather than a measurement's.

**Also committed, from the mid-flight work:** `stage_max_chunks` (resident chunk budget, Tab slider
with the measured saturation curve in its HELP: 128 -> 162 chunks, 256 -> 338, 512 -> 538,
1024 -> 593, saturating at both ends), the `[J]` overlay's streaming line, and a `tuning_panel.gd`
banner-height fix - the banner is now reserved at the height of the longest HELP text, because a
banner that grows when a long explanation arrives pushes every row below it down, which moved the
hovered row out from under the cursor and flipped the banner every frame.

---

## 2026-09-05 (D6) — the road stops being one surface, and the berm was on the wrong side of every corner

**Phase D6 built and probe-verified; awaiting a drive verdict.** The stage's surface is now a
**profile along s**, which is exactly what D3 left a note promising. One factor per position -
`StageGen.surface_mix()` - and grip, road class, colour and audio are all interpolated from it, so
the tyre cannot grip one surface while the audio plays another. Grep words: *tarmac section
mid-stage*, *gravel over tarmac*, *loose on the outside of the corner*, *sealed stretch*.

**Three mechanisms, each for a physical reason rather than for variety:** a gravel stage runs
through SETTLEMENTS and those stretches are sealed (count derived from the stage's own timed length,
so a longer stage gets more villages rather than longer ones); cars DRAG GRAVEL onto the seal for
`gravel_drag_m` past the entry, which is why a section's two ends do not look or drive alike - the
entry is a long dirty smear in the direction of travel, the exit is a clean edge; and they throw it
to the OUTSIDE of every sealed bend, which is the classic way to lose a rally car.

**THE PLAN'S FILE LIST WAS WRONG, in the direction D1 predicted.** §5 D6 names `roughness.gd`,
`sound.gd` and `world.gd` as needing changes. **None of them did.** They read through the ground map,
so they got blended values for free - which is the payoff D1 was built for, and it said so at the
time: *"the moment D6 drags gravel onto tarmac it stops being theoretical, because the tyre would
grip one surface while the audio and particles played another."*

**Measured, six seeds:** the blend spans 0.000 to 1.000 exactly; worst step per 0.5 m is 6% of the
total swing in grip and in road class; **zero** field disagreements between `sample()` and every
single-field accessor; identical sections on regeneration. §1.1 re-proved - the calibration lattice
is bit-identical, because no legacy layer blends and D6 lives entirely in the generated area.

**THE PROBE THAT WAS NOT IN THE PLAN IS THE ONE THAT FOUND THINGS.** "Which side is the outside of a
corner" is invisible to all three probes the plan lists: the blend is still continuous, the fields
still agree, the sections still repeat - with the loose patch on the wrong side of the road.
Measured geometrically instead of derived - step a probe point the way the heading turns, because
that IS the centre of curvature, then ask `nearest_point` which sign of `lateral` it landed on -
**98-100% of ~4000 samples per seed say the inside is `lateral * curvature < 0`.**

**That exposed a D3 bug: the corner berm has been on the INSIDE of every corner since D3.**
`stage_area.sample_at()` used `signed * k < 0.0` for "outside", directly under a comment reading
*"piles MORE on the outside of a corner than the inside - which is the side that gets pushed"*.
`bank_curvature_at` agrees in sign with `nearest_point`'s curvature on the same samples, so the test
was simply inverted. Nothing else could have seen it - the berm was there, it was the right height,
and it was on the wrong side. **This changes how corners feel and wants a verdict of its own.**

**Two things the probe got wrong first, both the same failure as always.** The blend read
`0.000 .. 0.000` on every seed - a road that was 100% gravel end to end - because the gravel-drag
term was maxed across ALL sections, and a section that has not started yet is entirely "upstream of
its own smear", so drag was 1.0 everywhere before the last entry. Caught only because the probe
asserts the blend reaches **both** surfaces exactly; "continuous, and consumers agree" is true of a
road with no seal on it at all. Then the cost gate compared `road_mix_at` against `sample_at` as a
ratio and failed a build that was fine: a ratio cannot tell a second `nearest_point` search from
GDScript call overhead. Rewritten as warm-versus-cold - **the memo saves 71-83%**, so the residual
~15% is interpreter overhead, not a repeated search.

**One-entry `nearest_point` memo on `StageArea`**, because the ground map asks `on_road()` and then
`road_mix_at()` for the same position, and grip, surface, road class and audio may each ask again
for the same wheel in the same tick - every one otherwise paying the 11.4 us search D4 measured as
96% of a chunk vertex. It is what makes the chunk shader's per-pixel surface mix free: `sample_at`
has already done that vertex's search. **Invalidated in `_regenerate()`** - `gen` is replaced there
and a stale entry answers with the previous seed's road.

---

## 2026-09-05 (last) — a resident-chunk slider for performance runs, and a ceiling that had quietly stopped applying

**New Tab slider "Stage chunks resident"** (`stage_max_chunks`, default 256 — the value D4 was
accepted at, so nothing about the stage moves until you touch it). It replaces the hardcoded 256
draw-call share in `StageChunks._derive()`, which was the one number saying how much ground exists
around you; the far field's width derives from it exactly as before. The `[J]` performance overlay
now reports the streamer alongside draw calls and primitives — `chunks n/N resident`, collidable
count, peak, cached, and the three radii — because **what you asked for and what you got are not the
same number** and a sweep is unreadable without seeing both.

**Measured on the default stage, car parked on the start line:**

| budget | resident chunks |
|---|---|
| 32 | 126 |
| 128 | 162 |
| 256 | 338 (default) |
| 512 | 538 |
| 1024 | 593 |

It **saturates at both ends, and both ends are structural**. Under ~150 the collidable shell — derived
from the streaming BUDGET (ms) and the car's top speed, not from this slider — already fills the
budget, so the far field sits at its 3-chunk minimum width and the count stops falling. Past ~600
the 12-second view horizon binds instead (r_view 791 m), so widening the band adds chunks that are
outside the horizon anyway. The useful sweep is therefore **~150 to ~600 resident chunks**.

**A REAL BUG found on the way, and it is the kind that only shows up under measurement.**
`r_view = clampf(v_max * 12.0, r_detail, area._size * 0.5)` — the area's own edge as the ceiling.
But **`clampf(value, MIN, MAX)` returns MIN when MIN > MAX**: verified directly,
`clampf(791, 7893, 2000) = 7893`. `_us_per_vertex` is MEASURED and can spike; a spike inflates
`t_chunk`, `r_solid` and `r_detail` together, and the moment `r_detail` passed the area half-size
the ceiling stopped applying — so the view radius escaped the map. Caught in a headless sweep where
it reached **7893 m in a 4000 m area, holding 1543 chunks resident where the default holds ~340**.
`r_solid` and `r_detail` are now bounded by the area edge before anything derives from them, so
`min <= max` holds by construction. At default settings the radii are 80–230 m against a 2000 m
ceiling, so this changes nothing you can see — it stops a measured spike from turning into a
kilometre of resident ground, which matters now that the slider exists to be swept.

**A measurement lesson, since the first sweep was wrong and looked plausible.** Run headless, the
sweep reported ~1500 chunks resident at EVERY budget and a far-field width that never moved — a
slider that did nothing. Run windowed, the same sweep separates cleanly (126 → 593). The headless
run was the anomaly: with no renderer the measured vertex cost swung between 4.6 and 22.5 us and
took the derived radii with it, which is exactly what tripped the clampf bug. **Streaming numbers
are only meaningful in the configuration that renders**; the headless run is still worth keeping,
because it found the bug the windowed one hides.

---

## 2026-09-05 (later) — D5 drive verdict: the tunnel junction holds

**Driver: *"good - it seems to hold up as far as my testing went"*, on the ground-bounds fix above.**
That closes the sequence that ran from 2026-08-31 to today: mouth eight metres in the air, tube
buried in the hillside, staircase ramp, void drop on the return leg, pads lying across 245-305 m of
stage, mouth in a cutting, portals never rebuilt on a seed change, the pad blending along its own
axis instead of the map edge, and finally the ground overrunning the road by 25 m. **D5 is drive-
verified and ticked.**

**D4 is NOT, and it is one item: the hiccups.** *"stage streaming budget sometimes has stutters but i
didnt catch any fps drops ... the feel is that the game has hiccups sometimes"* (2026-08-31). The
standing hypothesis is chunk MESH CREATION - 26.6 new ArrayMeshes per second while driving, each
uploaded to the GPU on first draw, which is invisible to both physics timing and average fps and is
exactly that shape. **It cannot be confirmed headless, because headless has no GPU.** The test is
still the one written that day and it takes a minute: **drive a stretch, turn round, drive it again.**
The LRU cache means the second pass creates almost nothing, so if it is smooth the hiccup is chunk
creation and the fix is fewer LOD levels; if it hiccups identically, it is not, and the search moves.

---

## 2026-09-05 — the ground ran 25 m past the edge of the map, and only the road stopped

**Driver, with a screenshot: *"on some seeds it works well but others - the terrain takes over after
the driving path ends and envelops the transition pad - causing a blockage of the path ... the most
concrete solution in my opinion is making the driving path always generate from the edge of the map
and end on the edge of the map exactly - no less"*.** Grep words: *terrain envelops the pad*, *bank
over the tunnel mouth*, *road stops short of the edge*, *blockage at the stage portal*.

**The driver's fix was already implemented, and measuring said so: the road ends 1.0-1.6 m PAST the
area box on 12/12 seeds.** It was never stopping short. **The map was carrying on without it.**

**`stage_chunks._in_area()` builds any chunk that OVERLAPS the area, and chunks are ~45 m square on
a lattice anchored at the WORLD origin, not at the area.** So the built ground runs out to the
enclosing chunk lines - past `area_size`, by a different amount on each side, and by a different
amount for every seed depending on where the road happens to leave. **Measured: the ground carried on
25 m past the road's end.** That ring is *uncarved* hillside, because the road corridor had already
finished, and the transition pad had been told the map ended at the nominal box - so the pad went
flat 25 m early and 25 m of raw terrain stood over it and walled off the road. Exactly the
screenshot.

**Measured on the stage side, 12 seeds, raycasting the built ground with D4's streamer primed:**

| | before | after |
|---|---|---|
| worst step on the driving surface | **6.99 m** | **0.30 m** |
| seeds failing | **9 / 12** | **0 / 12** |
| road's end, relative to the ground's real edge | **25 m short** | 1.5 m past it |
| holes on the driving line | 0 | 0 |

The 0.30 m residual is the road's own **berm** (`berm_height` 0.28 m) on the shoulder at lat +8, not
the join - the junction is now smoother than the road's own designed features.

**`StageDef.ground_bounds()` is the single authority for where the map ends**, and `chunk_cells`
moved onto the def with it, because it is not only a streaming detail - together with `cell` it is
what *decides* the ground's extent. Three consumers now ask it instead of each assuming
`origin +- area_size/2`: `stage_gen._extend_ends()` (so the run-up and runoff reach the ground's real
edge), `area_manager` (so the pad's boundary is where the ground actually stops), and
`stage_area.in_area()` - that last one a bug in its own right, since the ground map was falling
through to the LEGACY map's answers for the 25 m ring of real, drivable stage ground outside the
nominal box.

**§1.1 re-proved, not assumed:** `probe_ground_lattice.gd` over the calibration bed is **bit-identical
before and after** - 6612 samples, same SHA-256. The stage's new bounds reach z -5040..-990 and
x -2025..+2025, still clear of the legacy map (+-360 m) and the drag strip (x 285..4285, z ~0).

**Why the previous day's fix did not catch this:** that probe raycast the CALIBRATION portal only and
reasoned about the stage side analytically - and the analytic view asked `stage_area.height_at()`,
which is a function of position and answers everywhere, including 25 m outside the map where no
ground is built. **A height function cannot tell you where the ground ENDS.** Only a ray into the
built world can, which is why this probe parks the car at the mouth, waits 150 ticks for the streamer
to build, and then measures.

**To rebuild the check:** a Node3D wired at the end of `world.gd` `_ready()` behind an env var;
per seed, `stage_area._regenerate([...])`, park the car at `centreline.point_at(30.0)`, wait 150
physics ticks, then `intersect_ray` top-down through the stack (car's RID excluded) along the
portal's axis at lat -16/-8/0/+8/+16, 0.5 m steps. Report the signed distance of `point_at(0)` and
`point_at(length)` inside `def.ground_bounds()`, the worst step, and holes. Thresholds that fail
before they pass: step > 0.35 m, any hole, either road end more than 0.5 m inside the bounds.

---

## 2026-09-04 — the calibration map and the transition pad met in a two-metre step

**Driver: *"there is an issue between the calibration pad and the transition pad that they dont
align"*.** Symptom while driving: heading out of the calibration map toward the tunnel, the ground
rises, ends, and **drops away to the pad in one step**; coming the other way it is a wall across the
entry. Grep words: *cliff at the map edge*, *step onto the transition pad*, *wall blocking the
tunnel*, *pad below the ground*.

**Measured before touching anything, by raycasting the whole surface stack at 0.5 m along the
driving line on ten seeds: a 1.79-1.94 m step, on 10/10 seeds**, with terrain standing up to
**2.95 m** above the pad at its shoulder.

**Cause: the pad blended over a fixed window in its own axis, and the map edge does not run that
way.** The pad is 44-52 m wide and points wherever the stage road points, so a straight boundary
crosses it at an ANGLE - measured, the edge entered the pad at u=39.5 on one shoulder and left it at
u=66.5 on the other, a **27 m diagonal**. A constant-u blend therefore held the pad flat across
several metres of living ground on one side and floated it over a hollow on the other. Two smaller
faults compounded it: the mouth was anchored `half - 6.0` from the edge, i.e. **6-8 m inside the map**
at a point the pad then had to drive over; and `_build_portals()` appended the tunnel to
`ground_map.areas` even though `build()` already did, so startup registered it twice and every seed
change added another - **measured climbing 4, 5, 6 ... 13 layers over ten seed changes.**

**The first fix was not enough, and that is the useful part.** Driving the blend from distance inside
the boundary put the crossing in exactly the right place - and moved the worst step to the shoulder
and made it **2.29 m**. The mismatch is ACROSS the pad, not along it: a pad that is flat at the edge
cannot meet a hillside that is not, and the terrain at the map edge varies by over two metres across
the pad's width.

**What it is now:** the pad lives **entirely off the map** - the driver's own first sentence for it,
*"the transition pad would start at the very edge and continue to it"*. At the boundary it takes the
**terrain's own profile, sampled per column**, so it is flush at any crossing angle; it then morphs
over the 60 m gap into the flat plane the tube needs. The driving line costs nothing for this,
because the mouth height IS the ground height at the boundary on the centreline - down the middle the
pad is flat from mouth to edge and only the shoulders rise and fall, which is what a road cutting
does. The last row of the mesh tucks 0.30 m under the map so the two surfaces can neither gap nor
fight for depth, and the row before it sits **exactly on the boundary** - without that vertex the pad
interpolated between "flush" and "0.30 m under" across the join and arrived 0.10 m low, which was the
last 0.12-0.15 m of the original 1.9 m step. A join is a place, so it gets a vertex.

Retired with it: `pad_into_map_m` (the pad reaches 0 m onto the map, so the driver's "at max 20 m"
cap has nothing to enforce), `pad_core_w`, `pad_grade`, `pad_apron_max`, `pad_target_y/u` - the last
four already dead. `in_area()` now asks the same boundary question the mesh was built from instead of
approximating the footprint with a rectangle, which had been claiming asphalt grip over 27 m of the
calibration map on one shoulder and 13 m on the other.

**Measured after, same check, same ten seeds:**

| | before | after |
|---|---|---|
| worst step on the driving surface | **1.94 m** | **0.06 m** |
| terrain standing above the pad | **2.95 m** | 0.29 m (the designed 0.30 m tuck) |
| ride-height swing crossing the join, vs open ground | **+1.06 to +1.91 m** | **+0.12 to +0.15 m** |
| holes in the pad off-map | - | 0 |
| ground-map layers after 10 seed changes | **13** | **2** |
| pad -> tube floor join | 0.000 m | 0.002 m |

**Five views, and three of them lied first - the recurring hazard in this project.** (1) the raycast
stack, (2) `stage._height` as a second opinion on it, (3) the step between 0.5 m samples, (4) four
lateral offsets, (5) a real RigidBody3D coasted across the seam - the only view that would catch a
CollisionShape3D that failed to register, which has happened here. The lies: a top-down ray at the
mouth hits the tunnel CROWN and read as a 7.90 m step; "terrain above pad" compared the hill to a
constant `pad_y` and stayed at 2.29 m after the fix removed the wall entirely; the parked car from
the previous seed's drive was raycast as an 0.87 m step in the middle of the surface; and the drive
view first reported "0.90 m above the surface" on all ten seeds - the chassis ride height, a number
with no seed in it at all, which is the tell. **A reading identical across every seed is measuring
something that does not vary.**

**The drive view was validated by reverting the fix and re-running it** (+1.06 to +1.91 m excess vs
+0.12 to +0.15 m), and its one outlier - a single seed at +0.20 - was pinned on the **run order, not
the seed**, by reversing the seed list: 20260828 read +0.20 first and +0.14 last, 31337 the reverse.
It is the car's first launch from a cold respawn.

**To rebuild the check** (it was removed per the house rule, and this is the third junction probe
deleted in a row): a Node3D wired at the end of `world.gd` `_ready()` behind an env var, driving
`stage_area._regenerate([seed, sin, elev, ds])` so the real `regenerated` handler fires; then
`intersect_ray` top-down through the stack with the car's RID excluded, from `+600` to `-600`, at
0.5 m over u in [90, 1.5] at lat -24/-12/0/+12/+24. Thresholds that fail before they pass: step
> 0.30 m, terrain-above-pad > 0.45 m, any hole, drive excess > 0.15 m.

---

## 2026-09-02 (later) — the tunnel never moved when the seed did

**Driver: *"once again the path is not going to the edge of the map on all seeds ... the mouth and
the transition pad both are on the wrong height on some of the seeds - why on some seeds it lines up
perfectly ... and on others its messed up"*, with the suggestion that the tunnel height be tied to
the seed.**

**The suggestion was already the design; the bug was that it was only applied ONCE.** Every portal is
placed FROM the road - its position is the road's end at the map edge, its height is the road's
height there - but `world.gd`'s `regenerated` handler re-pointed the centrelines, the timing, the
pace notes and the car's spawn, and left the portals alone. So the tunnel kept the geometry of
whichever seed happened to be live at startup and was wrong on every other one. `AreaManager` gained
a `rebuild()`, called from that handler.

**Measured, by disabling the fix and re-running the same check:**

| | with the fix | without it |
|---|---|---|
| seeds failing | **0 of 10** | **9 of 10** |
| worst mouth height error | 0.00 m | **11.96 m** |
| worst mouth offset from the road line | 0.01 m | 3.00 m |

The single seed that passes without the fix is 20260828 - the one the session starts on. That is
exactly "lines up perfectly on some and is messed up on others", and it is why it looked
seed-dependent when it was really regeneration-dependent.

**WHY FOUR ROUNDS OF PROBES MISSED IT, which is the part worth keeping.** Every earlier check built a
fresh `StageGen` from a duplicated `StageDef` and measured THAT - the generator, in isolation. Not
one of them touched the portals that actually exist in the running game. So they all reported the
road reaching the boundary on 18 of 18 seeds, which was true, while the thing the driver was looking
at had never been regenerated at all. **A check that constructs its own copy of the subject is not
testing the system; it is testing the constructor.** The check now drives the real path -
`area._regenerate(...)` exactly as the Tab panel does, letting the real handler run - and then
measures the live portals.

**And it was verified to FAIL before it was trusted to pass.** Disabling the fix and confirming 9 of
10 seeds break is what makes the green result mean anything; a check written against already-working
code proves only that it compiles.

---

## 2026-09-02 — "the [tab] tuning panel has a weird stutter/jumping when hovering with the mouse"

**It was the help banner resizing under the cursor, and it flipped EVERY FRAME.** Reported as a
stutter in the panel, so worth naming precisely: the panel does not stutter when you drive, only
when the mouse is over it, and the picture jumps rather than the car.

The banner that explains whatever you are pointing at sits ABOVE the list, so its height is the
list's origin. It was reserved at a hand-set 76 px — which is only "fixed" for the explanations
that happen to fit in 76 px. Measured at the banner's real width of 345 px: most texts wrap to
76 px or less, but `tyre_audio_surface` needs 117 and `stage_chunk_budget_ms` needs **197**.

That makes a two-state loop, and the probe caught it flipping on every single frame with the mouse
held still:

| | banner height | row under the cursor |
|---|---|---|
| long explanation shown | 197 px | y = 801 |
| short explanation shown | 97 px | y = 701 |

Hover a row with a long explanation → the banner grows → **every row below slides down 100–121 px**
→ the row you were pointing at leaves the cursor → its `mouse_exited` clears the banner → the banner
shrinks → the row comes back under the cursor → `mouse_entered` → repeat. A 1 px jiggle, which is
all a hand resting on a mouse produces, was enough to sustain it indefinitely.

**Fixed by DERIVING the reserved height** from the longest explanation in `HELP`, measured at the
width the banner actually has, instead of hand-setting it (`tuning_panel.gd _fit_banner`, recomputed
only when the width changes). Nothing a text can do moves anything now. Writing a longer HELP line
re-reserves by itself, so the fix cannot rot the way the 76 did.

**One measurement worth keeping, because it nearly left the bug half-fixed.** The first version
derived the height from font metrics — `Font.get_multiline_string_size()` — and came out **27 px
short on exactly one text** (170 vs 197): that call returns `lines x font_height` and ignores the
theme's `line_spacing` of 3 px, so at 10 lines it is 30 px light. The sweep caught it as
"103 texts at 170 px, one at 197" — one explanation still able to shove the whole list. The
derivation now asks the **Label itself** (`get_minimum_size()` with the floor released, then
restored), which wraps and spaces text with the same code that draws it and so cannot disagree with
itself. Verified exact against all 102 texts: worst under-estimate 0.0 px.

**After: all 104 texts (102 help lines, the idle text, and the default) produce ONE banner height of
197 px and ONE first-row position. The 1 px jiggle holds one slider position, one banner height and
one help text over 20 samples.** Before: four distinct heights and rows oscillating every frame.

**Also checked and EXONERATED, so it is not re-suspected:** `_process` re-syncs all ~76 widgets from
the vehicle every frame, which is exactly the shape of thing that jitters. Over 120 idle frames no
widget changed on its own, and every vehicle value sits on its slider's step grid, so the panel is
not snapping values behind your back either.

**Cost of the fix, which you will see immediately:** the banner is now permanently 197 px instead of
76 — about 120 px of the panel reserved even when nothing is hovered. That height is set by a single
outlier: `stage_chunk_budget_ms` is 565 characters and the next longest is 299. Shortening that one
line would take the reserve to ~117 px on its own.

---

## 2026-08-31 (D4 drive verdict) — the fixes hold; the hiccups do not

**D4's reported defects are all confirmed FIXED by the driver:**
- *"shakedown - ghost is working and changing seeds"* — the road-fingerprint ghost cache holds.
- *"resets restores the seed"* — the seed slider could not express its own default before; Reset now
  brings the original stage back, which is what the panel had always promised.
- *"finish line is okay"* — the FINISH call is on the gate, not 80 m past it in the runoff.
- *"stair-stepping are improved by much and rendering looks better now"* — the per-pixel edge
  distance field. The remaining berm scalloping is on the after-arc list, named as geometry.

**STILL OPEN, and it is the one that matters:** *"stage streaming budget sometimes has stutters but
i didnt catch any fps drops ... the feel is that the game has hiccups sometimes."*

This is a fair hit on the previous entry. D4 measured the spikes (worst physics frame 23.73 ms
against an 8.333 ms tick, 359 of 33109 frames over budget) and then **explained them away** on the
grounds that the legacy rally loop measures worse (62.10 ms, 2.0%). That comparison is true and it
is not the point: the driver feels hiccups on the stage, so the spikes are a defect regardless of
what another map does. "Not a regression" is not the same as "fine".

Note the shape of the report — **hiccups WITHOUT fps drops**. That points at the PHYSICS step
rather than the renderer: a 23 ms physics frame at 120 Hz makes the simulation fall behind and catch
up across several steps, which reads as a judder in the car rather than a stutter in the picture.

**INVESTIGATED, and the streaming budget is EXONERATED by A/B.** The same driven 60 s of stage, at
three budgets a factor of twelve apart:

| streaming budget | ticks over 12 ms | mean tick |
|---|---|---|
| 0.25 ms/tick | 19.94% | 8.33 ms |
| 1.00 ms/tick | 19.18% | 8.33 ms |
| 3.00 ms/tick | 19.41% | 8.33 ms |

Unchanged. And the mean tick is **exactly 8.33 ms** - the simulation keeps real time. The
distribution is bimodal (79% at or under 9 ms, 19% between 12 and 20 ms), which is **120 Hz physics
beating against the 144 fps render cap**: one render frame is 6.94 ms and two are 13.9 ms, and they
average to 8.33. That is scheduling cadence, not work, and no amount of streaming budget moves it.

**A measurement lesson, since it wasted a run.** The first attribution pass reported "74% of frames
over budget" with twelve identical worst frames of 38.26 ms at the identical position. That is
`Performance.TIME_PHYSICS_PROCESS` being updated once per RENDER frame, so every physics step inside
one frame reads the same number. It is the right monitor for render-frame cost and the wrong one for
per-tick cost; wall time between consecutive ticks, from a node that runs first in the tree, is the
one that answers "is the simulation keeping up".

**What is left, and it is a hypothesis rather than a finding: chunk MESH CREATION.** Measured
**30.6 new ArrayMeshes per second** while driving. Each one must be uploaded to the GPU on its first
draw, which is invisible both to physics timing and to average fps - the exact shape of "hiccups but
i didnt catch any fps drops". **This cannot be confirmed headless**, because headless has no GPU.

Retired chunks are now CACHED rather than destroyed (bounded LRU, hidden MeshInstance3D, collider
freed since a shape is cheap to rebuild). That took creation to 26.6/s - only 13%, and the reason is
worth recording: most creations are not re-entries but the **LOD ladder**, each chunk being rebuilt
as it steps 4 -> 2 -> 1 on approach, so it is never the same chunk twice at the same detail. The
cache pays off on ground you RE-DRIVE, which is what makes it a test rather than just an
optimisation: **drive a stretch, turn round, drive it again.** If the second pass is smooth, the
hiccup is chunk creation and the fix is fewer LOD levels; if it hiccups identically, it is not, and
the search moves elsewhere. Deliberately not guessing further without that answer.

**New for the after-arc list, from the same drive:** *"when doing jumps the engine takes too much
damage - we need to rework the model"*. The damage model is one scalar driven by a horizontal
deceleration spike, so it cannot tell a landing from a head-on impact. That is a per-component
damage model, not a bigger threshold — see `docs/ROADMAP.md`.

---

## 2026-09-01 (later) — six tunnel defects from the drive, and the one that mattered was mine to begin with

**"when coming back from the shakedown the car just teleports below the tunnel and drops to the
void"** — and it was a leftover, not a new bug. The swap carried a height correction
(`pad_y[to] - pad_y[from]`) that belonged to the version whose tubes FOLLOWED the terrain and so had
different floor heights at the gate. After the rebuild both tubes are flat and each frame origin IS
its own floor, so the car's local y is already measured from the floor it stands on: the correction
became a DOUBLE correction and put the car **1.72 m below the calibration tunnel's floor** on the
way back. Removed. Four crossings measured, both directions, arriving at **+0.61 m every time**.

**That also explains "the tunnel only works once per side."** There was no third crossing because
the second dropped you through the world. The re-arm rule was innocent.

**"the R spawn doesn't change when passing it"** — true, and now wired: `area_changed` re-points
`car.spawn_transform` at the area you are actually in.

**"the graded pad is blocking the asphalt circuit ... should be 20-60 m, not 200m which clip into a
big section of track"** — the apron was derived from the drop it had to cover with a 200 m ceiling,
which on the calibration side reached back over the ring. The calibration pad is now 20 m with the
apron capped at 25 m; photographed from above, it sits clear of the ring with room to spare. The
stage pad keeps its longer, derived length because it has a job: bridging the area edge to the
run-up.

**"the graded pad/environment clip the returning tunnel at 100m"** — the mouth was placed at a fixed
RADIUS from the map centre, but the calibration map is a SQUARE and `road_dir` is whatever heading
the stage happens to start on. On a diagonal that left the mouth well inside the map and the tube ran
~100 m through terrain before clearing it. The mouth is now walked out to the square's actual
boundary: measured at (354, 199) against a 360 m half-extent, so the tunnel leaves the map at once
whatever direction it points.

**"i don't like the teleporting jump/fall - i want the transition to feel seamless"** — the FALL was
the double correction above and is gone. What remains is an instantaneous change of position, which
is what a portal is; it is already a pure translation with the camera carried, so there is nothing
left to smooth without changing the approach entirely. That judgement is the driver's.

---

## 2026-09-02 (later) — the approach climbs out of its cutting, so the portal is at ground level

**Driver, with two screenshots: a step at the pad/stage join *"that makes a cover blocking the entry
to the shakedown from the transition pad"*, and a seed where *"the height of the tunnel is not even
close to the map - so its completely under it and the transition pad doesn't (and can't) create the
ramp to enter"*.** Plus the instruction: *"make the start-up path go right to the very very end of
the map"*.

**Measuring found the cause, and it was not a step at all - it was a TRENCH.** The generated road's
ends sit in a deep cutting, on nearly every seed:

| seed | road y | natural ground | cut |
|---|---|---|---|
| 20260828 | -6.77 | -0.80 | **-5.96 m** |
| 20268545 | +0.89 | +8.08 | **-7.19 m** |
| 20276262 | -3.90 | +2.27 | **-6.17 m** |
| 20283979 | -2.52 | +2.17 | **-4.69 m** |

The height model was self-consistent - pad and road agreed to the centimetre - which is why nothing
in the numbers looked wrong. But putting the mouth at the road's height then put it at the bottom of
a 6 m trench, with the surrounding land standing over it. That is the "completely under the map",
and the walls of the cutting are the "cover blocking the entry".

**The fix: the approach CLIMBS TO DAYLIGHT.** Holding the run-up dead level was right when it was
45 m of launch pad and wrong once it was stretched to the map edge. It now ramps from the start
gate's elevation to the NATURAL GROUND it meets at the boundary, grade-limited to `max_grade` so it
stays a road - which is exactly what a real road does where it leaves a cutting for a portal. Over a
70 m approach at 12% that lifts ~8 m, which covers every cutting the generator actually produces.

**Measured after, across five seeds: cut/fill at the road end is 0.00 m on all of them** - the road
meets natural ground exactly - and the mouth moved from -6.77 to -1.56, i.e. from the trench floor
to the surface. The road now also runs 1.3-1.9 m PAST the boundary rather than stopping short of it,
which is the driver's "very very end of the map".

**Photographed from the driver's seat:** the run-up runs level to a portal standing at ground level,
with no trench, no wall and nothing to climb.

**Worth keeping as the general shape of this whole tunnel saga:** four times now the numbers have
agreed with each other while the world was wrong, because the model was self-consistent and simply
described something nobody wanted. A cutting is a perfectly good road feature; it is only a bug when
you try to put a door at the bottom of it.

---

## 2026-09-02 — the tunnel, redesigned from an interview: the mouth is off-map AND at the road's height

**The previous attempt did not work, and the driver was asked what they actually wanted rather than
being handed another guess.** The answers changed the design, and one of them is the whole thing:

> *"make the mouth of the tunnel off map but make it always at the hight of the start-up path's
> hight, that way the transition pad only bridges the distance and not the hight"*

**Those two properties together are the design.** OFF-MAP means no terrain can ever bury the mouth -
the failure that recurred on every seed whose ground rose near the boundary, because a flat pad can
fill a hollow but cannot cut a hill. AT THE APPROACH'S OWN HEIGHT means the pad is LEVEL, so there
is nothing to climb - which removes the steepness problem instead of grading it. Chasing either one
alone is what the last three attempts did.

**Also reported, and fixed:**
- *"when spawning i spawned inside the transition pad and couldnt get out"* - a real trap. Extending
  the run-up to the map edge had put s = 0 at the boundary, where the pad now sits, and the spawn
  was at s = 0. It now measures back 45 m from the START GATE, which keeps the launch exactly as it
  always was however long the approach becomes. Verified: spawn at s = 72 m against a gate at 117 m,
  and not inside any pad.
- *"sometimes the transition pad being to steep to climb"* - gone by construction. Measured worst
  grade along the pad: **0.7% on both stage portals**, 9.2% on the calibration one where it blends
  into open terrain.
- *"make the transition pad grip like asphalt"* - the pad was not in `in_area()`, so it graded and
  drove as open ground. It is now, and `surface_at()` speaks for it: reads as tarmac.

**Geometry, to the driver's caps:** mouth `portal_offmap_m` = 60 m beyond the boundary; pad 80 m
total - 60 m off the map, **20 m onto it** (their stated maximum), inside the 100 m ceiling. All
three mouths verified OFF their own map.

**Deferred by the driver's own call:** carving the terrain so the portal bores into a hillside is
the end state they want (*"the optimal solution but the hardest"*), and it is on the after-arc list
rather than smuggled in here.

---

## 2026-09-01 (final) — the run-up now reaches the map edge, so the tunnel meets a ROAD

**Driver, with a screenshot of a seed I had not tried: *"the tunnel here is almost completely
covered by the surrounding terrain ... this is the exact problem i wanted to avoid."*** Three
options were offered, and the third is the one taken because it fixes the cause rather than the
symptom: *"make it so the start run-up path extends to the end of the map and widens - that way it
almost completely negates the need for the transition pad, and the transition pad only gives a
bridge between the start-up path and the tunnel."*

**Why that is the right one.** A flat pad can FILL a hollow but it cannot CUT a hill - the terrain
mesh is still there and pokes straight through it - so on any seed whose ground rose between the
road and the boundary, the mouth ended up behind a rise with no way to reach it. But the stage area
already cuts and fills terrain around its own road corridor; that is what `sample_at`'s corridor
blend does. **Carry the ROAD to the edge and the cutting comes for free.**

`StageGen._add_runup_runoff` now solves the distance from the spine's ends to the area boundary and
extends the run-up and runoff to reach it, instead of using a fixed 45 m / 80 m. **The spine is
untouched, so the TIMED stage is identical** - only the approach lengthens. The approach also FLARES
to `approach_flare_m` wider by the time it reaches the edge, because a portal wants a funnel and not
a slot.

**Measured across six spread seeds** (not consecutive - nearby seeds are similar):

| | before | after |
|---|---|---|
| road start from the map edge | ~70 m | **1-2 m** |
| road finish from the map edge | ~34 m | **1-2 m** |
| approach width at the edge | 7.5 m | **25.5 m** |
| timed length | 4800 m | **4800 m** (unchanged) |

And the tunnel now meets it: both stage portals sit **0 m from the road end**, with the pad down to a
50 m bridge from the 245 m and 305 m of road it used to lie across. Photographed from above: the
widened run-up cuts through the hillside to the boundary, the pad bridges the last few metres, and
the tube leaves into empty space beyond the map.

**The general lesson, and it is the driver's:** a connector should attach to the ROAD NETWORK, not
to the terrain. Every tunnel bug in this phase - buried in a hillside, an 8.15 m ledge, a 12 m
embankment, a pad lying across 300 m of stage - came from asking a piece of flat geometry to
negotiate ground it had no authority over. The road already has that authority.

---

## 2026-09-01 (last) — "100+ meters of the tunnel just on the middle of the shakedown tracks"

**It was not the tunnel, it was the PADS**, and measuring said so immediately: the tubes cross the
road nowhere at all. Walking the centreline against each portal's footprint:

| pad | road it covered | now |
|---|---|---|
| stage START | **245 m**, s=0..240 - the whole run-up AND the first 200 m of TIMED stage | 35 m, s=0..30 |
| stage FINISH | **305 m**, s=4625..4925 | 35 m, s=4895..4925 |

Both are now confined to the run-up (45 m) and the runoff (80 m), so no part of the timed stage is
touched. Three causes, all mine:

1. **The aprons were capped at 200 m.** That cap belongs to the calibration side, where the pad has a
   hillside to grade out into; on the stage it laid a flat rectangle back along the road. Capped at
   20 m for both stage portals, which is enough because the pad already RAMPS to the road's own
   height (`pad_target_y`) and is therefore level with it by the time the apron starts.
2. **The pads were 70 m wide.** 44 m on the stage side.
3. **The FINISH mouth was 34 m INSIDE the box**, on the road end, breaking the driver's own rule
   that tunnels start at the edge of the map. It now walks on past the end of the road in the
   direction you were already travelling until it leaves the box - the same construction the start
   portal uses - so only the pad between the road and the edge is affected.

**A probe lied again, in the now-familiar way.** After the fix the overlap still read 245 m and
305 m, because the probe tested a hardcoded 300 x 70 m footprint rather than each portal's actual
pad. The portal record now carries its real `pad_reach` and `pad_half_w`, measured at build time, so
nothing downstream has to guess. That is the third time this session a probe has measured something
adjacent to the claim and been believed; the pattern is always the same - it asserts a stand-in for
the thing, and the stand-in stays true after the thing has changed.

---

## 2026-09-01 (later still) — I re-introduced the void drop, and the git history is what caught it

**The driver rewound the conversation past the void-drop fix and asked whether it still existed.**
It did - as commit `cd07f82`, sitting directly beneath the portal-graph work. But checking turned up
something worse than a lost conversation: **the fix was no longer in the code.**

Rewriting `_swap()` wholesale for the portal graph, I rebuilt it from an older copy rather than
editing the current one, and restored the line `cd07f82` had deliberately deleted:

    dst.origin.y += float(_portals[to]["pad_y"]) - float(_portals[from]["pad_y"])

Each tube is flat and its frame origin IS its floor, so the car's local y is already measured from
the floor it is standing on. That correction dated from the version whose tubes FOLLOWED the
terrain; kept after the rebuild it double-corrects, and coming back from the stage put the car
1.72 m below the calibration floor - "teleports below the tunnel and drops to the void". Restored,
with a note in the code saying how it came back, because it can come back the same way again.

**A second regression from the same rewrite:** the calibration mouth went back to a fixed radius
(`road_dir * (size/2 - 20)`) instead of walking out to the square's boundary. The map is a SQUARE
and `road_dir` is whatever heading the stage starts on, so on a diagonal a fixed radius leaves the
mouth well inside the map - the tube then runs ~100 m through terrain before clearing it, which was
the reported "environment clips the returning tunnel at 100m". Restored, along with the short 20 m
pad and 25 m apron cap that stop the apron reaching back over the asphalt ring.

**Verified after restoring, four crossings covering every portal and both directions: 0.61 m above
the tunnel floor every time**, and the calibration mouth is on the map edge at (354, 199).

**The lesson is about method, not about tunnels.** A wholesale rewrite of a function silently
discards every fix made to it since the copy you are working from. Both regressions were mine, both
were invisible to `./check.sh`, and neither would have been found by testing the feature I was
actually building - the portal graph worked perfectly while the car dropped through the world on the
way back. When rewriting a function that has been debugged, diff the result against what it replaced
before committing.

---

## 2026-09-01 (later) — three portals, a directed graph, and a transition you cannot see

**Driver, after the rebuild: *"other then that it works great"*, with three asks. All three done.**

**1. "the tunnel should always work - regardless of were i started from."** It did not, and the
reason was a stored belief. The manager tracked which area it THOUGHT the car was in and tested that
tunnel's tube - a belief only ever updated by a tunnel transition. So arriving on SHAKEDOWN with
`[B]` left it testing the CALIBRATION tube while the car sat in the stage one, and the stage tunnel
simply did nothing. It now asks **which tube the car is actually inside** and sends it wherever that
tube points. `[B]`, a tunnel, a respawn or anything added later all behave alike, because none of
them are consulted. Verified: `[B]` to SHAKEDOWN, then straight through the stage tunnel, arrives on
the calibration map.

**2. A third portal at the end of SHAKEDOWN.** Portals are now a DIRECTED GRAPH rather than a
two-state toggle:

| portal | at | goes to |
|---|---|---|
| 0 CALIBRATION | map edge (296, 167) | 1 stage start |
| 1 STAGE START | area edge (-1998, -4233) | 0 calibration |
| 2 STAGE FINISH | road end (-1966, -1784) | 1 stage start |

The driver was unsure whether the finish tunnel should return to the stage start or to the
calibration map. **It returns to the stage start**, because a rally stage is a thing you re-run and
the calibration map is still one tunnel away from where that puts you - whereas sending it to
calibration would make re-running the stage the long way round. It is one number to flip, which is
the point of making destinations data. The finish mouth sits at the very END of the road, past the
finish line and the runoff, carrying on in the direction you were already travelling, so you drive
into it rather than turning into it.

**3. "can we make the lights sync? so the transition is truly seamless and indistinguishable."**
Two parts, and the second is the more general fix:
- **Lamps are now anchored on the GATE, not the mouth.** Both tubes are entered from their mouths
  but travelled through in OPPOSITE senses, so mouth-anchored lighting put the next lamp 24 m ahead
  on one side of the transition and 36 m ahead on the other - a visible jump in rhythm at exactly
  the moment of the swap. Measured after: every tunnel's lamps sit at **340 / 400 / 460 m** about
  the gate, identical, so the rhythm carries through unbroken.
- **The camera is carried through the SAME RIGID MOTION as the car**, rather than just its position
  delta. Preserving their relative pose makes the view continuous, and it is what frees a portal to
  point wherever its road wants - without it, only pairs whose directions happen to agree could be
  seamless, and the finish tunnel has to leave along the road's finishing heading. Measured across
  all three transitions: the camera moves **0.0012-0.0041 m and 0.0000-0.0396 deg** relative to the
  car. The residual is the chase camera's own lerp inside the frame.

**A gotcha that cost a run, and it is already in CLAUDE.md:** `:=` cannot infer from a call on an
untyped variable, and `./check.sh` cannot catch it in a probe, because the gate only verifies
scripts the running game actually LOADS and an env-gated probe is not one of them. Check a
not-yet-wired script directly with `--check-only --script`.

---

## 2026-09-01 — the tunnel, rebuilt to the driver's design: a pad at the map edge and a tunnel that owes the terrain nothing

**Drive report:** *"teleport is way too obvious and makes the camera move - tunnel is too short - i
think it should be at least 800m each side and 300 meters should be reserved just for the
straightening ... handle the tunnel transition and connection like the drag strip - make the ground
flatten around the area of connection and make it more gradual - make the tunnel only start at the
edges of the maps and make them independent of the curve that way - so only the transition pad gets
affected."*

**This design is better than what it replaced, and it made the code SIMPLER.** Because a transition
pad guarantees a known flat height at the mouth, the tunnel no longer has to chase the ground: it is
straight and flat, **four boxes instead of 22 rotated segments**, and it runs outward from the map
edge into empty space where there is no terrain to argue with. Every previous tunnel bug - buried in
a hillside, an 8.15 m ledge, colliders lost to an intermediate node - came from trying to make a
tube follow terrain. It should never have had to.

**THE TELEPORT NO LONGER MOVES THE CAMERA, and the fix is geometric rather than cosmetic.** The
calibration tunnel is now aligned so its INWARD direction equals the stage tunnel's OUTWARD
direction, which makes the handoff a **pure translation**: measured **heading change 0.000 deg**, so
the car's world orientation is identical either side and a chase camera has nothing to swing around.
The camera is also carried by the same delta, because `chase_camera.gd` lerps its position at
`smooth = 6.0` and was otherwise sailing three kilometres across the world after every transition.

**Sizes are the driver's:** 800 m each side, gate at 400 m, and the first 300 m reserved for
straightening - the gate is never inside it.

**The pad took three measured corrections, each one visible only because it was measured:**
1. Sizing it from the highest ground within 200 m made it a **12 m embankment**. A connection pad is
   a junction, not a runway - `pad_len` is 60 m.
2. Taking the maximum across its full 70 m WIDTH let the valley walls set the height where the stage
   road sits in a cut. The flat core is now only as wide as the road needs (`pad_core_w`), and the
   pad blends up or down to natural ground outside it - which is what a cutting looks like.
3. Holding the core flat left a shelf over the hollow between the area edge and the run-up, so the
   core now RAMPS to a target height where the tunnel has to meet a road at a known level.

**The stage mouth moved to the AREA EDGE** (-1998, -4233) rather than sitting on the start line.
On the start line the pad - which must grade out into terrain - sat on the road and raised the first
100 m of an already drive-verified stage. At the edge it bridges the gap to the run-up instead, and
nothing of the stage proper is touched. Measured approach, by raycast onto the surface a car
actually rests on: calibration 0.55 m of fill at the mouth, max grade 11.2%, natural ground by 100 m;
stage 2.62 m ramping down through -0.43, -2.69, -4.96 to meet the road at -6.72, max grade 8.8%.

**PHOTOGRAPHED, and the pictures found two things no number did:**
- **The pad rendered nearly BLACK.** Its mesh had no normals - `ARRAY_NORMAL` was never set - so it
  was unlit. Central differences across the grid, as the chunk builder does.
- **The tunnel was pitch dark inside**: 800 m of unlit tube with a pinhole of daylight 400 m away.
  That is a cave, not a road. Emissive ceiling panels plus omnis every 60 m (shadows off - thirteen
  shadow-casting omnis per tunnel is not free).
Also caught: the pad mesh ran 40 m INTO the tube and laid a second, lighter surface over the tunnel
floor, photographed as a bright wedge on a dark roadway. It now starts just under the mouth.

**A harness note that cost a run.** The first approach probe printed `pad_y` - a constant - and so
could not see the ramp it was meant to be checking; and the first camera was placed at pad height
plus 2.2 m, which put it 1.1 m UNDERGROUND and returned a dark picture of the underside of a hill.
Raycast the surface a car would rest on, and put cameras above the ground at their own position.

---

## 2026-08-31 (later) — "tried entering the tunnel but the ledge is too high". It was 8.15 m

**Symptom in driving words: you cannot get into the tunnel — there is a step at the mouth.**
Measured before touching anything, by walking the approach profile out from each portal:

| portal | ground at the mouth | tunnel floor | step |
|---|---|---|---|
| calibration | 0.85 m | 1.45 m | 0.60 m |
| **stage** | **-6.77 m** | **1.39 m** | **8.15 m** |

**The cause is a design error, not a tuning one.** The tube was a FLAT horizontal box, raised to
clear the highest ground anywhere beneath it. That is fine over level ground and absurd over a
hill: the stage portal bores into rising ground — terrain -6.77 m at the mouth and +1.14 m some
64 m in — so clearing the peak left the mouth **eight metres in the air**. The earlier fix for the
opposite failure (a tube buried in the hillside, wedging the car between floor and terrain) had
simply traded one for the other.

**A tunnel through hilly ground has to be built the way a real one is: along the ground.** The tube
is now 22 segments that FOLLOW the terrain profile, each a slab rotated to the local slope, with the
floor a constant `floor_lift` (0.12 m) above the ground beneath it. Both mouths now sit **0.12 m**
above the ground — a lip, not a ledge — and the approach ramp is gone entirely, because there is no
longer a lift to bridge.

**Two consequences that had to be handled, and one that bit:**
- **Height is now preserved above the FLOOR, not above the mouth.** Each tube sits on its own
  ground, so the floor at the transition plane is +7.34 m relative to the mouth in the stage tube
  and -0.68 m in the calibration one. Carrying the car's raw local y across would drop it through
  the floor at one end and strand it in mid-air at the other.
- **THE SEGMENT REFACTOR SILENTLY DELETED EVERY COLLIDER IN THE TUNNEL.** Each segment was given its
  own `Node3D` to carry its rotation, and the `CollisionShape3D`s went under that — but Godot only
  registers shapes that are DIRECT children of the `CollisionObject3D`. The car fell straight
  through the floor and was **15.46 m below it** by the time it reached the transition plane, which
  presented as a broken swap because the swap faithfully carried that height across. The swap
  arithmetic was correct the whole time. Shapes are now parented to the body with a full transform.
  After: the car arrives **0.62 m above the destination floor** — a ride height.

**Worth noting how it presented.** Three of this phase's bugs in a row have shown up as a wrong
NUMBER somewhere else: a constant 3.12 m gap that was a swap about the wrong origin, and now a
15.46 m one that was missing collision. In both cases the arithmetic under suspicion was right, and
the fault was a layer down. The trace that settled it printed the intermediate values rather than
the outcome — height above floor before and after — which showed the correction preserving its input
exactly and moved the search upstream in one step.

---

## 2026-08-31 — D5: the two worlds are joined by a tunnel. And four green probes were hiding a car being flung into open air

**PHASE D5 BUILT AND PROBE-VERIFIED — AWAITING DRIVE VERDICT.** `scripts/area_manager.gd` owns which
area the car is in and the tunnel that joins them. Drive into a portal beside the asphalt ring, drive
out of a portal on SHAKEDOWN's start line.

**TWO DESIGN FORKS, BOTH DECIDED BY THE USER, and both worth not re-litigating:**

1. **The calibration bed is NEVER unloaded.** A cold rebuild of it measures **494 ms — 468 ms of
   that in `_build()` alone**, i.e. 95% in the terrain mesh loop, so making it resumable would have
   meant restructuring the build path every baseline in this project rests on. Holding it costs
   ~20 MB. It is now built once and never torn down, which makes §1.1's "the calibration map stays
   untouched" **structural** rather than something a probe must re-prove after every transition.
   The generated stage needs no unload either: D4's streamer already drops its chunks to zero when
   the car is elsewhere (measured: 0 resident after a round trip).
2. **The connector is a TUNNEL used as a PORTAL, not a road.** Measured first: the stage's start
   line is **4149 m** from the calibration map (its finish end 2122 m), because StageGen lays its
   spine from one corner of a 4 km box and the start IS that corner. A continuous road link would
   be as long as the stage itself, and the stage cannot simply be moved closer — its elevation is
   sampled at ABSOLUTE world coordinates, so relocating the area changes the road. A tunnel dissolves
   that: **its two mouths do not have to be geometrically adjacent.**

**THE BUG THAT MATTERS, AND IT PASSED EVERY PROBE.** The swap took its 180 degree yaw about the
tunnel MOUTH. Both tubes are entered from their mouths, so a car crossing 55 m *inside* tube A
mapped to 55 m **OUTSIDE** tube B — the tunnel was flinging the car into open air beyond the far
portal, and it only looked like it worked because the car landed and drove on. All four probes
reported PASS throughout, because none of them could see WHERE the car was: probe 3 only asserted
that *some* ground existed beneath it, and open terrain satisfies that perfectly.

What caught it was refusing a number that made no physical sense — a car resting a **constant**
3.12 m above the floor it should have been on. Two plausible explanations were tested and refuted
first (terrain poking up through the floor; the approach ramp launching the car), and only the third
attempt stopped guessing and printed the car's actual local coordinates: `z = +55` where it should
have read `-55`. The yaw is now taken about the TRANSITION PLANE. Ray gap **3.12 m -> 0.63 m**,
which is a car's ride height on the tunnel floor.

**GREEN PROBES MEAN "NOTHING I THOUGHT TO ASSERT HAS BROKEN", NOT "IT WORKS."** That is the entry
to grep. In this phase THREE defects were cancelling each other into four passes: the swap threw the
car outside the far tube, which happened to satisfy the manager's re-arm rule, which was the only
reason the probe could complete more than one trip — so fixing the swap *broke* the probe, twice.

**Two more real geometry bugs, both found by driving the probe rather than reading the code:**
- **The tube was buried in the hillside.** The first version put the mouth at local terrain height
  and let the tube burrow in, so the car was wedged between the tunnel floor and the terrain
  collider and stopped dead. Neither terrain may be carved to fix it — the calibration bed is
  untouchable and the stage is the road the user has just verified — so the tube is raised to clear
  the highest ground anywhere UNDER it (sampled across its width, not just down its centre line)
  and an approach ramp lifts the road to the mouth.
- **The approach ramp was a staircase.** Twelve stacked boxes; the car hit them at 22 m/s, launched,
  crossed the transition plane ballistic and slammed into walls — and the damage model, quite
  correctly, read the landings as crashes and pegged damage at **1.0**. It is now one rotated slab
  at 12%, the same max grade the stage generator builds roads to.

**Probe results, all four passing over 10 round trips:**
- **1. Calibration bed bit-identical:** lattice `3dea9c62879b62c6…` before and after. Identical.
- **2. Memory across transitions:** **+0 nodes, +0 colliders**, 0 stage chunks resident once the
  streamer settles. (Counting before it settles reads streaming residue as a leak — it is not.)
- **3. Ground present at every emergence:** 0 of 10 emerged over nothing; worst gap 0.641 m.
- **4. State survives the swap:** **0 of 10** swaps altered damage, tyre wear or temperature.
  DECIDED: state is PRESERVED — a tunnel is a road, not a service park. It still drifts while
  DRIVING, which is the tyre model working.

**One small extension to the ground map:** a layer may now name its own surface via `surface_at()`.
That is how the tunnel reads as ASPHALT without grip, audio, dust and roughness each having to learn
what a tunnel is — and it is the same hook D6 wants for mixed surfaces.

---

## 2026-08-30 (D4 drive verdict) — "felt good", and the stair-stepped edges are back. Half of them were never geometry at all

**DRIVE VERDICT on the streamed 4.9 km stage: "i test drove the stage and it felt good".** Three
things reported, all acted on:

**1. "stair stepped edges ... they still occur"**, with the steer that raising resolution may be a
performance problem and *"it will need a creative solution"*. Photographed from directly overhead
before touching anything, and the picture splits the problem in two:

- **HALF OF IT WAS NEVER GEOMETRY — it was the COLOUR.** The grass/road boundary was a per-VERTEX
  colour, so the rasteriser interpolated an already-thresholded value across each triangle and put
  the road edge on the TRIANGULATION. That is a sawtooth whose period is the mesh, and no amount of
  height-field accuracy affects it. Fixed for free: `sample_at` now also returns the **edge distance
  field** (metres outside the carriageway edge, negative on the road), the chunk mesh carries it in
  UV, and a small shader thresholds it PER PIXEL. `d` is near-linear across a quad, so the edge comes
  out as a smooth curve at *the same vertex count*. Confirmed by photograph: the sawtooth is gone.
- **The rest is genuinely geometric, and it is the BERM.** `berm_width` is 1.6 m and the lattice is
  1.41 m, so the berm's Gaussian ridge is about ONE vertex across - it cannot help but scallop, and
  its shadow is the serration still visible along the outside of a corner. This is the part that a
  resolution increase would fix and the part the user was right to flag as expensive: a 2x-denser
  corridor chunk is 4x the vertices, and vertices are 96% of chunk cost. **Not fixed here, and named
  rather than quietly left:** the principled answer is a road-aligned ribbon mesh for the
  carriageway and its shoulders, where the cross-section is resolved ACROSS the road (12-16
  vertices) instead of by a square lattice that happens to pass through it. That is a real piece of
  work and it belongs with D6/D7, which already touch the corridor.

**2. "maybe a lesser LOD for the continuation should be considered so the user wont see the stage
popping in."** View distance was 361 m, derived from a draw-call budget spent on a DISC. It is now a
**driving horizon**: `v_max * 12 s`, i.e. roughly the next twelve seconds of road at the speed the
car can actually reach.

**3. "there is a lot of dead space that is loaded to the sides."** Correct, and it was most of the
budget: beyond the driveable shell the streamer was filling a full disc, beyond which the road only
occupies a thin strip. The far field is now **corridor-only**, marked once at chunk resolution by
walking the centreline, and the freed draw calls are spent on making that band as WIDE as the budget
allows rather than on ground nobody looks at.

**The first attempt at 3 looked worse than the problem, which is why it was photographed twice.**
Reusing the existing corridor mask gave a ~106 m ribbon - the mask is sized for collision queries,
not for looking at - so the world ended in a hard jagged edge a few metres from the road. The band
width is now derived: whatever the draw-call budget has left after the full-detail disc, spread
across the length of road in view.

**Also fixed while photographing: seam exactness had silently regressed to 0.000488 m** (it had been
exactly 0). `1/2048` is the tell - a float32 ulp. When the area grew to 4 km the cell size stopped
being exactly representable (720/512 = 1.40625 is, 4000/2844 is not), and the mesh built vertices as
`origin + i*step` while the sampler used the integer lattice index: `a*c + b*c` and `(a+b)*c` are
not the same float. Vertices now come from the integer index, one multiply, so neighbours derive a
shared edge from an identical expression. **Back to 0.000000000 m over 2673 shared vertices**, with
order independence still bit-identical over 48 chunks.

**A probe harness lesson, recorded because it wasted a round.** The first screenshots came out as
three identical pictures of the car with the HUD over them (world.gd re-points its own camera every
physics frame, so setting `current` once does nothing), and the next set photographed the procedural
sky's ground hemisphere and nearly got read as "the terrain is rendering dark" - because the camera
was 2.2 km from the CAR, and the streamer builds around the car, so there was simply nothing there.
Take the world's processing down, hide the CanvasLayers, re-assert `current` on the captured frame,
and **put the car where the camera is**.

---

## 2026-08-30 (later still) — ONE `nearest_point` call cost 478 ms. Driving away from a road made the whole game 60x slower, and it was never D4's fault

**Symptom in driving words: on the generated stage the game ran at about two frames a second,
while the legacy circuits were fine.** Measured: **482 ms per physics tick** against the 8.33 ms a
120 Hz tick allows and the 1.84 ms baseline. Found while probing D4 and fixed there, but **this bug
predates D4** — it is in `Centreline`, which D2/C1.0 own, and any code path that asks a centreline
about a point far away from it hits it.

**Four hypotheses were measured and REFUTED before the real one was found.** Recording them because
each looked obviously right, and the wrong one nearly got "fixed":

| suspected | test | result |
|---|---|---|
| the chunk streamer | disabled `update()`, hid every chunk mesh | 497 → 487 ms (2%) |
| some script's per-frame work | bisected the node tree, processing off one by one | ~0% |
| many shapes on one `StaticBody3D` | detached all 23 chunk colliders | 483 ms (0%) |
| … scaling with shape count | re-attached 1, then 12 | 483 → 486 ms (0%) |

**The actual cause: `Centreline._nearest_sample()`'s ring walk is O(max_ring³).** It iterated the
whole `(2r+1)²` square at every ring and `continue`d past the interior, instead of walking only the
ring's perimeter. On-road queries return at ring 0, so this never showed. But the ring cap is
DERIVED from the road's extent over its cell size — 202 rings for the rally loop — so a query from
far away walks about **11 million `Vector2i` + dictionary probes**: profiled at **478 ms for a
single call**, i.e. **99.7% of the entire physics tick**.

The caller was `time_trial.gd` asking the ACTIVE circuit where the car is, while the car sat on
SHAKEDOWN 2.6 km away. In normal play `[B]` sets the active circuit to the one you are on, which is
why nobody has felt this yet — but `wear`, `roughness`, the ground map and D5's connecting tunnel
all query centrelines they may be far from, so it was a landmine, not a curiosity.

**Two fixes, both derived rather than tuned:**
1. **Walk the perimeter, not the square.** A stride does the skipping: on the two edge columns every
   `dz` is scanned, between them only `dz = ±r`. Same cells, and the same ORDER (dx outer, dz
   ascending), so the winner among any exact tie is unchanged — which matters because C1's washboard
   phase is keyed off *which sample* comes back, not merely a nearby position.
2. **Far queries skip straight to brute force.** Reaching distance d costs ~`4(d/cell)²` cell probes
   while brute force costs `_n`, so brute force wins beyond `d = cell·sqrt(_n/4)` — that crossover
   is the threshold, not a picked number.

**Proved equivalent, not assumed.** Against brute-force truth over the centre line, road edge,
shoulder, well off-road and far-away positions: **0 mismatches in 3220 tests on every one of the
four centrelines** (DIRT CIRCLE, RALLY LOOP, ASPHALT RING, SHAKEDOWN), worst arc-length difference
0.0000 m. This is the same standard the 2026-08-28 rewrite was held to, and for the same reason: the
old fixed 3x3 was wrong at 9.85% of road-edge positions and scrambled the washboard.

**Cost of one far query: 478 ms → 0.289 ms on the rally loop — 1650x.** SHAKEDOWN's is 1.229 ms
(it has 4765 samples, so its brute-force fallback is proportionally bigger).

**A probe was the reason this stayed hidden, and that is the lesson worth keeping.** The driven
probe reported a "worst physics frame" of 1.05 ms while the process was managing 2.7 ticks per
second, because it timed only its OWN `_physics_process` — the cost sat entirely outside the
measurement window. A probe that measures the thing it can see rather than the thing you care about
will confirm whatever you already believe. It now reads
`Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)`, the engine's own number.

---

## 2026-08-30 (later) — D4: the stage is streamed, and it is 4.9 km. The plan's "the collider cook is the spike" was wrong by two orders of magnitude

**PHASE D4 BUILT AND PROBE-VERIFIED — AWAITING DRIVE VERDICT.** SHAKEDOWN's ground is no longer one
513x513 mesh and one collider over a 720 m box; it is chunks on a global lattice, streamed around
the car with detail and colliders that follow it. That is what lifts the stage from D3's static
~900 m to **4779 m timed / 4905 m of road** in a 4 km box, inside the arc's 4–6 km target.

**THE PLAN'S CENTRAL ASSUMPTION IS WRONG, AND IT WAS MEASURED BEFORE ANY CODE WAS WRITTEN.**
§3.4 and the D4 prompt both say collider cooking is the frame-time spike to design around, and that
cook-ahead distance is therefore the whole game. Measured cost of building one chunk on the
corridor:

| chunk | `sample_at` | mesh | **cook** |
|---|---|---|---|
| 32 cells (45.0 m span, 1089 verts) | 15.45 ms | 0.60 ms | **0.11 ms** |
| 64 cells (90.0 m span, 4225 verts) | 64.27 ms | 2.28 ms | **0.35 ms** |

**The cook is 0.5% of the cost. 96% of it is `sample_at`, at 11.4 us per corridor vertex**, because
every vertex pays `Centreline.nearest_point()` — the provably-correct expanding ring search that
2026-08-28 installed after the old fixed 3x3 was found wrong at 9.85% of road-edge positions. That
search was deliberately NOT traded for a cheap local one: this stage has a hairpin, a hairpin folds
the road back on itself *inside a single chunk*, and that is exactly where a local search locks onto
the wrong branch. So the spike is not avoided by cooking early — **it is avoided by never doing a
chunk's work in one frame.** A build is a resumable job with a hard per-tick time budget, so the
worst frame is bounded by construction rather than by hoping a cook lands between wheels.

**Everything else is derived from that measurement**, not picked: lead distance from the measured
cost of a vertex, the budget and the car's own top speed; hysteresis from the chunk span; the view
radius from the triangle and draw-call cost of the static area it replaces (which is why it lands
at ~406 m — more ground than the legacy map shows in any direction). The one dial is
**Stage streaming budget** (Tab, default 1.00 ms/tick).

**Probe 3, seam continuity — the phase's central probe — PASSES EXACTLY, not within tolerance.**
75 adjacent full-detail chunk pairs, 2475 shared vertices: **worst position step 0.000000000 m,
worst normal discontinuity 0.000000000 deg.** Two things make that structural rather than lucky.
The lattice is GLOBAL, so neighbours compute a shared edge from the identical integer expression;
and every chunk samples a one-vertex APRON outside itself, so normals use a true central difference
at the border instead of a one-sided one. Without the apron every seam reads as a crease under a
low sun — the "a stencil breaks at a spacing discontinuity" trap that got D3 three times, in its
D4 costume.

**Probe 4, order independence — PASSES.** 45 chunks dropped and rebuilt in the reverse order:
**0 differing vertices**, bit-identical.

**Probe 2, memory ceiling — PASSES, and it is FLAT.** Driving the full 4906 m: resident chunks sit
at **256–264 across the entire middle of the stage** (peak 283, peak colliders 38), falling only
near the area edge where the disc is clipped. Bounded, not growing with distance travelled — which
is the property that is invisible over 900 m and fatal over 5 km.

**Probe 5, bottoming over the full streamed stage — no worse than the rally loop.** 4/4 corners
pegged, 598 frames on the stops over 4906 m = **0.122 frames/m** against B3's rally-loop baseline of
177 over ~1290 m = **0.143 frames/m**; peak Fz **24.1 kN** against 23.1 kN. And the car never fell
through the world: worst sink **-0.366 m** (negative = always above the height field), so the
streamer stayed ahead of it for the whole stage.

**Probe 1, frame-time spikes — DOES NOT MEET ITS STATED PASS CONDITION, and the reason is not
chunking.** Worst physics frame **23.73 ms** against the 8.333 ms a 120 Hz tick allows, with
**359 of 33,109 frames (1.1%) over budget**. But the streamer's own contribution is bounded and
small: **worst chunk finalise 2.20 ms**, and the worst frame happened with **no chunk build in
flight**. The control settles it — the same autopilot on the LEGACY RALLY LOOP, which is one mesh,
one collider and no streaming at all:

| | worst physics frame | frames over 8.333 ms |
|---|---|---|
| streamed stage (D4) | 23.73 ms | 359 / 33109 (1.1%) |
| legacy rally loop (control) | **62.10 ms** | **721 / 36001 (2.0%)** |

**The calibration bed spikes harder than the streamed stage** — 2.6x the worst frame and twice the
proportion over budget. Spikes of this size are therefore a pre-existing property of the car and the
physics step, not something D4 introduced. Caveat recorded honestly: the control autopilot drove
worse (off-road 10.8% of frames vs 3.3%, bottoming 1.24 frames/m vs 0.122), so its 62 ms is not a
clean like-for-like; the clean attribution is the 2.20 ms finalise measured on the stage itself.
**Whether any of this is FELT is the drive verdict's job, not a probe's.**

**Unloading is budgeted too, as of this phase.** Building was time-sliced but freeing was not, so one
tick could `queue_free` a dozen ArrayMeshes and HeightMapShape3Ds and pay for all of them at
end-of-frame. Chunks leave the disc at about v/span per second (~0.4/s at 18 m/s), so the cap is two
per TICK — 240/s, two orders of magnitude more headroom than the rate needs, while still bounding
the spike.

**§8 risk 6 asserted at the new length, and it HOLDS — better than at 1 km.** The prompt calls this
"the assumption the whole arc rests on". `nearest_point` on the 4.9 km centreline:
centre line **0.0177 ms/tick** for 4 wheels (D3 at ~1 km: 0.018), road edge **0.0308** (was 0.046),
shoulder **0.0299** (was 0.071), against the 1.84 ms budget. Cost did not grow with stage length.

**Three defects found by measuring rather than by reasoning, all fixed:**
1. **The streamer followed the car around the LEGACY map.** With no area clipping it built 293
   chunks of SHAKEDOWN's landform 3 km from the stage, on top of the circuits §1.1 says stay
   untouched. Chunks now exist only inside the generated area, as D3's single slab did.
2. **LOD thrash: 702 chunk builds in the first 155 m** of the stage against ~245 resident — most of
   the streaming budget went on rebuilding ground that was already there at a different detail.
   Fixed with one-sided hysteresis on the LOD bands (a chunk resists being coarsened but is refined
   immediately), and by re-deriving the radii only when the measured cost actually moves rather than
   every 16 builds, which was itself pushing chunks back across band edges.
3. **A collider was cooked for every full-detail chunk** — 79 heightfields in the physics world when
   ~30 can ever be touched. Colliders now exist only within `r_solid`, attached and dropped from
   kept heights without rebuilding the chunk.

**Deviations from §5 worth not re-litigating.** Chunks are indexed on a global XZ lattice and
streamed by distance from the CAR, not "along `s`" as §5 says. Along-`s` chunking cannot answer what
happens when the driver leaves the road, and an `s`-aligned ribbon cannot be a `HeightMapShape3D`
(which is an axis-aligned grid) without falling back to a trimesh. The lattice version makes seam
continuity and order independence structural rather than tested-for, which is worth more than
matching the plan's wording. §8 risk 7 (erosion) remains NOT implemented and still baked-per-seed if
it ever is, exactly as D3 left it.

**Also fixed in passing:** `height_at` and `_road_blend` were two functions each paying their own
11.4 us `nearest_point` for the same vertex; they are now one `sample_at` returning both, by value
rather than through a Dictionary (D1 measured a Dictionary on a per-vertex path at 0.487 ms/tick
against 0.153 for the same work returned by value). And `StageDef.area_cells` is now DERIVED from
`cell_size_m`, so growing the area adds cells instead of enlarging them — D3's stair-stepped road
edges came from cells that were too big, and only a screenshot could see it.

---

## 2026-08-30 — D3 DRIVE-VERIFIED. The finish was called 80 m late, the co-driver went silent on 30% of the rally loop, and "same seed = same stage" was not true

**D3 IS ACCEPTED.** Drive verdict: *"road is drivable and feels like a road"*, *"corners do have
rhythm but we might improve it in the future"*, *"pace notes describe correctly and there is
finish"*, *"the hairpin is tight — can be tighter in future seeds, meaning this should not be the
limit"*. Two defects reported, and chasing the second one uncovered three more.

Noted for a later phase, NOT defects: corner rhythm is accepted but wants improving, and the
hairpin is not to be treated as the tightness limit — a future seed may go tighter. (The lever
named in D3 is a design speed that VARIES along the stage.)

**"Finish pace notes referring to the end of the road instead of the finish line."** The FINISH
call sat at `arc[count - 1]` — the far end of the 80 m RUNOFF, not the finish gate. So the
co-driver called the finish **80.6 m after you had already crossed it**, while the clock and the
finish banner used the real gate. `pace_notes._build_route` now takes the gate
(`StageGen.timed_end_s`, the same arc length `time_trial` stops the clock on) and places the call
there: measured error **80.6 m → 0.00 m**.

**The co-driver went SILENT over 30% of the RALLY LOOP and the ASPHALT RING** — a regression D3
introduced on the legacy map without touching it. `_rn`/`_rloop` are written per route while
building routes, so they held whichever route was built LAST: the open SHAKEDOWN stage, 1007
samples against a circuit's 1440. `_idx` then CLAMPED every index past 1007, so `_heading_at`
returned a heading between two unrelated points, `fwd` fell under the 0.25 gate, and no note was
called. Measured: **434 of 1440 samples (30.1%) wrong on BOTH legacy circuits, worst error 180°,
all 434 silencing**. Topology now travels with the route dict (`loop`, `n`) and `_process` adopts
the active route's. After: **0 wrong on all three routes.** Symptom to grep for if it returns:
*co-driver stops calling corners on part of a circuit that used to work*.

**"Seed change works but keeps the ghost from last seed."** Three separate faults under one root
cause, all found chasing this:

1. **`Vector4` is a 32-bit float carrier, and the stage parameters travelled in one.** The seed is
   a ~2e7 integer, where float32 spacing is **2**, so every ODD seed was silently rounded to an
   even neighbour: **half of all seeds were unreachable, and seed N vs N+1 gave the SAME road.**
   Worse, `sinuosity 0.85` round-trips through float32 as `0.850000023841858`, so a rebuild with
   *untouched sliders* produced a **different centreline from the startup road**. Parameters now
   travel as an `Array` (GDScript int and float are 64-bit). Measured after: same seed reproduces
   its road exactly, a different seed gives a different one (seed 20260829 now yields 1011 samples
   / 1025.95 m vs 20260828's 1007 / 1026.54 m — before the fix the two were byte-identical).
   **This was a live violation of §0's hard repeatability requirement for Arc D**, and it would
   have propagated straight into D4's chunk generation.
2. **The stage silently rebuilt itself ~0.55 s into every session.** `_last_params` started at
   `Vector4.ZERO`, so the first `_process` always read a "change" and armed the debounce — throwing
   away the road `_ready()` had just built and (per 1) replacing it with a subtly different one.
   The first tick now records the parameters without arming. Measured: idle 180 frames →
   **1 regeneration → 0**, road unchanged; a real slider edit still gives exactly 1.
3. **The seed slider could not express the seed the stage starts on.** Range was `1..99999`
   against a default seed of `20260828`, so the slider clamped its own display to 99999: once you
   moved it you could never get back to the stage you had been driving, and **Reset could not
   restore it either**, because Reset writes the captured default *through* the slider. Range is
   now `1..99999999`. The panel's promise — *"change it back to get the first one again exactly"* —
   is true for the first time.

**And the ghost itself:** a best lap and its ghost belong to the ROAD they were driven on, not to
the `[B]` slot. Bests are now filed under `Centreline.fingerprint()` (a hash of the road's own
samples, not of the parameter list — the parameter list grows, and a fingerprint that missed a new
one would hand back a ghost for a different road). Changing seed **puts your ghost away**; coming
back to that seed **takes it out again**. Nothing is cleared and nothing is misattributed, and a
run in progress when the road changes is reset because it can no longer be scored. Verified: plant
a best → change seed → best 0.0 → change back → **best and all three sector times restored, road
fingerprint identical**. The legacy circuits' bests are never touched.

---

## 2026-08-29 (later — a real hairpin that widens for runoff, calmer berms, later notes, 50/50 diff; and the compile gate was silently passing)

Drive feedback: *"hairpin- the turn is too big- it should be smaller tighter radius and the road
should get a little wider at the turn to allow a bit of runoff to the side- so the design speed of
60/30km/h can be dropped and we will give another criteria instead"*, *"berms are too aggressive"*,
*"notes might go a little to early sometimes"*, *"its only a 2 turn and should be less then 1 or
close to 1"*, and *"i would like the diff default value to be 50/50- less oversteer"*.
**AWAITING DRIVE VERDICT.**

### THE COMPILE GATE WAS SILENTLY PASSING — read this first

`Godot.app` moved from `~/Downloads` to `/Applications`. `check.sh` had that path hard-coded, and
when it could not find the binary it printed a note to stderr and **`exit 0`**. So the gate reported
success while verifying nothing, and every `./check.sh && <next step>` chain sailed straight through.
This was caught by luck - the "skipping" line happened to be the one `tail -1` showed.

**A gate that passes when it cannot run is worse than no gate at all.** Now: `check.sh` searches the
known install locations, and a missing binary is a **hard failure (exit 1)** with the fix printed.
Environments that genuinely cannot run Godot (remote sessions on claude.ai/code) set `GODOT_SKIP=1`
and get the old behaviour explicitly, with `NOTHING WAS VERIFIED` in the message. Verified all three
paths: found = 0, missing = 1, missing + `GODOT_SKIP` = 0. `CLAUDE.md`'s documented command updated
to the new path. **Note the related trap, also now in `CLAUDE.md`: `check.sh` only verifies scripts
the running game actually LOADS**, so a new file nothing instantiates yet can be badly broken and
still pass - check it directly with `--check-only --script`.

### The hairpin: its own design speed, and widening from off-tracking

The user's instinct was right and the fix is a real road-design criterion, not a fudge. **A mountain
road signed for 30 km/h still posts 15-20 on its hairpins** - one tight turn does not set the
standard for the whole road. Using the single global design speed for everything produced a 34.5 m
hairpin, which `pace_notes.gd` correctly read as a mere **"2"**. Giving the hairpin its own design
speed of **20 km/h puts it at 13.7 m**, and the note it earns is now **0 - which in this severity
scale IS "hairpin"** (`<12 m = 0`, `<22 m = 1`, `<35 m = 2`).

| | before | after |
|---|---|---|
| hairpin radius built / delivered | 34.5 / 30.3 m | **13.7 / 13.1 m** |
| pace note it earns | 2 | **0 (hairpin)** |
| road width at the hairpin | 7.76 m | **9.93 m (+2.43)** |

**The widening is derived, not decorative.** A long vehicle's rear wheels cut inside its front ones
through a bend, so its swept path is wider than the vehicle: **W = L²/(2R)**. Roads are built wider
on tight curves for exactly that reason, and that is precisely the runoff room a hairpin wants. The
design vehicle is a **rigid truck at 8 m**, not the rally car - mountain roads are built for whatever
has to get up them. That gives **+2.43 m at the hairpin** and **+0.89 m through the ordinary 36 m
weave**, so the whole road now breathes through its corners.

**A bug this exposed:** the first attempt widened correctly and the hairpin still came out at 7.76 m,
because the road's pinch/open `width_var` profile happened to bottom out exactly there and cancelled
it. **A road narrows on straights and open bends; it does not narrow at a hairpin.** The pinch is now
suppressed in proportion to local curvature, so the two profiles no longer fight.

Guarantees all still hold with the much tighter arc: **away from the hairpin, worst radius 30.4 m
against the road's own 30.8 m limit with zero violations, zero self-intersections**, and the vertical
input actually improved to **0.40 g peak at 108 km/h against the rally loop's 1.10 g**.

### The other three

- **Berms halved.** `berm_height` 0.55 -> **0.28 m**, `berm_corner_gain` 1.4 -> 0.7. They read as too
  aggressive; the shape and the physical reasoning are unchanged, only the amount.
- **Notes called later.** `lead_base` 30 -> 24 m and `lead_time` 1.7 -> 1.35 s. At 80 km/h that was
  calling **67 m ahead**; it is now ~51 m, about **2.3 s of warning**.
- **Centre diff 50/50.** `torque_split` 0.6 -> **0.50**. This is a drive-verified A3 value being
  changed deliberately on the user's call for less oversteer, not a default nobody had looked at -
  noted so a future session does not "restore" it.

---

## 2026-08-29 (SHAKEDOWN drive feedback: a hairpin, berms and ruts, 10.7 corners/km, a FINISH call — and the jagged edges were mesh resolution)

Drive report on D3: pace notes good but *"dont describe finish"*; road drivable but *"i would like it
to be more complex, have a wider berms and ruts on the sides (1-2meters) and include a hairpin"*;
*"a bit of noise where the surrounding ground connects to the track- like jagged edges"*; and — the
one that closes probe 4 — ***"the car doesnt bottom out"***. All addressed. **AWAITING RE-DRIVE.**

**Probe 4's deferred half is now answered by the driver: the car does not bottom out on SHAKEDOWN.**
That was the measurement the synthetic autopilot could not produce honestly, and it agrees with the
vertical-input figures (peak 0.65-1.06 g against the rally loop's 1.10 g).

### The jagged edges were MESH RESOLUTION, and no height-field measurement could have found it

Three things were measured before anything was changed. Two were real and one was a red herring:

1. **Banking noise (real).** `nearest_point()` returns `_curvature[best_i]` - a raw per-sample
   numerical second difference - and the bank multiplied it by the FULL lateral distance, out to the
   far edge of the shoulder. Measured: curvature swinging **0.0226 1/m over 2 m** of road, 70% of the
   entire design range, giving neighbouring terrain vertices wildly different bank. Fixed by a
   curvature smoothed over the **superelevation runoff length** (the distance covered in ~2 s at
   design speed, derived not picked) and by clamping the lever arm to the carriageway, since
   superelevation is a property of the road, not of the field next to it.
2. **Mesh resolution (the actual cause).** The road is 7.5 m wide on a **2.25 m grid** - about three
   vertices across - so its edges stair-step no matter how smooth the height function underneath is.
   **No measurement in this session could see it**, because every probe samples the height FUNCTION
   and the artefact is in the MESH. A screenshot found it in one look, and `area_cells` 320 -> 512
   (1.41 m/cell, 2.6x the vertices) removed it. Photographed before and after.
3. **Transverse "roughness" (red herring).** The first metric compared height steps ACROSS the road,
   which conflated intentional shape with noise - adding berms made the number worse while the road
   got better. Jaggedness is the edge wobbling ALONG its length; measuring that instead separated
   the two.

### Berms and ruts

Traffic pushes material out of corners, so it piles just past the road edge and wears grooves along
the used width. Both are lateral-profile terms in `height_at()`: a **0.55 m berm peaking 1.1 m past
the edge over a 1.6 m falloff**, with **40% more berm on the OUTSIDE of a corner** (the side that
gets pushed), and **0.11 m ruts 1.2 m wide**. Ruts sit a fixed distance from the CENTRELINE, not from
the edge - pinning them to a varying road width made them snake in and out.

### The hairpin needed the spine to bend

**A graph over a straight spine can never turn more than 90 degrees**, so the previous router could
not produce a hairpin at any sinuosity - the guarantee that made it self-intersection-proof also made
it hairpin-proof. The spine now runs out to an apex and doubles back, filleted at **1.12x the minimum
radius**, and the offset tapers to zero through the fillet - which is both what a real hairpin looks
like (a clean constant-radius turn, not a wiggly one) and what keeps the graph property safe where
spine curvature is highest. **Delivered: a 154-degree continuous turn, worst radius 30.3 m against
the 30.8 m limit, zero over-limit samples, zero self-intersections.**

Three defects surfaced getting there, all found by probes:
- **The taper was itself a corner.** Ramping the offset from zero to amplitude A over length L peaks
  at ~6A/L^2 of curvature; a picked 60 m ramp produced **12.2 m corners against a 30.8 m limit**, and
  the relaxation could not fix them because the taper recreated them on every refit. Taper length is
  now derived as sqrt(6A/kmax), and smoothstep rather than linear (a linear ramp has a kink at each
  end).
- **The relaxation was flattening the hairpin.** Smoothing a vertex toward its neighbours' midpoint
  flattens an arc, and running that on a legally-constructed hairpin walked a 130-degree turn down to
  96 without converging. The arc is now exempt from relaxation AND from the violation count - counting
  it made the non-convergence warning permanent, since relaxation was not allowed to act on it.
- **A constant tied to a retired assumption.** `_fit_spline` used a fixed 18 samples per control
  segment, a number that only made sense for the 22 m spacing the first router happened to use.
  Halving the spine step to 2 m silently made the spline 9x denser and generation went from seconds
  to minutes. Sample density now follows segment length.

### Length and character were fighting each other

Solving the spine for a fraction of the target and bisecting AMPLITUDE for the rest chased its own
tail: after tapering around the hairpin and both ends the wiggle adds almost nothing to length, so
the stage came out **~10% short no matter what the target was**. They are separate knobs now:
**`sinuosity` sets the weave amplitude** as a fraction of what the curvature limit allows - and since
that bound is A <= kmax*L^2/(4*PI^2), the weave's curvature works out at exactly `sinuosity * kmax`,
so the parameter means "what fraction of the tightest legal corner does this road habitually turn
at" - while **the apex position is bisected so the FINISHED road hits `length_m`**. Timed length is
now **900 m against a 900 m target**, exactly, with no shortfall warning.

### The road is 3.7x busier, and the notes now end properly

Two things were holding the corner count down, both measured:
- sinuosity 0.55 means 56 m corners, which read as a long road with nothing on it. **0.85 gives 36 m
  corners.**
- the end taper was a half-sine across the WHOLE road, which held the weave below the
  corner-detection threshold for the entire first and last third: **every corner on a 1 km stage fell
  between 397 m and 718 m**. Its only job is to put the start and finish on the spine, so it is now a
  fixed distance at each end.

Road book before and after, same seed:

    before:  3 corners over 1026 m   2.9/km   1 left / 2 right   2 severity bands
    after:  11 corners over 1026 m  10.7/km   5 left / 6 right   3 severity bands, gap 45 m

**And the co-driver calls the FINISH.** A closed circuit has nothing to call - you just come round
again - but on a point-to-point stage knowing the finish is coming is the difference between
committing and lifting. It is a call, not a corner (no direction, no severity), so it renders without
an arrow.

---

## 2026-08-28 (SHAKEDOWN gets a run-up and a runoff; the car was spawning backwards; and the runoff was hanging off the edge of the world)

Two drive reports: *"i want the car to have a little track to start and a small runoff to finish"*
and *"the car currently spawns backwards - looking towards the end of the map"*. Both fixed, and
chasing the first one turned up a third bug neither of us had seen.

**1. The car spawned facing exactly backwards.** `spawn_transform()` built its basis with
`atan2(h.x, h.y)`. A Y-rotation by theta puts forward at `(-sin, 0, -cos)`, so matching a heading
`(h.x, h.y)` needs `atan2(-h.x, -h.y)` - the version shipped pointed the car 180 degrees the wrong
way, every time. Now built with `looking_at()`, the way `stage.get_spawn_for()` has always done it:
Godot's forward is -Z and `looking_at` already knows that, so it cannot get the sign wrong.
Verified numerically rather than by eye - `forward · road_heading = +1.0000`.

**2. A stage does not begin at its start line.** There is now **45 m of run-up** before the START
gate and **80 m of runoff** past the FINISH gate. Both are real road (`on_road` true along their
whole length, gravel to the ground map); neither is TIMED. The car spawns at the very beginning of
the run-up, so you launch, cross the line, and the clock starts on the line - the same arrangement
the legacy circuits have always had via `start_runup`. Timing triggers moved onto the gates
(start 45.4 m, splits 325.2 / 605.1, finish 885.0), and the gate posts mark the timed window rather
than the ends of the road.

**3. The runoff was hanging 21.9 m off the edge of the terrain** - you would have driven off the
world while braking. The spine started at a fixed 86% of the box half-width, which left no room for
extensions that stick out past both of its ends. The inset is now DERIVED from what has to fit: the
spine runs the box diagonal, so an extension of length E costs E/sqrt(2) in each axis, and the
margin also has to clear half a road width plus its shoulder blend, because a centreline that merely
fits still leaves the road surface overhanging. **Closest approach to the edge: -21.9 m (outside)
-> +22.6 m (inside).**

**One more trap, found by measuring instead of assuming.** The first version of the extensions used
a fixed 4 m point spacing against the road's own ~1.6 m samples. That 2.4x spacing jump at each join
wrecked the vertical profile, because the vertical-curve smoother - like every stencil of its kind -
assumes uniform spacing and cannot settle across a discontinuity:

| | peak d2y/ds2 | at 108 km/h |
|---|---|---|
| rally loop (calibration bed) | 0.01195 | 1.10 g |
| extensions at a fixed 4 m step | 0.05118 | **4.70 g** |
| extensions at the road's own spacing | 0.00707 | **0.65 g** |

**4.7 g of wheel acceleration from nothing but two joins.** This is the same class of bug as the
spline's phantom endpoints and the grade smoother's uniform-spacing assumption - the third time in
this phase that a non-uniform sample spacing has quietly broken a stencil. The start area and runoff
pad are also held FLAT now, the way real built platforms are, which keeps terrain roughness out of
the two joins entirely.

**Net effect on the stage:** 965 m of road (45 run-up + 840 timed + 80 runoff), and the vertical
input is now **gentler than the rally loop on both measures** - rms 0.00203 vs 0.00290, peak 0.65 g
vs 1.10 g. Geometry constraints still hold exactly: worst radius 31.0 m against the 30.8 m limit,
zero over-limit samples, zero self-intersections.

**`length_m` now means what it says.** Clearing the run-up, runoff and corridor width from the area
edge shortens the usable spine, and at the old 1200 m target the generator silently shipped 20%
short. The default is now an achievable 870 m, **and the generator warns when the constraint set
beats the target** instead of quietly missing it - length is a soft goal, while minimum radius,
maximum grade and the area's own edges are hard, and it should be visible when they win.

---

## 2026-08-28 (fixed: the SHAKEDOWN terrain was see-through from above and solid from below — backwards winding, again)

Drive report: *"the map normals are upside down - the same mistake that often happens because of
godot. the map is see through from above and looks normal from below."* Correct diagnosis, and it
was **triangle winding, not normals**.

`stage_area.gd` wound its grid quads `a,c,b` / `b,c,d`; the working `stage.gd` winds them
`a,b,c` / `b,d,c` with the comment *"wound so the top is the front face"*. Both of my triangles
were reversed, so backface culling removed the terrain when viewed from above and kept it when
viewed from below. **The normals were already right** - `Vector3(hl-hr, 2*cs, hd-hu)` is
character-for-character what `stage.gd` computes - which is exactly why this bug is misleading: it
presents as a lighting or normals problem and is neither.

**This is the second time this project has hit it** (see `docs/ROADMAP.md` M5: *"mesh winding was
backwards -> half invisible/upside-down"*), so it is now in `CLAUDE.md`'s gotcha list with the
correct index order written out, rather than left to be re-derived.

**Verified by photograph, not by assertion** - the project's own lesson about screenshotting before
reasoning about shader maths:

| camera | terrain pixels | sky pixels |
|---|---|---|
| above the stage | **99.1%** | 0.9% |
| below the stage | 3.5% | **96.5%** |

Exactly inverted from the reported symptom. The legacy map photographed from the same height for
comparison reads 94.2% terrain, and its colours match SHAKEDOWN's closely - so the pale, washed-out
look from directly overhead is the noon sun, not a second bug in the new area.

**Also checked while in there, because a screenshot cannot see it:** the collider agrees with the
visual mesh to **8 mm over 20 points along the road, with no ray misses**, so the car drives on
exactly what it is shown. A mis-scaled `HeightMapShape3D` would drop the car through the floor and
look perfectly fine in a picture.

---

## 2026-08-28 (D3 — SHAKEDOWN: the first road in this project that nobody drew, and three road-design constraints that had to be discovered the hard way)

Arc D generates a stage. `StageDef` describes one as PARAMETERS (seed, length, sinuosity, elevation
character, design speed, width profile, authored control points); `StageGen` solves geometry from
them; `StageArea` builds it as its own area well clear of the legacy map (§1.1 - the calibration bed
stays untouched). It appears as **SHAKEDOWN**, the fourth `[B]` entry, and it is a point-to-point
ROUTE, not a circuit. **AWAITING DRIVE VERDICT.**

**What D1 and D2 bought, made concrete.** The generated stage grips, sounds, throws dust, lays wear
and gets pace notes **without one line changing** in `stage.gd`, `sound.gd`, `effects.gd`,
`roughness.gd` or `wear.gd`. The ground map took it as one extra LAYER; pace notes took it as one
more `Centreline`. Two refactor phases that changed nothing you could feel are why this phase is
additive rather than invasive - and SHAKEDOWN is also the first thing to actually exercise D2's
open-road timing in the game rather than in a probe.

**Probe 1, determinism - PASS.** Same seed, bit-identical centreline; different seed, different
road. Same stage twice is the same stage (§1.3).

**Probe 2, geometric sanity - PASS on every seed**, but only after three real defects, each found by
the probe and each a lesson worth keeping:

1. **A 60 km/h design speed was geometrically impossible and the generator could not say so.**
   R = V^2/(127(e+f)) puts the minimum radius at 123 m, and one 180-degree turn then costs 387 m of
   road - so 1200 m of road inside a 720 m box would spend two thirds of the stage on two U-turns.
   The relaxation ran its full pass budget every time and shipped a road with 12 m corners against
   its own 123 m limit. **A tighter design speed buys BOTH length and corner count**: at 30 km/h
   (R = 30.8 m, a normal narrow forest road) the same box holds 1200 m with ~7 corners. Raising the
   design speed makes a stage STRAIGHTER and SHORTER, never faster.
2. **A free heading walk tied knots.** With no sense of progress the route doubled back and crossed
   itself, and easing a corner open cannot untie a knot. Rebuilt as a bounded lateral offset along a
   straight SPINE between start and finish: parameterised monotonically, that is a GRAPH over the
   spine and **cannot self-intersect at all** - the property is structural, not tested-for. A stage
   is a route from A to B, and building it that way is what makes it one.
3. **The relaxation was relaxing the wrong thing.** It smoothed the DENSE spline samples (1.2 m
   apart) while its own comment claimed it relaxed the control polygon; moving a 1.2 m point barely
   changes curvature measured across its neighbours, so it took hundreds of passes to achieve
   nothing. Relaxing the 22 m polygon and refitting converges in 7-14 passes.

Final geometry, three seeds: length 1099-1168 m against a 1200 m target, **worst radius 30.9-31.5 m
against the 30.8 m limit with zero over-limit samples**, zero self-intersections, worst heading step
3.4 deg, and authored control points hit to **0.000 m**. Length is a target and the constraint set
is hard - where they conflict, the constraints win and the road comes out slightly short.

**Probe 3, the pace-note grammar test (§3.6's "real acceptance test") - PASS.** `pace_notes.gd`
reads the generated road as a road book:

    12 m RIGHT 2 | 88 m LEFT 3 long | 252 m RIGHT 2 long | 437 m LEFT 3 long
    622 m RIGHT 2 long | 777 m LEFT 2 long crest | 877 m RIGHT 2 long crest | 999 m LEFT 3 long crest

8 corners over 1129 m (7.1/km, against the rally loop's 9 over 1290 m), **4 left / 4 right**, mean
gap 57 m, two severity bands. **Honest limitation:** severity clusters, because the relaxation drives
every corner to the constraint boundary so they all read alike. A character envelope (slow sections
of open sweepers alternating with tight technical sections) took it from 7x sev2 + 2x sev3 to
5x + 3x, which is better but not a road book's full 1-6 range. **The lever for a future phase is a
design speed that VARIES along the stage** - which is what real roads have.

**Probe 4, vertical budget (§8.2) - and this one nearly shipped a stage that would have destroyed
the car.** Measured as the INPUT rather than the response: the vertical acceleration a wheel sees is
`a = v^2 * d2y/ds^2`, so comparing `d2y/ds^2` between two roads compares their severity at equal
speed with no driver in the loop.

| | rally loop (B3 bed) | SHAKEDOWN, grade limit only | SHAKEDOWN shipped |
|---|---|---|---|
| max grade | 20.68% | 12.00% | 10.13% |
| d2y/ds2 rms | 0.00290 | 0.01017 (**3.5x**) | 0.00182 (0.63x) |
| d2y/ds2 max | 0.01195 | 0.11034 (**9.2x**) | 0.01224 (1.02x) |
| peak wheel accel @108 km/h | 1.10 g | **10.12 g** | 1.12 g |

**The middle column is the trap: a road that was GENTLER than the rally loop by every slope measure
and nine times worse by the measure that matters.** Limiting the grade clamps the slope, and a clamp
leaves a CORNER where it stops biting - a kink is a curvature spike. Real roads join their grades
with parabolic vertical curves sized so vertical acceleration stays comfortable at the design speed
(AASHTO, ~0.3 m/s^2), and adding that constraint brought the peak input to **1.02x the rally loop**.
Two constraints, and the vertical one only looks redundant until you measure the second derivative.

**Also worth recording, because it cost real time:** three different algorithms were tried for grade
limiting before the right one. Laplacian smoothing is a diffusion process (relaxing a run of k
samples costs O(k^2) passes - 256 passes left 24.6% against a 12% limit); splitting each violating
segment's excess between its endpoints is a valid convex projection but Gauss-Seidel-slow (1024
passes left 18.7%). The standard slope-limited forward/backward sweep is **exact in four sweeps**:
min-clamping gives the highest feasible profile (pure cut), max-clamping the lowest (pure fill), and
since the feasible set is convex their average is feasible too - and averaging balances cut against
fill instead of only digging. Earthworks come out at 3.0-3.8 m of cut and fill, which is what makes
the road read as built rather than painted on.

**Two smaller bugs the probes caught:** `Centreline`'s spline had degenerate first and last segments
(centripetal Catmull-Rom needs phantom endpoints; clamping them collapses the knot spacing), leaving
a single 22 m gap in an otherwise 1.2 m polyline - which then broke the grade limiter, since it
smooths against neighbours and cannot cope with a 20x spacing jump. And building the area asked
`nearest_point()` about all 103k terrain vertices, most of them hundreds of metres from the road
where the now-provably-correct ring search expands ~38 rings before it can stop; a coarse corridor
occupancy mask takes the build from minutes back to instant.

**Cost.** The extra ground-map layer is free on the legacy map - **2.38 us/call, unchanged**, because
a box test rejects every query before any centreline work. Inside the generated area it is
5.16 us/call = **0.272 ms/tick at D1's measured 52.8 calls/tick, 15% of the 1.84 ms budget.**

**Deferred, and said plainly:** §5 asks probe 4 for peak Fz and bottomed-frame count from a driven
lap. The synthetic autopilot written for it could not drive either road representatively - the RALLY
LOOP reference run spent **1103 of 2400 frames off the road**, and on SHAKEDOWN it managed 19 m in
20 s - so rather than publish a number produced by a bad driver, that half goes to the drive test.
C1.4 recorded the same limitation about its own autopilot.

**Not built, by design:** the heightmap-import seam is DESIGNED per §5 (`StageDef.elevation_source`;
every elevation read in the generator goes through `elevation_at()`, so swapping in a DEM is a
one-place change) but there is no importer. Hydraulic erosion (§3.3) stays a named seam too - it is
a global iterative process and §3.3's own resolution is to bake it per seed into area data, which
belongs with D5.

Stage parameters are live on the Tab panel (**Stage seed / sinuosity / elevation / design speed**);
editing one rebuilds the stage about half a second after you stop dragging, and re-points timing and
pace notes at the new road.

---

## 2026-08-28 (drive verdict on both fixes: ACCEPTED — and a new one found: "tyre audio only plays when I pull the handbrake")

**USER DRIVE VERDICT: "all read correctly".** The tyre-audio surface fix and the
`Centreline.nearest_point()` fix are both ACCEPTED. Notably the washboard item passed — with its
phase correct off the centreline for the first time, the corrugation reads properly through corners.

**NEW SYMPTOM, reported in the same drive and NOT fixed:** *"the audio seems to almost exclusively
play when pressing space (handbrake)"*. Diagnosed by reading the code; the mechanism is unambiguous
and it is a real gap, not a tuning issue.

**`sound.gd`'s tyre voice is gated on LONGITUDINAL slip only, and the gate is high.**
`vehicle_m2.gd:1800` defines `w.slip` as the **absolute longitudinal slip ratio**,
`|(omega*R - v_long) / max(|v_long|, slip_ref_speed)|` clamped to 0..3 — a pure drive/brake
quantity. `sound.gd` then takes `tv = clamp((slip - 0.25) / 1.4, 0, 1)` and uses it for both
audible layers:

    roll_level   = (0.3 * roll + 0.7 * tv) * (1 - 0.7 * asph)
    squeal_level = tv * asph

So:

| condition | longitudinal slip | tv | tyre voice |
|---|---|---|---|
| ordinary driving / cornering | ~0.02 - 0.10 | **0.00** | silent (only the 0.3 speed term) |
| **handbrake, rear wheels locked** | **1.00** | **0.54** | loud |
| full wheelspin | up to 3.00 | 1.00 (from 1.65) | loud |

**A locked or spinning wheel is essentially the only way to cross the 0.25 threshold**, which is
exactly the reported symptom. **The deeper problem: `w.slip_angle` — lateral slip — does not appear
in the expression at all.** A rally car sliding sideways through a gravel corner is precisely when
a tyre should be shouting, and it is silent, because sliding sideways barely changes the
longitudinal slip RATIO.

**`sound.gd` is now the odd one out among the three systems that read tyre slip**, which is what
makes the fix direction obvious rather than a matter of taste:
- `wear.gd:915` uses `|w.slip| + |w.slip_angle|` — both components.
- `effects.gd` (M11) uses **contact-patch slip VELOCITY** and tyre temperature.
- `sound.gd` uses longitudinal slip ratio alone, with a 0.25 deadband.

**Fix direction when this gets its own phase:** drive the tyre voice from the same contact-patch
slip velocity `effects.gd` already computes (`slip_speed(w, v)`), so what you HEAR, what you SEE
(dust, smoke, marks) and what WEARS all agree on when a tyre is sliding — the same
one-authority argument D1 made for surface, applied to slip. A velocity in m/s also scales
naturally with speed, where a ratio does not. Wants a drive test and an A/B, so it is not being
smuggled in beside D3.

---

## 2026-08-28 (later — the gravel loop stops sounding like tarmac, and nearest_point was quietly wrong 10% of the time)

Two fixes the D1/D2 probes had put on the record but deliberately left alone. **AWAITING DRIVE VERDICT.**

### 1. "Sliding on the rally loop plays a tarmac squeal, and the gravel rumble is too quiet"

`sound.gd` decided surface with `asph = (grip - 1.0) / 0.25`. That expression is exact only while
`dirt_grip` is 1.0 — and it has been **1.1** for a long time, so every gravel point read **0.400**.
The rally loop was mixed as 40% tarmac. Now it asks D1's ground map for the surface class, which
removes the LAST of the four independent surface decisions D1 catalogued.

Measured per surface (old asph -> new asph, and what it does to the mix):

| surface | grip | old | new | rolling rumble | asphalt squeal layer |
|---|---|---|---|---|---|
| grass | 0.80 | 0.000 | 0.000 | unchanged | none, unchanged |
| **dirt (rally loop)** | 1.10 | **0.400** | **0.000** | **x1.389 (39% louder)** | **0.4 -> 0, gone** |
| **patch (dirt circle)** | 1.10 | **0.400** | **0.000** | **x1.389** | **0.4 -> 0, gone** |
| asphalt (ring) | 1.52 | 1.000 | 1.000 | unchanged | unchanged |
| asphalt (drag strip) | 1.52 | 1.000 | 1.000 | unchanged | unchanged |

So only the two dirt surfaces move; grass and tarmac are untouched. A/B toggle
`tyre_audio_surface` (Tab, default ON) reverts to the old threshold. **If the corrected gravel
rumble is now too loud, `tyre_gain` is the handle** — the level was always meant to be this, it was
just being cut 28% by a surface test that thought it was on tarmac.

### 2. `Centreline.nearest_point()` was returning the WRONG sample off the centreline

Chasing D2's "two centrelines disagree on `s`" warning found something worse than an
inconsistency: the query was **incorrect on a single centreline**. It scanned a fixed 3x3 block of
grid cells, which only guarantees a hit within ONE cell (~2.58 m on the rally loop) — while the car
drives 4 m off the centreline through corners and the roughness field queries out to the 7 m
shoulder. Past that radius it silently returned a farther sample. Checked against brute-force
truth on C1's rally-loop centreline:

| query distance off centreline | wrong before | worst error before | after |
|---|---|---|---|
| on the line (0 m) | 0.00% | 0.000 m | 0.00%, 0.000 m |
| mid-lane (2 m) | 0.00% | 0.003 m | 0.00%, 0.003 m |
| **road edge (4 m)** | **9.85%** | **3.72 m = 6.21 washboard ridges** | **0.00%, 0.007 m** |
| **shoulder (7 m)** | **7.30%** | **3.28 m = 5.47 ridges** | **0.00%, 0.009 m** |

**Why this matters for feel:** washboard phase is `sin(2*PI*s/0.6 m)`, and washboard is MASKED to
corners and braking zones — precisely where a car is off-centre. So the ripple train was being
scrambled exactly where it lives, jumping several ridges as the car moved laterally. That is a
plausible contributor to C1's long-running *"I can't feel the washboard"* reports, which survived
three revisions of amplitude and filtering work: **the term was there, but its phase was
incoherent across the road.**

The search now expands ring by ring until the answer is **provable** — once the best candidate is
nearer than the distance to the edge of the already-scanned square, nothing unscanned can beat it.
The ring cap is DERIVED from the grid extent, not picked, per the `_mf_peak_u` lesson. Cost, 4
wheels/tick against the 1.84 ms budget: **0.018 ms on the line, 0.046 at the road edge, 0.071 at
the shoulder** — it costs more only where it previously cheated.

**This closes D2's D3/D4 warning at the root.** The two rally-loop centrelines (4000 vs 4320
samples) now agree: **max \|ds\| 4.35 m -> 0.025 m (7.24 ridges -> 0.04), and 2.57% of positions
over half a ridge -> 0.000%.** Varying centreline density is no longer a trap, though C1's
centreline is still not unified with D2's since there is no longer any reason to.

**Verified not to move anything else:** D2's timing probe re-run against its saved baseline is
byte-identical, so lap, sector and split times are untouched. The only other caller is C1's
washboard, which is the intended correction. No A/B toggle for this one — the old path was
measurably wrong, and `washboard_amp` / `roughness_gain` already isolate the affected term.

---

## 2026-08-28 (D2 drive verdict: laps, splits, notes, ghost and the wear line all unchanged — Arc D can now build a road)

**USER DRIVE VERDICT: "all four hold" — D2 ACCEPTED.** Lap timing, sector splits and the
purple/red best-sector flash behave as before on all three circuits; pace notes call the same
corners at the same moments on both routes; the ghost still records and replays; and the wear line
still forms in the same places.

Two refactor phases in a row have now landed with the driver noticing nothing, which is the
intended result both times. **What Arc D actually has after this:** `time_trial.gd`,
`pace_notes.gd` and `wear.gd` no longer know that a road is `r = f(theta)` about the origin, and
`Centreline` handles open topology — so D3 can generate a point-to-point stage without any of them
changing. The probe that mattered was #4 (a synthetic open road: start once, splits in order,
finish TERMINATES the run), because nothing in the shipped game can exercise that path yet.

**Carried forward, unchanged and still open:**
- The centreline `s`-divergence warning for D3/D4 (>0.30 m at 2.57% of positions, worst 4.35 m =
  7.2 washboard wavelengths). C1's roughness centreline is still deliberately NOT unified with
  D2's. **Do not vary centreline density with streaming/LOD without re-driving C1's washboard**,
  or the corrugation moves where the driver learned it.
- `wear._cell()` still maps position to cell by polar radial offset. The general path belongs with
  the first non-polar road, i.e. D3/D7.
- D1's two pre-existing bugs (`sound.gd` hears the rally loop as 40% asphalt; the centre patch has
  two shapes) remain open by design.

---

## 2026-08-28 (D2 — laps, notes and wear come off theta and onto arc length; a latent centreline trap measured)

`time_trial.gd`'s `atan2` crossings and `RMIN`/`RMAX` radius bands are gone, replaced by
**arc-length triggers on a per-circuit `Centreline`**: "did `nearest_point().s` cross this
trigger, travelling forward, since the last tick?" `pace_notes.gd` and `wear.gd` now take their
geometry from the same shared centrelines instead of sampling `theta` themselves. None of the three
knows the road is polar any more, which is the entire point — D3 swaps the road out and they do not
change. **AWAITING DRIVE VERDICT.**

**Probe 1, timing equality — PASS, and stronger than asked.** §5 wanted lap/sector/split times to
match "within one physics tick"; a synthetic kinematic path around all three circuits produced a
**byte-identical event trace** (start, both splits, lap, on every circuit, every lap). The trick
that makes it exact: **split positions are the arc lengths at the OLD theta-thirds, not equal
thirds of the total.** Arc length is not uniform in theta on a winding road, so equal-s splits
would have silently moved every sector boundary — the kind of change nobody notices until a
personal best stops comparing.

**Probes 2 + 3, pace-note and wear-field equality — PASS, bit-identical.** All 15 corners on both
routes (index span, arc position, direction, severity, modifiers) and the whole wear field
(245/1080 tracked samples, plus `_cell(x, z)` over a 1381-hit lattice) are unchanged. The wear
field IS C1's washboard mask, so this also proves the ribbed line did not move.

**Probe 4, open-road behaviour — PASS. This is the one that shows D2 bought something**, since
every road in the game today is a loop and nothing else can exercise it. On a synthetic 1000 m open
centreline: start fires once on entry, splits fire in order at 333/667 m, the finish fires at
1000 m and **the run TERMINATES instead of wrapping** — verified by driving 200 m past the end with
no second run beginning. `Centreline` gained an open topology (`from_points`, and every wrap-around
in build / `point_at` / `nearest_point` is now conditional on `is_loop()`).

**Real bug found by probe 1, worth remembering:** the split triggers fired *never*, because the
port advanced `_prev_s` BEFORE the split check, so `_crossed()` always saw zero travel. The old
detector could sit after its `_prev_theta` update because it read the current angle directly rather
than a crossing. **Porting a level-test to an edge-test moves where in the tick it has to live.**

**MEASURED WARNING for D3/D4 — two centrelines over the same road do NOT agree on `s`.** §6.2 calls
a divergence here "the single most likely way Arc D silently breaks Arc C", so it was measured
rather than assumed. C1's roughness centreline (4000 samples) vs D2's (4320) on the rally loop:

| | value |
|---|---|
| total length | 1290.067717 vs 1290.067853 m — **agree to 0.14 mm** |
| mean \|ds\| over 9000 positions | 0.0295 m (5% of a washboard wavelength) |
| positions off by > 0.30 m (half a ridge) | **2.57%** |
| worst case | **4.35 m = 7.2 ridges**, at (-100.3, -47.7) |

The divergence is **bimodal, not a drift** — nearly all positions agree to millimetres, and a small
minority jump by metres, because `nearest_point` resolves those to a *different segment* depending
on sample density. So the reassuring total length is a trap: it says nothing about local phase.
**C1 is untouched — the roughness centreline was deliberately NOT unified with D2's** — and it must
not be unified without re-driving C1's washboard checklist. **The sharper warning is for D4:** if
streaming or LOD ever varies centreline density, washboard ridges move under the driver at ~2.6% of
the road, and the symptom would be *"the corrugation isn't where I learned it"* with nothing in the
logs.

**Also:** `active_info()` now reports topology and the HUD says **"lap" on a circuit, "run" on a
point-to-point stage** (§5's wording item). Sector splits still derive from the legacy theta-thirds
on the old map; a generated stage gets equal arc-length splits. `wear._cell()` deliberately keeps
its polar radial-offset mapping — the general path belongs with the first non-polar road, and
changing it now would move both the wear line and the washboard for no gain (plan §1.1: the
existing map is the preserved calibration bed).

---

## 2026-08-27 (D1 drive verdict: nothing moved — the ground map is in, and Arc D's foundation is verified)

**USER DRIVE VERDICT: "goood all four hold" — D1 ACCEPTED.** All four checklist items pass on the
shipped build: all three circuits feel identical, skid marks still appear only on asphalt, tyre
audio still changes on the same lines, the wear line still darkens and still adds grip on the rally
loop, and dust plumes / gravel particles / asphalt smoke all still trigger on the same surfaces.

This is the verdict a refactor phase wants and it is worth stating plainly: **the driver could not
tell the ground map was there, which is exactly the pass condition.** D1's golden-equality probe
already proved byte-identical classification over 6608 points (SHA-256 `80bffdd150893337…`); the
drive confirms the same thing through the only instrument that can judge feel. Grip, surface
effects, audio switching and the M6 wear line are now all downstream of one authority
(`scripts/ground_map.gd`) instead of four independent surface decisions, at a measured cost of
0.153 ms/tick against the 1.84 ms baseline.

**Still open, and deliberately so** — both surfaced by D1's probe 2 and left unfixed because a feel
change must not hide inside a refactor (full detail in the 2026-08-24 entry below):
- `sound.gd` hears the rally loop as **40% asphalt** (1504/1504 gravel points), because its
  `(grip-1.0)/0.25` split is only exact at `dirt_grip = 1.0` and the value is now 1.1. Symptom to
  listen for: **an asphalt squeal underneath a gravel slide, and gravel rumble 28% too quiet.**
- The centre patch has **two shapes** — euclidean for grip, chebyshev for the roughness exclusion —
  disagreeing on 392/6608 points, so roughness is damped in the square's corners for no reason the
  grip model knows about.
Each wants its own phase with a drive test. Neither blocks D2.

**Arc D's foundation is now verified**, which is what D2 (timing, notes and wear re-parameterised
onto arc length) builds on.

---

## 2026-08-27 (B5 §8 driven — Arc B CLOSES; and the C2 steering spike diagnosed, fixed, and two theories killed)

### B5 §8 end-to-end drive-through — Arc B is done

User drove the whole checklist. **Items 1, 2, 5, 6, 7 pass outright** (cold-start ritual and
restart, launch assist, money-shift guard, asphalt ring, `[P]` puncture, damage, ghost, sector
splits, pace notes, wear line, every toggle). **Item 3 passes with notes; item 4 FAILS.** Arc B
closes on that, but the drive-through earned its keep — it turned up four separate things:

- **NOT a regression — the 259 km/h baseline was stale. Measured and closed the same day** (see
  the dedicated entry below): the car does **237 km/h** at stock torque with roughness ON or OFF,
  and 267 at max torque. The user's 236 and 267 both reproduce exactly.
- **FAIL, item 4 — "i dont think it changed, hard to tell" on the diff presets.** This is a
  REGRESSION: A3 was drive-verified on this exact test (2026-08-05, "feels good") and the presets
  were kept deliberately as a permanent A/B tool. Something since then masks axle-locking
  character. Grep `[1]/[2]/[3]` and `apply_diff_preset` when picking this up.
- **Handling notes, explicitly DEFERRED by the user to a future session — a note, not a bug
  report:** AWD **"seems too slippery - too easy to get into oversteer AND understeer"**; RWD
  **"constantly oversteers"**; the car **"feels too light, too easy to lose control for a 4wd"**.
  Lap times are close to the pre-plan ghost, so pace is intact — this is controllability, not speed.
  Worth checking against the 1 kN-scale one-tick Fz steps documented below, which would make grip
  genuinely unpredictable.
- **Stage request (M6 / Arc D):** widen the band of full-traction surface beyond the track edge so
  running a little wide does not instantly throw the car off; would also help the tight hairpins.

### The 259 km/h top-speed "regression" was a stale baseline, not a regression

The user spotted it: *"with max torque and other settings on default it hit 267 km/h when I tested
it now — but 236 km/h with default torque."* Measured on the drag strip, terminal velocity in 6th,
starting already rolling so it converges inside the strip:

| peak_torque | roughness_gain | terminal speed in 6th |
|---|---|---|
| 500 (stock) | 0.0 | **237.4 km/h** |
| 500 (stock) | 1.0 | **237.5 km/h** |
| 1500 (max) | 0.0 | 267.5 km/h |
| 1500 (max) | 1.0 | 267.5 km/h |

**Both of the user's readings reproduce exactly, and roughness costs 0.1 km/h — i.e. nothing.**
C1, the 4.5x broadband recalibration and D1's classification are all exonerated in one run; none of
the three suspects listed earlier in this entry survives.

**Where 259 came from: it is a Phase 0 number (2026-08-02) that was never re-baselined.** It first
appears in the initial repository snapshot and got carried forward through every later checklist as
"the baseline". Two days after it was taken, **A2 raised motoring friction to competition-spec
25/90 N·m** (2026-08-04) to fix "engine braking too weak in 3rd" — a deliberate, drive-verified
change ("engine braking good now, feels comfortable"). Motoring friction subtracts directly from
drive force at high rpm, and at ~6200 rpm in 6th it now eats ~80 N·m of the ~455 available, so the
drag-limited top speed necessarily fell. Everything after it (M7 tyre model, B1 suspension, the
load-sensitive grip work) pushes the same way.

**Note the gearing ceiling for orientation: 275.2 km/h** (0.86 x 3.9 through a 0.34 m wheel at
7200 rpm). Stock torque is drag-limited well below it; max torque gets within 8 km/h of it, which
is why tripling torque buys only 30 km/h. The car's own `top_speed_kmh()` solver — which graduates
the speedometers — lands on the measured figure, so the dial has been right all along; only the
documentation was stale. **Every doc reference re-baselined to 237 km/h** (drivetrain plan Phase 0
and §8, `PROMPT-arc-d-stages.md`, ROADMAP).

### C2 — the steering spike was NOT what either theory said

**Drive verdict: gravel vs tarmac clearly differ (PASS)** — the 16 deg / 9 deg peak slip angles
read as intended. **The wash-out cue is UNCONFIRMED**, which is the phase's whole point, so **C2 is
not done.** And a real artefact: *"steering jumps to ~15 in each direction for a split second when
turning, or when going straight into a turn doing nothing, before correcting to an opposite lower
value, 3-10 usually."*

**Two plausible theories were both WRONG, and a probe killed them — do not re-chase these:**
1. *"`_apply_arb()` bails when either wheel of a pair lifts, snapping the Fz split"* (the lead
   recorded but not pursued in the 2026-08-25 entry below). Measured: **contact gain/loss coincides
   with only 0.2% of large jumps.** Also note `_apply_arb`'s existing `clampf(t, -a.Fz, b.Fz)`
   already drives the transfer smoothly to zero as a wheel unloads, so the early return is
   redundant rather than harmful.
2. *"an airborne front wheel silently drops out of the `_sat_moment` sum"* — same 0.2%, same
   verdict.

**What it actually is: vertical load stepping by kN in a single tick while the tyre never leaves
the ground.** Measured over 4802 ticks of the rally loop: the raw rack torque jumps >3 N.m on
**22.9% of ticks**, and **99.9% of those coincide with an Fz step over 1 kN**. The worst single
event, with both front wheels marked `GND` throughout:

```
torque +0.00 -> -29.70 N.m in one tick
w0 GND Fz 6991 (d +6991)  util 0.94  aRel +1.78 deg  slip +2.30 deg
w1 GND Fz 7441 (d +7441)  util 0.95  aRel +1.69 deg  slip +2.23 deg
```

Slip angles are small and steady, so this is **not** a slip-angle or relaxation transient — it is
purely `Fz = max(spring + damper, 0)` riding its zero floor and slamming off it, driven by C1's
road-aware damper term.

**Fix: the reported signal now goes through the steering system's own inertia.** A column, rack and
pair of arms cannot follow an 8 ms load spike — that is a tiny angular impulse, not a jolt — and we
were reporting the raw per-tick tyre moment with no filtering whatsoever. `steer_filter_tau`
(0.04 s, Tab row "Steer response", 0 = RAW for A/B) is a first-order lag, so **steady cornering
torque passes through untouched while impulses are killed**. Same probe after:

| | jumps >3 N.m | sign FLIPPED | worst jump |
|---|---|---|---|
| raw | 22.9% of ticks | 21.8% | 29.70 N.m |
| filtered | **4.2%** | **0.0%** | **11.02 N.m** |

**The sign reversal — the exact thing the user described — goes to zero.** The survivors still
correlate 100% with real Fz steps, which is correct: a genuinely large load change SHOULD reach
your hands. **The load steps themselves are deliberately NOT suppressed** — they are real, they are
shared with the "body jumps at max slider settings" report, and they are a candidate for the AWD
controllability note above. Panel: 97 rows, 97 HELP.

- **Still open on C2:** the wash-out cue, and *"very hard to get out of an oversteer when the
  wheels are hot"* — start at M7's `overheat_grip` (0.85) compounding with B4's post-peak lateral
  shape (`cy_gravel`).

## 2026-08-25 (SECOND attempt at the slide-stop jerk - the first fix was real but not it; found a stale relaxed slip angle)

The binary-force-switch fix below did NOT resolve the report - user confirmed *"the jerking bug is
not fixed as of now."* Went back with the user for a better description: happens on **both** the
dirt circle and the rally loop/asphalt (rules out anything terrain-specific - kerbs, camber,
washboard), and feels like *"a force pushes the car in the opposite direction of the slide, like a
spring."* Default car (auto clutch, AWD).

**Found a second, real mechanism, and it matches "like a spring" almost exactly.** B4's relaxation
length (`alpha_rel`, `sigma_lat`) is deliberately RATE-limited **per distance rolled**, not per
time - documented and correct for how a real tyre carcass twists in. But at the tail of a slide the
car's speed collapses toward zero while it is *still rotating fast*, so distance-rolled nearly
stops even though the true slip angle is changing quickly - `alpha_rel` gets stuck.

Measured with a scripted slide-then-countersteer on FLAT ground (dirt circle, no terrain
involved): at the moment the car is essentially stopped (v = 0.2 m/s), the TRUE front-wheel slip
angle had already unwound to **6 deg**, but the RELAXED angle the tyre force actually uses was
still sitting at **45 deg** - a stale value from ~1.5 s earlier, well past the tyre's peak grip
angle. Because Magic Formula force depends only on angle, not on how fast the tyre is actually
moving, that stale 45 deg commanded close to full lateral grip (`util` pinned at 1.00) on a wheel
carrying almost no speed to justify it - a real spring-back force, aimed opposite the slide (that
is the geometric meaning of "relaxing" back toward zero), applied at a moment the driver already
felt the car had stopped sliding.

**Fix:** lateral (slip-angle) force now fades to zero as the wheel's own ground speed drops below
`LOW_SPEED_LAT_FLOOR` (1.2 m/s) - a physical floor, not a hack: slip angle is fundamentally a rate
quantity, and a tyre that is not rolling has no rate left to generate a cornering force from,
however stale or fresh the number sitting in `alpha_rel` is. Verified on the same scripted repro:
utilisation at the near-stop moment drops from **1.00 to 0.21** - the phantom force is mostly gone
exactly where it was diagnosed. The gate only engages in the last ~1 m/s before a stop, so it
changes nothing about how a slide FEELS while it is still happening - B4's relaxation lag during an
active slide is untouched.

**Honesty about verification, per the project's own rule (`CLAUDE.md`): this is NOT confirmed to
fix the reported feel.** The countersteer repro shows the mechanism and its mitigation cleanly, but
(unlike the VM_BAND fix below, which had a crisp single-tick before/after on the exact same
scenario) it did not produce an equally clean before/after on the whole-car velocity trace - the
scripted repro may not be hitting the same conditions as an actual drive. **Please test again and
say whether this one lands.** If it does not, the next lead worth chasing (found but NOT pursued
this session, to avoid guessing a third time without evidence): `_apply_arb()` skips load transfer
entirely the instant either wheel of a pair loses contact (`if not (a.contact and b.contact):
return`), which snaps that axle's Fz split back to the un-transferred value in one tick when a
wheel goes briefly airborne under hard weight transfer - plausible on any surface, not reproduced
cleanly here because the synthetic test that found airborne wheels also had bad spawn-orientation
artifacts on sloped terrain that make its numbers untrustworthy.

## 2026-08-25 (fixed: hard jerk coming to a stop during a slide — a binary force switch, not a snap in the model)

Drive report: *"the car jerks really hard when coming to a stop during a slide."* Real bug, in the
gross-sliding block of the friction ellipse (A5): once a tyre is saturated past the ellipse
(`e > 1`), its force is blended away from the raw two-curve Magic Formula result and toward a force
that opposes the contact patch's actual slip VELOCITY - physically correct, and it is what makes a
locked rear axle let go on its own. That blend was gated by `if vm > 0.2:` where `vm` is the slip
speed magnitude: above 0.2 m/s, full physical-direction force; at or below, an instant, complete
switch back to the raw ellipse-scaled force. **A slide ending is exactly a wheel's `vm` decaying
toward zero**, so every wheel crossed this line once, right as the car settled - the symptom's own
words, "coming to a stop during a slide," describe the crossing exactly.

Measured the size of the switch directly, headless (a standalone car over a flat floor, braked
hard through a 13 m/s mostly-sideways slide, same seed before and after): at the instant `vm`
ticked below 0.2, front-R went from **(-2432, 1557) N to (-2041, 1973) N in one 120 Hz physics
tick** - an 11 degree, ~570 N snap in the force actually applied to the chassis, and all four
wheels take their own such snap at their own moment as the slide runs out (front-L 249 N, rear-R
207 N, rear-L 16 N in this run), so the car takes several of these in quick succession right at the
end - which is what a slide-to-stop looks like from the driver's seat as one hard jerk, not four.

Fix: the binary gate is gone. `vm_gate := clampf(vm / VM_BAND, 0.0, 1.0)` (new `VM_BAND = 0.4`)
fades the SAME blend continuously to zero as the patch actually stops sliding, instead of cutting
it. Re-measured on the identical scenario: the same four crossings now move the applied force by
**9 N, 37 N, 25 N and 80 N** - a 6-26x reduction, and nothing changes for a wheel that is still
genuinely sliding (`vm` well above `VM_BAND`), where `vm_gate` is already 1 and the blend behaves
exactly as before. The division `vsx/vm, vsy/vm` that gives the slip direction still guards against
literal `vm == 0` (`if vm > 0.001`), but its result is now weighted toward zero by `vm_gate` well
before it gets there, so the guard threshold itself is no longer where the car feels anything.

Reproduced and verified with a temporary standalone probe (car + flat floor, no World/stage needed)
that read `_brake_pedal`/`Input.action_press("brake")` directly and logged Fx/Fy at the exact
before/after tick of each wheel's crossing; removed once the fix was confirmed. `stability_assist`
(default OFF) was ruled out as a contributor - it is gated on speed above `slip_ref_speed` (2 m/s)
and never touched in this scenario.

**Housekeeping, not a fix:** while diagnosing this, also read the earlier stall/restart entry -
`a7d849f`, *"A stalled engine can be restarted again, and stalls far less often"* - which had
already landed (and the user separately confirmed: *"good the change works"*) for the anti-stall/
ignition/bump-start bug reported alongside this one. Nothing further was needed there.

## 2026-08-24 (D1 — one authority for what the ground is; two surface bugs surfaced, neither fixed)

Arc D opens. `scripts/ground_map.gd` is now the single answer to "what is the ground at (x, z)?" —
`sample()` returns surface / road_class / deformable / grip / colour / audio, composed of **layers
resolved in priority order**, each a pure function of position. `stage.grip_at`, `is_tarmac_at`,
`deformable_patch_factor` and `_surface_color` are now one-line delegations; `roughness.gd`'s
`road_class_at` and `effects.gd`'s tarmac gate read the map. **Nothing about the car changed, and
that was the hard part** — the phase's success condition is that nothing moves.

**Probe 1, golden equality — THE phase.** 6608 lattice points spanning all four surfaces, both
circuit shoulders (radial sweeps at 1 m steps across each edge), the drag strip to its far end and
the centre patch past its blend. Captured from the unmodified build first, then re-run on the
shipped build: **byte-identical, SHA-256 `80bffdd150893337…`**, across grip, tarmac classification,
patch factor AND vertex colour. Surface census: 4182 grass / 1504 dirt / 922 asphalt.
The probe is kept at `scripts/probe_ground_lattice.gd` (not wired; wiring instructions in its
header) because **D5 reuses it verbatim** to prove the calibration bed rebuilds bit-identically
after an area transition.

**Probe 2, consumer agreement — two pre-existing bugs found. NEITHER IS FIXED**, because a feel
change hidden inside a refactor is exactly what this phase must not do. Both are recorded here so
the next session finds them by symptom:

1. **"The rally loop plays a tarmac squeal when you slide, and the gravel rumble is too quiet."**
   `sound.gd`'s tyre-audio split is `asph = (grip - 1.0) / 0.25`, which reads **0.400 on every
   gravel point — 1504 of 1504 dirt samples**, i.e. the audio hears the rally loop as 40% asphalt.
   That drives two things: the asphalt squeal layer plays at 40% strength while sliding on gravel
   (`squeal_level = tv * asph`), and the gravel rumble is cut 28% (`* (1.0 - 0.7 * asph)`).
   **Cause is drift, not the formula:** the `/0.25` divisor is exact when `dirt_grip = 1.0`, which
   is what `docs/ROADMAP.md` still documents — but `dirt_grip` is **1.1** in code. The moment that
   value moved, the split stopped landing on zero. Fixing it is a real audio change and wants a
   drive test, so it is left alone and `sound.gd` carries a comment saying why.
2. **The centre patch has two different shapes.** `grip_at` decides PATCH with a **euclidean**
   radius test (`r < 75`); `deformable_patch_factor` — which C1 uses to suppress the roughness
   field — uses a **chebyshev** one (square, blended 75→93). They disagree on **392 of 6608
   points**, e.g. `(-84, -84)`: grip says grass, the patch factor says 0.5 (half-suppressed
   roughness). So there is a ring of ground in the square's corners where the roughness field is
   damped for no reason the grip model knows about. Both shapes preserved exactly.

`effects.gd`'s gate was the third suspect and it is **clean**: its retired `asphalt_grip = 1.2`
threshold agreed with the surface test on **0 disagreements / 6608 points**, so switching it to the
map was a measured no-op. The export is gone; the gate is now a class, not a number.

**Probe 3, cost — and it changed a decision.** Measured 52.8 classifier calls per physics tick
(min 1, max 74) with the car settled and effects running. Per call: `ground_map.grip_at` **2.90 µs**,
`stage.grip_at` (through the delegation) **3.81 µs**, `sample()` **9.22 µs**. So the shipped scalar
path costs **0.153 ms/tick = 8.3% of the 1.84 ms baseline**, of which the refactor's own share is
only the extra call hop (~0.9 µs × 52.8 ≈ **0.048 ms/tick, ~2.6%**) — the trig was always there.
**§5 specifies `grip_at` as a delegation to `sample().grip`; it is a delegation to
`ground_map.grip_at()` instead**, because `sample()` builds a Dictionary the caller throws away and
routing everything through it would cost **0.487 ms/tick — 26.5% of the whole physics budget**.
Same classifier, same values (byte-identical), one third the cost. `sample()` remains the API for
consumers that genuinely want several fields.
**Budget note for D4:** C1.0's centreline already costs 1.05 ms/tick. Ground map + centreline is
now ~1.2 ms against a 1.84 ms baseline, so streaming arrives with less headroom than Arc D assumed.

**Godot gotcha that cost a build:** a NEW `class_name` script is not resolvable until the global
class cache is rebuilt — `GroundMap.new()` failed with *"Nonexistent function 'new' in base
'GDScript'"* even though the file parsed. This project never opens the editor, so the cache only
refreshes on `godot --headless --path . --import`. Added to `CLAUDE.md`.

---

## 2026-08-24 (fixed: the engine dies and NOTHING starts it again - no ignition, no bump start)

Drive report: *"when having manual clutch off, sometimes the car still stalls - even with anti stall
on - and the bug is that it doesn't turn on when doing bump starts or when pressing ignition (and
because there is no manual clutch there is no holding it with that option) so it makes it so that on
default start settings there is no way to reignite the engine after stalling."* Both halves are real
and they are different bugs. **Nothing in this file mentioned stalling before today** - grep
`_stalled`, `_dead_t`, `w_stall`.

**The soft-lock: `_stalled` described the SETTINGS, not the engine.** Entry required
`manual_clutch and not anti_stall`, so on the default car (auto clutch, anti-stall ON) the flag
could never be set - while the crank could still reach zero, because nothing else stopped it. And
every restart route sits behind that flag: `[I]`, the 0.5 s clutch-hold starter, and the bump-start
catch. Measured on the default car with the engine at **0.0 rpm**: `[I]` did nothing, a **40 km/h
bump start in gear** did nothing, neutral + `[I]` did nothing, coasting did nothing. The HUD's
`** STALLED - [I] ignition **` line is also behind the same flag, so the driver was not even told
what had happened. `_stalled` is now a statement about the engine - below the firing floor
`_engine_torque()` returns zero and motoring friction only drags the crank further down, so it is
dead however it got there - and `[I]` fires whenever the engine is not turning over rather than only
when the flag happens to be set.

**Why it was only "sometimes", which is the useful part to remember.** Combustion torque decays
through the intake lag (`intake_tau` 0.07 s) rather than vanishing, so a crank flicked briefly under
the floor can still pick itself up on the residual charge, and usually does. Only a *sustained* dip
is fatal. So the stall test has a **dwell of `intake_tau * 3` (0.21 s)** - long enough to keep every
self-recovery that already worked, short enough that a genuinely dead engine is admitted quickly.
Proof it matters: a hard brake to a stop in 3rd dips to **430.8 rpm, below the 500 rpm floor**, and
recovers on its own with no stall declared.

**Two routes dragged the crank under the floor even with anti-stall ON, and both were in the
locked-clutch follow.**

1. **Selecting reverse while still rolling forwards** - `omega_gb` goes negative, and the follow
   `_omega_e = clampf(omega_gb, 0.0, ...)` clamped the crank to **zero in a single tick**. The
   "follow hit a physical limit -> plates must slip" test was written *after* the assignment, so it
   noticed only once the engine was already dead. Measured **2658.4 -> 0.0 rpm**. The follow is now
   tested before it is taken.
2. **Hitting something solid while the plates are locked** - the lock slaves the crank straight to a
   stopped wheel, and the clutch travels at pedal rate (`CLUTCH_OUT_RATE` 25/s, ~40 ms), which at
   120 Hz is far too slow to save it. Measured **2517.2 -> 31.0 rpm**. Anti-stall (and any auto
   clutch, which is always clamped) now **opens the plates rather than letting them drag the crank
   below its firing speed** - which is what a real anti-stall is for.

| trial (default car) | min rpm before | min rpm after |
|---|---|---|
| wall impact while plates locked | 31.0 | **971.2** |
| reverse engaged while rolling forward | 0.0 | **929.5** |
| handbrake at walking pace in gear | 886.3 | 886.3 (was already safe) |

**Every recovery route now works, each tested from a fresh dead engine.** Default car (auto clutch,
anti-stall ON): no input at all -> re-fires; `[I]` -> re-fires; rolling in gear -> re-fires. Hardcore
(manual clutch, anti-stall OFF): clutch held -> starter fires; in gear rolling with the clutch out ->
bump start catches at **2277 rpm**; `[I]` -> re-fires. **With an auto clutch, anti-stall now re-fires
the engine about half a second after it dies instead of stranding the driver** - there is no clutch
pedal to hold, so that recovery has to be the car's job.

**No spurious stalls.** Six driving phases (idle in gear, full throttle up through the box, hard
brake to a stop in gear, standing start, handbrake turn, coasting in neutral): **0 stalled frames**,
lowest rpm seen 430.8.

**NOT verified: feel.** Whether a stall now reads as dramatic-but-recoverable, or whether the 0.5 s
auto re-fire is too eager, needs driving. The hardcore config is unchanged in intent: you can still
genuinely kill it and have to bump start.

**Housekeeping:** a parallel session's `commit -a` swept the temporary probe for this bug into commit
`9073979` ("Broadband roughness was 4.5x too quiet") and pushed it; this commit removes it. Second
time this week - see the note under 2026-08-19.

## 2026-08-20 (fixed: dust born on grass turned white the moment you reached tarmac)

Drive report: *"it should also be given color on birth and not change every surface change after
birth - so if it starts green from grass it shouldn't turn white when I hit the asphalt - only the
new ones should be white"*, plus *"on grass it changes, on the rally loop it changes also and also
on asphalt, but on the dirt circle it doesn't change."* **Two separate defects, and the second
sentence is the tell for both.** This is the DIRT/DUST PLUMES and the DIRT/GRAVEL PARTICLES - the
two surface-tinted layers. ASPHALT SMOKE has a fixed white-grey and was never involved.

**1. A particle could not keep the colour it was born with, because it never owned one.**
`ParticleProcessMaterial.color` is a uniform that the particle process shader re-reads **every
frame**, so writing it re-tints every particle already in the air. Measured, because it is not at
all obvious and three plausible escapes all fail: with `color_ramp` (delta 0.54), with `alpha_curve`
instead (0.58), with **no** over-life ramp at all (0.60), and even with a per-particle
`emission_color_texture` whose colours were swapped while emission was OFF (live particles went
green -> red anyway). **There is no way to bake a colour into one particle of a shared emitter** -
the colour belongs to the emitter, not the particle.

So a tinted layer now gets **several emitters per wheel, each holding ONE frozen colour**. A new
ground colour hands over to a different emitter; the retired one just stops emitting and its
particles live out their lifetime in the colour they were born with. `_pick_slot()` prefers an
emitter *already* holding that colour, so grass -> dirt -> grass reuses the green one and never cuts
a cloud short. The count is derived, not picked: a retired emitter must not be wanted again until
its last particle has died, so `gens = ceil(life / tint_hold)`, clamped 2..4 - plume (life 4.6 s)
gets 3, gravel (0.55 s) gets 2, smoke (untinted) stays at 1.

Proof, both clouds on screen at once: a cloud laid down as green, then the ground colour switched to
white and emission moved a few metres sideways - **old cloud (0.34, 0.76, 0.26) still green, new
cloud (0.80, 0.68, 0.55) white**, with `gen0 emitting=false colour=(0.12,0.80,0.16)` and
`gen1 emitting=true colour=(0.95,0.95,0.97)`.

Also removed the sharpest edge of the same bug: winding a plume down over tarmac passed
`Color.WHITE` as its colour, which - being a live uniform - flashed the **whole fading cloud** white
in one frame. Both branches now sample the real ground colour; dust is the colour of the ground it
was lifted off, wherever the car happens to be.

**2. `_surface_color()` did not know the dirt circle existed.** It blends grass -> road -> asphalt
-> drag strip and had **no term for the centre deformable patch**, even though `grip_at()` has
always had one. So across the whole skid-pad it returned plain `grass_color`, and dust kicked up on
the dirt circle was tinted **green** - and, because the value was constant over the entire patch, it
was also the one place the colour never changed in flight, which is exactly what the report says.
Now blended through `deformable_patch_factor()` (the same query C1 uses, so the patch's extent stays
defined in one place). Measured `ground_color()`, before -> after:

| | before | after |
|---|---|---|
| dirt circle centre | (0.496, 0.496, 0.334) — *identical to grass* | **(0.694, 0.532, 0.334)** |
| rally loop | (0.640, 0.577, 0.460) | unchanged |
| grass | (0.496, 0.496, 0.334) | unchanged |
| asphalt ring | (0.298, 0.298, 0.325) | unchanged |

`terrain.gd` still owns that colour; `world.gd` pushes `patch.dirt_color` into `stage.patch_color`
at wiring time so the two cannot drift apart. **Do not re-tune it in `stage.gd`.**

**Cost — the extra emitters are close to free, which is the surprise worth recording.** Worst case
(all four wheels emitting plume AND gravel, ground colour flipped every 1.5 s to force a handover
every time): emitters **12 -> 24**, particle slots **1920 -> 4120**, but draw calls **1452 -> 1463
(+11)** and primitives **3,050,156 -> 3,054,481 (+4.3k)**, with process ms **18.20 -> 18.09**
(inside the run-to-run spread) and FPS pinned at 60 both. A retired emitter that is not emitting and
has no live particles costs essentially nothing, so the cost tracks *colours actually in flight*,
not the number of emitters allocated. Do not "optimise" this back to one emitter per wheel; that is
the bug.

**NOT verified: how it looks while driving.** Tunables are `tint_bin` (0.10 - the RGB distance at
which a colour earns its own emitter) and `tint_hold` (1.6 s).

## 2026-08-19 (C1 revision: washboard enveloping back to the contact patch — "still can't feel it above 20 km/h"; C1 ACCEPTED)

Recorded late — this shipped as `d43713b` and was never written up.

**Symptom:** after the 2026-08-15 revision below, washboard *still* could not be seen or felt above
~20 km/h on the rally loop. **Cause: the swept-footprint filter from that revision was the wrong
call.** Physical tyre enveloping depends on the CONTACT PATCH and is speed-independent — a real
tyre on a 0.6 m ripple follows it at any speed, because 0.6 m is three times its contact length.
Folding the per-tick swept distance into the footprint low-passed the road *by speed* and cost
**74% of the ridge amplitude at 100 km/h** (transmission 82/66/49/26/9% at 0/30/60/100/150 km/h):
a numerical anti-aliasing fix applied as though it were physics, which deleted the feature exactly
where it matters most.

Sampling once per tick is a real limit, but **only past Nyquist**. One wavelength needs two
samples, so filtering now begins only when a tick travels more than half a wavelength — about
**130 km/h at 120 Hz on 0.6 m corrugation**, well above rally-loop corner speeds, where a 0.6 m
ripple still gets **4.3 samples per wavelength at 60 km/h**. Below that threshold the profile is
untouched: **transmission at 60 km/h goes 49% → 83%.**

**USER DRIVE VERDICT 2026-08-24: C1 ACCEPTED.** Arc C's roughness work is drive-verified and Arc D
is unblocked. Note for anyone re-opening this: the accepted build is the contact-patch footprint
plus `damper_reads_road`, not the swept-strip version described in the 2026-08-15 entry below.

---

## 2026-08-19 (fixed: whole dirt tiles go DARK BROWN when they load — a backwards mesh winding)

Drive report: *"the dirt tiles/squares still have the rendering issue where unloaded tiles are much
lighter than loaded ones... whole tiles change color when rendered, from dark brown to light
brown... not talking about the color of berm or ruts, just the color of the dirt in general."*
The user's own hunch — *"maybe this issue is similar to godot's texture flipping we had in the
beginning"* — was exactly right, and is the fastest route to this class of bug.

**`_build_plane()` wound the shared tile mesh back-to-front, so the top of every live tile was its
BACK face.** The shader runs `render_mode cull_disabled`, so nothing went invisible — instead Godot
negates `NORMAL` on back faces, which turned the vertex shader's carefully-built up-normal into a
*down*-normal. `N·L` against a sun at −72° then contributes **nothing**, so every loaded tile was
lit by **ambient sky only**: dark brown, hard-edged, sitting inside a field of correctly-wound
(PlaneMesh) flat squares in full sun. **`cull_disabled` is what hid this for so long** — with
normal culling it would have shown up as the obvious "half invisible / upside-down" symptom the M5
stage mesh had, and been fixed the same day.

Measured from a top-down capture over **undug** ground (`dug: 0`), 2×2 live tiles surrounded by
flat squares:

| | live tile | flat square |
|---|---|---|
| before | (0.184, 0.153, 0.122) | (0.753, 0.565, 0.365) |
| after | **(0.753, 0.565, 0.365)** | (0.753, 0.565, 0.365) |

Byte-identical after the flip. Note the before-ratio is **4.1 / 3.7 / 3.0 per channel, not a flat
scale** — the dark side is relatively *bluer*, which is the signature of ambient-sky-only lighting
and is what pointed at `N·L` rather than at albedo.

**How it was attributed, in three controls** (worth copying for the next "why is this surface the
wrong colour"): forcing `ALBEDO = dirt` unconditionally **did not change either side** → not the
colour mix; disabling the sun's shadows *and* the tiles' `cast_shadow` changed **nothing** → not
shadowing; `ALBEDO = FRONT_FACING ? green : red` rendered **live tiles RED and flat squares GREEN**
→ winding, conclusively.

**Watch for the recurrence:** any new mesh built by hand for this shader must put its top face
front. `cull_disabled` means a regression will not look like a hole — it will look like *this*, a
whole surface dropping to roughly a third of its brightness and going blue-ish.

## 2026-08-19 (also fixed, but NOT the reported symptom: the ruts you dug vanish when you drive away)

**Read the entry above first — that was the bug the user was actually reporting.** This one is real
and was fixed on the way to it (user confirmed: *"now they do stay in view"*), but it is a separate
defect and diagnosing the report as this one cost a pass. The lesson for next time: *"tiles are
lighter"* meant whole tiles, uniformly — a **lighting** claim. Ruts and berms were explicitly not
what was being described. **Photograph the thing before theorising about the shader maths**; one
top-down capture over undug ground would have separated these two in the first five minutes.

Symptom in driving words: **the ruts and berms you just dug vanish the moment you drive away from
them**, and re-appear when you come back within 36 m. **Rendering only. `t.heights`, the
HeightMapShape collider and the whole Bekker dig model were correct throughout and were not
touched.**

**The centre patch draws its ground two ways and swaps between them by distance.** Within
`unload_radius` (36 m) a tile is live: its own tessellated mesh, its own material, its own
`_tn x _tn` height texture that the wheels rewrite as they dig. Beyond it, the tile is freed and a
flat square takes over. Every one of those 169 squares shared **ONE material pointing at ONE 2x2
texture filled at `bed_height`** — so `vh == bed`, `depth == 0`, and every unloaded square rendered
as **pure `dirt_color`, the lightest value the shader can produce**. Measured on a 10.5 cm rut:
loaded albedo luma **0.245**, unloaded luma **0.502** — a **2.05x brightness step** at the boundary.
Driving away from a rut visually erased it; driving back re-materialised it at 36 m.

**A wrong conclusion recorded on purpose, because the reasoning looked airtight.** This entry
originally claimed undriven ground had no seam, on the grounds that both paths encode pristine
ground as the identical quantised constant (0.1482 m through RGBA8) and both *compute* the same up
normal. Both halves are true and the conclusion was still wrong: the live tile's computed normal
was being **negated by the back-face rule** after the shader had produced it (see the entry above).
**Reading the shader tells you what it computes, not what the rasteriser does with it.**

**The half that is easy to miss: the flat square has 4 vertices.** The shader read the height in
`vertex()` and passed it to `fragment()` as a varying, so colour resolution was the MESH's
resolution. Handing each square its own height texture — the obvious fix — would still have shown
nothing, because 4 corners cannot carry a rut. So the height is now read **per pixel in
`fragment()`**: rut colour is set by the texture, not by how finely the mesh is divided, and the
two paths land on byte-identical colour (rut 0.245/0.245, berm 0.777/0.777 luma).

**What was built.** A released tile no longer throws its visual state away: it hands its heights
*and its height texture* to a `Rut` record, and its square switches to its own material bound to
that texture plus a 32-cell mesh (`flat_vis_cells`, snapped to an exact divisor of `tile_cells` so
the visual's nodes land on tile nodes and the meshes still meet at borders). **Ground that was
never dug keeps the one shared pristine material and its 2-triangle quad**, so undriven field costs
nothing. Reloading a tile now reuses the persisted `Image`/`ImageTexture` instead of re-running a
4,225-pixel `set_pixel` loop. Two smaller bugs fell out on the way: `_mirror()` never marked the
neighbour `dug`, so a tile whose only deformation was a mirrored border row lost it on unload; and
the height sampler was `repeat`-wrapping, so a tile's left edge blended with its own right edge
12 m away — a phantom half-strength rut line at borders. Sampler is now `repeat_disable`.

**Cost, measured on `[J]`** — parked on the dirt circle, whole corridor rutted (34 dug tiles),
whole field on screen, car frozen so the live-tile set is identical (5 tiles) run to run:

| | before | after |
|---|---|---|
| draw calls | 1436 | **1540** (+104) |
| primitives | 3,045,200 | **3,262,084** (+7.1%) |
| process ms | 34.28 (32.9-35.2 over 5 runs) | 34.95 (34.6-35.2) |
| FPS | 37.1 | **35.5** (mean of 3 back-to-back runs each) |
| triangles on the unloaded field | 338 | 69,902 |

**The geometry is not what costs — grep this before "optimising" it by lowering
`flat_vis_cells`.** Forcing the dug squares back to 2 triangles (542 total instead of 69,902)
measured the *same* frame rate. The whole +104 is **draw calls**: ~3 per dug square, i.e. the main
pass plus two shadow splits. The lever that actually works is `cast_shadow` — switching it off on
the flat squares put draw calls at **1432, below the baseline**. It was left ON deliberately: a
rut that self-shadows while loaded and stops when it unloads is the same class of boundary
divergence this entry exists to remove, and 4% of draw calls is not worth reintroducing it. If the
frame-rate hunt needs it back, that is where it is.

**Also worth grepping: an alarming "60 -> 52 FPS" reading here was a measurement artifact.** The
baseline had been captured with a different probe configuration (car not frozen, so it settled onto
a different set of live tiles and pointed the camera somewhere cheaper). Re-baselined with the car
frozen, before and after sit inside each other's run-to-run spread. Pin the car before trusting any
A/B on this patch.

**NOT verified: appearance.** Godot's `--headless` runs a dummy renderer — `ImageTexture.update()`
does not even round-trip through `get_image()` there — so every number above is texture content and
counters, not pixels. Needs a drive on the dirt circle.

**Housekeeping:** this `terrain.gd` change was swept into commit `09d0a7b` ("Measure the grip
channel") by a parallel session's `commit -a` while it was still in progress, and pushed there. The
code in that commit is the finished, verified fix; only its attribution is wrong.

## 2026-08-15 (measured: washboard DOES cost grip — the tyre is airborne 30-43% of the time)

Drive report: *"the C1 roughness is felt at the wheels, but the suspension eats it completely
above 20 km/h."* **The body not responding is correct and is not a bug.** Above resonance a
base-excited spring-mass transmits about `2*zeta/r`; with the body at 1.4 Hz, zeta 0.55 and 0.6 m
corrugation that is **17% at 20 km/h, 8% at 40, 5.5% at 60, 3.3% at 100** — the reported ~20 km/h
threshold is almost exactly where the maths puts it. A real rally car's chassis does not heave at
46 Hz either. Chasing this with more travel, stiffer springs or deeper ridges is the wrong tree.

**So the question became whether the OTHER channel — load fluctuation costing grip — is actually
working.** Measured with a quasi-static quarter car (body held fixed, ground oscillating beneath
it; accurate above ~40 km/h precisely because transmissibility there is only 3-8%) through the real
spring / damper / bump-stop / load-sensitivity code, one front corner, static Fz 3.07 kN:

| speed | Fz mean | Fz min | Fz max | frames unloaded | grip vs smooth |
|---|---|---|---|---|---|
| 20 km/h | 2.83 kN | 0.73 | 4.75 | 0.0% | **90.3%** |
| 40 km/h | 2.82 kN | 0.00 | 6.15 | **30.8%** | **84.3%** |
| 60 km/h | 3.14 kN | 0.00 | 7.47 | **37.5%** | **88.3%** |
| 100 km/h | 3.38 kN | 0.00 | 7.65 | **42.8%** | **91.2%** |

**The tyre is completely off the ground 30-43% of the time at speed, and available lateral force
drops 9-16%.** That is a large handling effect and it is already in the car — washboard should
make it skate, wash wide on entry and refuse to hold a line, even though the body stays calm.
Note the loss is WORST at 40 km/h, not at the top end: past that, mean Fz climbs above static
(3.07 -> 3.38 kN) and partly compensates.

**Second finding, worth watching: that rising mean is rectification.** `Fz = max(spring + damper, 0)`
lets the suspension push but never pull, so an oscillating damper force clips on the down-stroke and
spikes on the up-stroke, netting upward impulse. At 100 km/h it is +0.31 kN per corner — about
**10% of the car's weight pushing it up** over sustained corrugation. Real (washboard does make cars
float and go light), but it is the same mechanism behind the "body jumps and shakes" report at
exaggerated slider settings, so it should be re-checked if bottoming or float behaviour drifts.

**Conclusion: nothing to build yet.** The perceptual channels we lack (unsprung mass / wheel hop,
seat and steering-column shake, camera shake) are all real gaps, but the grip channel is live and
strong, and the enveloping-footprint fix that restored ridge amplitude at speed landed *after* the
drive that produced this report. Re-drive at defaults before adding anything.

## 2026-08-15 (C1 REVISION — the damper can finally see the road; roughness goes from 3% to dominant)

Fixes the *"couldn't differentiate when the roughness gain was on and when it was off, washboard
was only noticeable when driving slow"* verdict below. Both halves are physical; neither is an
amplitude tweak, because amplitude was never what was wrong.

**1. The damper now feels the ROAD's vertical velocity, not just the body's.** `comp_vel` was
`-pv.dot(up)` — purely body-side — so a wheel crossing corrugations registered no damper velocity
at all while the body sat still. A damper responds to RELATIVE velocity across itself, and with no
unsprung mass the wheel follows the ground exactly, so the ground's own vertical speed
(local slope x ground speed) belongs in that term. Slope comes free from a least-squares fit
through the samples the enveloping filter already takes — no extra field evaluations.
**Measured on real washboard (2 cm deep, 0.6 m wavelength, front spring 24 000 N/m):**

| speed | transmitted | spring force | road m/s | DAMPER force | damper:spring |
|---|---|---|---|---|---|
| 30 km/h | 66% | 319 N | 1.38 | **2 008 N** | 6.3x |
| 60 km/h | 49% | 236 N | 2.36 | **3 351 N** | 14.2x |
| 100 km/h | 26% | 123 N | 3.00 | **4 216 N** | 34.2x |
| 150 km/h | 9% | 45 N | 2.73 | **3 844 N** | 85.3x |

The spring column IS the old behaviour: **123 N against a ~4 kN static corner load at 100 km/h,
i.e. 3%** — which is precisely why it could not be felt. The damper term is comparable to the
entire static corner load, so the wheel genuinely unloads and reloads across corrugations.
**And the effect now GROWS with speed instead of shrinking, which inverts the reported symptom** —
correct, because corrugations get more violent the faster you cross them. Road velocity saturates
at its 3.0 m/s clamp around 100 km/h and then eases as the tyre starts skimming the tops.

**2. The enveloping footprint now spans the strip the tyre SWEEPS during a tick, not a fixed
0.2 m patch.** This is both the honest footprint and the correct anti-aliasing filter. The field is
sampled once per tick, so the sampling interval is a DISTANCE that grows with speed: a 0.6 m
washboard gets 8.64 samples/wavelength at 30 km/h, **2.59 at 100, and 1.73 at 150 — past the
Nyquist limit of 2**, where a fixed footprint aliases the ripple into low-frequency garbage.
With the swept footprint, transmission instead rolls off smoothly as a sinc (82 / 66 / 49 / 26 / 9%
across the table above) — the ripple simply gets quieter with speed, the way a real tyre averages
over its contact length, and the way a 120 Hz tick can actually represent.

**Stability checked, because a large new damper force at 120 Hz is exactly how a sim explodes:**
900 frames under full power, all `Fz` finite, **max 23.4 kN** — in line with B3's recorded 23.1 kN
baseline, no divergence. Road velocity is exactly 0 at a standstill by construction (slope x zero
speed), so there is no parked buzz. New Tab row `damper_reads_road` (ON) is the A/B that isolates
this term; 96 rows / 96 HELP.
**Expect this to be STRONG.** If washboard now feels violent rather than informative, the fix is
`washboard_amp` down from 2 cm (it is a slider now), NOT `damper_reads_road` off — that toggle
exists to prove what the term bought, not as a tuning knob.

## 2026-08-15 (C1 drive verdict: "couldn't tell gain on from off"; two root causes found, then C2 built)

**DRIVE VERDICT ON C1 — the phase's central A/B FAILED.** User: *"i couldnt differentiate when the
roughness gain was on and when it was off, washboard was only noticeable when driving slow
otherwise the suspension smooths it completely"*. Also, separately: *"bottoming when going uphill
is fixed as far as i saw"* (that part PASSES — the grass leak fix earlier the same day). C1 stays
UNTICKED for feel. Three findings explain the silence, and **two of them are arithmetic, one is a
genuine model gap** — worth grepping before anyone "turns the amplitudes up" again, because
amplitude is not what is wrong.

**1. The washboard is below the spatial Nyquist limit at speed — this exactly matches "only
noticeable when driving slow."** The field is sampled once per wheel per physics tick, so the
sampling interval is a DISTANCE that grows with speed. At 120 Hz: 30 km/h = 0.069 m/tick =
**8.6 samples per 0.6 m wavelength** (clean). 100 km/h = 0.232 m/tick = **2.59 samples/wavelength**
(barely above the Nyquist limit of 2, so heavily distorted). 150 km/h = 0.347 m/tick =
**1.73 samples/wavelength — BELOW Nyquist**, so the ripple aliases into a low-frequency wobble or
vanishes. Raising `washboard_amp` cannot fix this; it amplifies an alias.

**2. Even sampled perfectly, the BODY should barely move — that part is correct physics, not a
bug.** A 0.6 m ripple at 100 km/h is a 46 Hz input against a 1.4 Hz suspension. Transmissibility
at that frequency ratio (r = 33) is roughly 2*zeta/r = **~3%**, so 2 cm of road becomes ~0.7 mm of
body motion. A real car transmits washboard to the driver through the STEERING, through tyre-load
(and therefore grip) fluctuation, and through structure-borne vibration — not through body heave.
This car has no unsprung mass, so it has no wheel-hop mode either. The conclusion: injecting at
the suspension was necessary but was never going to be sufficient on its own.

**C2 — self-aligning torque, built the same day, and it is the channel finding 2 says is missing.**
What a driver feels through the wheel is not body motion, it is the torque the front tyres exert
about their steering axis: `Mz = Fy * (t_pneumatic + t_mechanical)`, summed over the front wheels
and divided by `steer_ratio`. Taken from the FINAL `Fy` — after the friction ellipse and after A5's
gross-sliding correction — so a tyre trimmed by combined slip reports the weaker signal it
physically would. Read it on the HUD as `steer Nm`.
**The point is the COLLAPSE, and the first implementation got its shape wrong.** Pneumatic trail
shrinks as the contact patch starts sliding, so the wheel goes LIGHT just before the front washes
out — that lightening arrives BEFORE the grip does, which makes it more informative than raw force.
A straight-line collapse (`t_p0 * (1 - |alpha|/alpha_peak)`, what the plan suggested first) measured
with the torque **peaking at 1.1 deg against a 9 deg grip peak — only 12% of the way to the
limit**, because `Fy` saturates extremely early (98% of peak by 2.2 deg). The wheel would lighten
across the entire range and the lightening would carry no information about where the limit is.
Switched to the **cosine (Pacejka Mz) form**, which the plan explicitly permitted and which is what
the physics says: trail holds near its static value while the patch still ADHERES, then falls away
as the rear begins to slide. Measured after: peak moves to 1.6 deg (tarmac) / 2.8 deg (gravel), and
crucially the weight is HELD longer early then dropped harder late — 4.5 deg to 9 deg now sheds
**51%** of the torque versus 43% before, so the cue concentrates where it matters.
Probe (removed): Mz peaks before Fy on both surfaces PASS; falls to **42%** of its own peak by
2x peak slip PASS; reverses sign with steering direction and is exactly 0.000 N·m on centre PASS.
**Honest note:** the torque peak is still early in absolute terms, and that is a property of B4's
drive-verified lateral curve saturating at ~2 deg, NOT of the trail model — B4 is drive-verified and
was deliberately not touched here. New Tab rows: `trail_pneumatic`, `trail_mechanical`,
`steer_ratio`, `sat_gain` (95 rows / 95 HELP, no gaps). No rumble wired: `start_joy_vibration()`
is rumble, not force feedback, and must never be described as FFB.

**3. REAL MODEL GAP — the damper is blind to the road.** `comp_vel` is computed purely from the
BODY's velocity at the contact point (`linear_velocity + angular_velocity.cross(contact_off)`) and
never includes the rate of change of ground height under the wheel. A real damper reacts to
RELATIVE velocity, so a wheel crossing corrugations should see large damper velocities even with
the body dead still. Ours sees none. **Pre-C1 this was harmless — the ground was smooth, so
d(ground)/dt was ~0 — and C1 is what makes it matter.** Consequence: roughness currently produces
only a SPRING force change: 2 cm x 24 181 N/m = **484 N on a ~4 kN static corner, a 12% wobble**.
Had the damper seen the road, the same input at 46 Hz reaches its 3.0 m/s clamp and the digressive
curve returns **~4.98 kN** — an order of magnitude more, and the thing that would actually make the
car skip and dance. NOT fixed here: it is a real physics change with real harshness risk and wants
its own probe (energy per impact) plus its own drive test, exactly like B3's hydraulic bump stop.

## 2026-08-15 (real bug: washboard was firing on open grass, "out of control" - root cause of a loose-surface FPS drop)

**User verdict from a parallel session: the frame-rate drops on loose surfaces traced to C1
roughness "being out of control on grass."** Confirmed and fixed - `wear.is_tracked(x,z)`, added
in C1.1 as the washboard placement mask, only checked the ANGULAR SECTOR (theta from the map
centre), never the lateral distance from the actual road. So any point at ANY radius that shared
an angle with one of the rally loop's tracked corner/braking zones read as "tracked" - including
open grass hundreds of metres out, far past the drivable corridor. Full-amplitude washboard
(`sin(2*PI*s/lambda)`, default depth up to 6 cm now that it's Tab-tunable) was landing on wide-open
grass wherever the driver's angle-from-centre happened to line up with a corner zone, which is
most of the map's angular span once you account for `brake_dist` (32 m of arc before every
corner). At speed and off-road, the raycast's spatial sampling rate can alias the washboard's
0.3-1.0 m wavelength into effectively frame-to-frame noise, which explains both the "out of
control" feel and the FPS cost (erratic Fz/compression every tick from a term that should never
have been active there at all).

**Fix: `is_tracked` now delegates to `_cell(x,z) >= 0`** instead of re-deriving half its logic -
`_cell()` already checks BOTH the tracked flag AND the lateral corridor bound (`lat_extent` around
the centreline) correctly, and is the same test the worn-line placement itself uses. Verified
headless: a point at a tracked angle but 250 m further out than the road now reads `is_tracked =
false` and `washboard = 0.0` (previously would have returned the full sine amplitude). Washboard
is now provably confined to the actual tracked corridor on the actual road - it cannot leak onto
grass regardless of angle or distance.

**First drive report: "feels pretty smooth, only the asphalt kerb edges feel like anything."**
Clarified first — the kerb is real geometry that predates C1 entirely, unrelated to this phase;
washboard only lives on the rally loop's corner/braking zones (`wear.gd`'s mask), and tarmac gets
joints/patches, not washboard. The most likely explanation is that the C1.1 defaults (2 cm
washboard, 6 mm joints, 12 mm patches) are genuine physically-grounded starting points but too
small to clear the perception threshold against 20+ kN of cornering/braking load already in play -
exactly the "let the drive test move it" case the plan called out in advance.

**So the individual amplitudes are now live-tunable, not just `roughness_gain`.** They were
exports on the `Roughness` node, which the Tab panel can't reach (it only ever reads/writes
`vehicle` properties). Mirrored five of them onto `vehicle_m2.gd` instead — `road_class_gravel`,
`road_class_tarmac`, `washboard_amp`, `joint_amp`, `patch_amp` — synced into `roughness_field` once
per physics tick before the raycast pass, so the car stays the single source of truth the panel
already knows how to edit. This lets the amplitudes be dialled up hard (e.g. washboard to 5 cm) as
a quick pass/fail: if a strongly exaggerated value is still not felt, that points to an actual bug
rather than a tuning gap. Panel: 91 rows, 91 HELP entries, no gaps.

## 2026-08-15 (the A/B toggles were unreachable on macOS; real perf readout added)

**The [F9]/[F10] toggles added earlier never worked, and the reason is worth remembering:
macOS reserves F9 and F10 for Mission Control and volume, so the application never receives them.**
The handlers were fine — nothing in the project calls `set_input_as_handled`, and Tab reaches
`_unhandled_input` normally — the KEYS were unreachable. Any future in-game debug key must avoid
F-keys on this machine.

Replaced with polled letter keys, which cannot be swallowed by input handling either:
- **[G]** all surface effects off/on (dirt/dust plumes, dirt/gravel particles, asphalt smoke)
- **[H]** worn-line overlay off/on
- **[J]** on-screen performance readout

**The readout is the point.** It shows FPS, frame time, **process ms**, **physics ms**, **draw
calls**, **primitives**, and the live emitting-particle count. Those separate the candidates that
a description cannot: if the frame rate falls while draw calls and primitives stay flat, it is not
the particles — it is CPU. If physics ms is what climbs, it is the physics tick, not rendering.

**A suspect worth naming, since the report attributed the drop to the particle-rate increase:
C1 landed at almost the same time**, and it adds a per-wheel roughness sample at 120 Hz whose own
measured cost is **1.05 ms/tick against a 1.84 ms/tick baseline** — a ~57% increase in physics tick
cost, and it is active on exactly the loose surfaces where the drop is reported. That is not an
accusation, it is the other thing that changed; the [J] readout distinguishes them in one drive by
showing whether *physics ms* or *draw calls* is what moves. `roughness_gain = 0` in the Tab panel
disables C1's sampling for the same A/B.

**Also: plumes and asphalt smoke now expand FASTER at speed, not just larger.** Final size already
scaled with speed; this scales the rate. A puff reaches full size 2.07 s after birth at 20 km/h,
1.23 s at 100, and **0.66 s at 160** — three times sooner, which is what a plume torn off at speed
actually does. Implemented as a handful of pre-baked growth curves selected by speed bucket, since
the curve is a texture and rebuilding it per frame would be wasteful; swapping is a pointer
assignment.

## 2026-08-15 (C1 — the ground finally has texture: washboard, ISO gravel/tarmac noise, tyre enveloping)

**"The rally loop was a smooth floor with a friction number" — that's the bug this closes.**
Outside the centre deformable patch the collision grid is 2.25 m/cell, so no amount of suspension
tuning (Arc B) could ever put real bump feel under the tyres; C1 adds a procedural roughness FIELD
sampled per wheel and injected into the suspension raycast's ground distance, not baked geometry -
repeatable (same bump every lap, so the stage stays learnable), and free of collider resolution.

**C1.0 first: a real arc-length `Centreline` (`scripts/centreline.gd`), not a theta hack.** C1
models washboard as `sin(2*PI*s/lambda)` with `s` = distance along the road; the only `s` that
existed before this was theta-derived, and Arc D was always going to replace that with true spline
arc length. Building the real thing first (moved forward from Arc D's D2 on 2026-08-13, see
`docs/PLAN-stages-ground-map.md` §6.2) means the existing map's washboard ridges cannot silently
shift out from under a drive-verified feel later. It reproduces the direct polar formula to
**0.0000 mm** on both circuits and costs 1.05 ms/tick for 4 wheels x 120 Hz of `nearest_point`
against the 1.84 ms/tick baseline - real but budgeted, thanks to a spatial grid instead of brute
force.

**The field itself: ISO 8608 broadband noise + washboard on gravel, joints/patches on tarmac.**
One physically meaningful coefficient per surface (`road_class_gravel` 128, `road_class_tarmac` 4,
roughly ISO class D vs A/B) sets an octave-spaced noise spectrum instead of a pile of bump knobs.
Washboard corrugation reuses **`wear.gd`'s own corner/braking-zone mask** (new `wear.is_tracked`)
so the line that gets worn is the line that gets ribbed - no second mask invented.

**Enveloping filter, measured, not assumed: a tyre bridges anything shorter than its own contact
patch.** Sampling 9 points across `contact_patch_len` (0.2 m) and combining with a peak-biased
weighted mean, a synthetic 3 cm x 4 cm bump ridden dead-centre comes through at only **31% of its
raw depth**, while a 0.6 m washboard crest comes through at **83%** - texture survives, buzz gets
filtered, confirmed by feeding both synthetic profiles through the actual filter function.

**Injection is one line in `vehicle_m2.gd`: shift the raycast's `hit_pos`, not add a force.**
Everything downstream (spring, damper, B3's bump stop, `Fz`, load-sensitive grip, weight transfer,
tyre heat/wear) inherits it for free and correctly, and `w.contact_point` moves with it so dust,
tyre marks, terrain dig and audio all read the same offset ground. New Tab row `roughness_gain`
(default 1.0) is the phase's whole A/B - 0 skips the sample and is bit-for-bit the pre-C1 car.
Excluded over the centre deformable patch via a blend query (`stage.deformable_patch_factor`), not
a hardcoded radius, so `terrain.gd`'s real geometry there is never double-counted.

**Headless probes, all six PASS** (spectrum, enveloping, repeatability, centreline identity,
`nearest_point` cost, travel budget) - full numbers in `docs/PLAN-drivetrain-suspension.md` §9.
**One honest caveat on the travel-budget probe:** its synthetic autopilot only sustains ~45 km/h
average on the rally loop (a curvature-governed pure-pursuit driver, not a racing line), well
under the 100 km/h B2/B3 measured at - so while `roughness_gain=0` reproduces B3's baseline within
1% (22.8 vs 23.1 kN peak, 4/4 pegged either way, confirming the injection is truly inert at zero),
the gain=1 comparison (22.6 kN, slightly FEWER bottomed frames, not more) is suggestive rather than
load-bearing. **This is a feel phase - the real verdict is the user's drive**, per the checklist in
the plan: is washboard felt as a handling event under braking into a dirt corner, does the rally
loop read as a surface at speed, does tarmac stay smooth-but-alive rather than dead glass, is there
no buzz at parking speed or 250 km/h, and is bottoming no worse than B3's baseline.

## 2026-08-15 (frame-rate drops on loose surfaces — two real costs found, plus an A/B instrument)

Symptom reported: *"massive fps drops when going over dirt/grass/gravel"*, and crucially *"even
after dust plumes seem to disappear"*. That last clause is the useful one — it rules out anything
whose cost ends with the visible particles, and points at work that continues.

**1. The worn-line overlay was re-pushing every cell, every physics frame.** `wear.gd
_update_visual()` walked all ~5900 tracked cells at 120 Hz, calling `set_instance_color` on each
worn one. Worse, it DEGRADED as you drove: the "skip unworn cells" early-out stopped firing as the
line developed. Measured: **0.24 ms/frame with a fresh line, rising to 0.57 ms once fully worn** —
28 to 68 ms of CPU per second — against **0.0002 ms/frame** for the four cells the wheels actually
touch. Now only changed cells are pushed (a dirty set filled in `_accum`), which is the same
picture for ~1/2800th of the work. This is dirt-only and independent of particles, so it matches
the "persists after the dust is gone" part of the symptom exactly.

**2. Faded particles still cost full fill rate.** A particle at alpha 0.02 is rasterised exactly
like an opaque one — the GPU shades every pixel of a 4.4 m sprite to blend nothing. With a 4.6 s
plume life and a long fade, the plume kept costing full price for **seconds after it looked gone**.
The growth curve now peaks mid-life and collapses to half diameter over the fade, so the invisible
tail costs a quarter of the area it did. Measured: **peak diameter unchanged at 4.42 m**, whole-life
area-seconds 941 → 820 (87%), and in the faded half specifically **653 → 434 (66%)**.
Also dropped `draw_order` from VIEW_DEPTH back to INDEX: a per-frame depth sort of ~1900 particles
buys nothing here, because the puffs are near-identical in colour so mis-ordered blending is
invisible.

**3. An A/B instrument, because the rest cannot be attributed from a description.**
- **[F9]** kills every surface effect outright (dirt/dust plumes, dirt/gravel particles, asphalt
  smoke) and prints the particle-slot count.
- **[F10]** hides the worn-line overlay.
Neither touches the input map, so nothing can clash. Drive the rally loop watching the frame
counter and toggle one at a time: if F9 restores the frame rate the cost is particle fill; if F10
does, it is the overlay; if neither does, it is neither and the next suspects are the deformable
centre patch (`terrain.gd`) and the per-wheel `ground_color()` sampling.

**Not yet attributed beyond these two.** GPU particles do not simulate under `--headless`, so
fill-rate cost cannot be measured here — only reasoned about and reduced. The toggles turn the
remaining question into one drive.

## 2026-08-14 (particle density and cost — measured, not guessed)

**These particles are FILL-RATE bound, not count bound. That is the whole story, and it should be
grepped before anyone "adds more particles" again.** Every transparent sprite is drawn back-to-front
whether or not something later covers it, so cost scales with AREA on screen, not with how many
there are. Measured at the 160 km/h ceiling: one dirt/dust plume particle is 4.42 m across = 15.3 m2
of sprite, and 600 of them is ~9 200 m2 — roughly **23x full-screen overdraw** if they overlapped in
view. Doubling the count doubles that while barely looking denser, because the cloud is already
opaque where it overlaps.

**So density was bought from alpha and from the sprite, not mainly from count.**
- Alpha ceilings up: plume 0.44 → 0.52, asphalt smoke 0.30 → 0.36. Free — same pixels, more opacity.
- The puff sprite now has a **denser core and a shorter fringe** (alpha x1.35, clamped). A wide band
  of near-transparent pixels costs exactly as much fill as opaque ones and shows almost nothing;
  after the change one frame still carries 564 of 4096 pixels in the near-invisible 0.02–0.25 band,
  which is where any further fill savings would come from.
- Counts raised moderately, paid for by the savings below: plume 150 → 240/wheel, smoke 100 → 170,
  gravel 40 → 70. Total 1160 → 1920 particles across 12 emitters.

**Optimisations applied, all verified present in the API before use:**
- **`fixed_fps = 30` + `interpolate = true`** — particles simulate at 30 Hz instead of every rendered
  frame and are interpolated between steps. Dust has no fast transients to miss, so this is most of
  the simulation cost back, and it is what pays for the extra count.
- **Mipmaps on the atlas** — distant particles sample a smaller level, which stops them shimmering
  and cuts texture-cache pressure when a plume fills the screen. Frames already fade to alpha 0 at
  their borders, so lower mips do not bleed one frame into its neighbour.
- **A fixed `visibility_aabb`** — without one Godot recomputes bounds, and a moving emitter with
  world-space particles can cull a plume that is still plainly visible.
- **`draw_order = VIEW_DEPTH`** for correct back-to-front blending between particles.
- **`density`** export (build-time multiplier on every layer's ceiling) so the ceiling can be raised
  deliberately with the cost understood, rather than by editing three numbers.

**Known next step, not taken:** the 12 emitters (3 layers x 4 wheels) could collapse to 3 using
`emit_particle()` to spawn at arbitrary transforms from one pool per layer — fewer draw calls, and
density could pool where it is needed instead of being split four ways. `emit_particle` is confirmed
to exist, but GPU particles do not simulate under `--headless`, so it cannot be verified without
driving; it was left rather than changed blind.

**Not drive-tested.** If the frame rate drops, `density` is the first knob (try 0.6), then
`plume_d_max_tyres` — halving the diameter quarters the fill cost, which no count change can match.

## 2026-08-14 (four named effects; plumes and gravel split apart)

**The four surface effects now have fixed names, recorded in `CLAUDE.md`** so a future session
cannot blur them: **asphalt smoke**, **asphalt tire tracks**, **dirt/dust plumes**, and
**dirt/gravel particles**. They are four separate systems with unrelated fixes — the user named
them precisely because confusing them was already causing wrong changes. LAYERS keys renamed to
match (`plume`, `gravel`, `smoke`).

**Sizes are now quoted in TYRE DIAMETERS, not metres**, because that is how they are specified
("4-6 times larger than the tires", "half a tire", "2x tire size") and because it stays correct if
the wheel size ever changes. The particle mesh is a 1x1 quad, so a particle's scale IS its diameter
in metres and the arithmetic stays readable. Tyre diameter is read from `car.wheel_radius` (0.68 m).

**DIRT/DUST PLUMES — now speed-driven, and much bigger.** They kick up from 20 km/h, are fully
established by 40, and sliding adds on top (0.60 straight, 1.00 sliding) — a change from the
previous slip-only gate, which meant a fast straight line on gravel threw nothing.
Measured size: 40 km/h → 2.0 tyre diameters, 60 → 2.7, **100 → 4.2, 120 → 5.0, 160 → 6.5**, holding
at the ceiling beyond (checked at 200 km/h). That puts 100 km/h+ in the requested 4–6x band.
**Frequency has two parts now.** Per-metre emission (rate proportional to speed, because particles
live in world space and a fixed rate smears over more ground the faster you go) TIMES a *fluidity
gain* so the plume also thickens in its own right. Measured against 40 km/h: 60 → 1.78x, 100 →
3.91x, **120 → 5.25x**, 160 → 6.99x. Of that 5.25x at 120, 3x is distance and **1.75x is the gain**,
which is the 1.5–2x asked for. Rise speed scales with speed too (x0.6 → x1.7).

**DIRT/GRAVEL PARTICLES — split from the plumes and gated separately.** Mainly slides, but high
speed alone flicks some stones, and the same slide throws fewer of them when slow. Measured:
20 km/h sliding 0.52, 60 sliding 0.66, 120 sliding 0.98; 120 straight 0.12, 160 straight 0.22,
20 straight 0.00. Stones do not scale with the tyre — they stay 7 cm.

**ASPHALT SMOKE — born half a tyre, grown to two.** Baseline is exactly the spec: born 0.34 m
(0.5 tyres), reaching 1.36 m (2.0 tyres). The pressure build-up now grows it BEYOND that baseline
(x1.4 at a full column → 2.8 tyres) rather than up to it. It is also more frequent from the start
(density floor 0.45, so 0.71 at speed with no build-up at all) and rises faster (3.0 vs 1.8 m/s),
and it uses the same speed-based frequency formula as the plumes.

**Not drive-tested — visual.** Knobs: `plume_d_min_tyres` / `plume_d_max_tyres` for plume size,
`fluid_gain` (1.75) for the extra frequency ramp, `plume_speed_start` / `_full` / `_ceiling` for
where it begins and tops out, `gravel_speed_share` for stones without sliding, and
`smoke_d_birth_tyres` / `smoke_d_death_tyres` / `smoke_build_gain` for the smoke column.

## 2026-08-14 (particles: speed-scaled dust, building smoke column)

**Accepted look, refined behaviour** — user verdict on the rebuilt system: *"the particles look
much much better and mimic a lot more closely the behavior i wanted"*. This entry is the tuning
pass on top of it, plus one API change that was needed to do it honestly.

**Moved the emitters from CPUParticles3D to GPUParticles3D**, for one reason: `amount_ratio`. It
scales emission density continuously with no restart. The CPU node has no equivalent — its only
rate control is `amount`, and writing that mid-drive restarts the system and wipes the live cloud.
Verified `amount_ratio` exists on GPUParticles3D and does NOT exist on CPUParticles3D before
committing to the change. The move also brought turbulence, so dust now swirls instead of drifting
in straight lines.

**Dust grows and thickens with speed, from 20 km/h to a ceiling at 120.** Frequency has to scale
with speed, not just size: particles are left in world space, so a fixed emission rate is smeared
over three times the ground at 100 km/h that it covers at 30 — the plume visibly thins exactly when
it should be biggest. Emission per METRE is the honest quantity. Measured: 20 km/h → scale x0.85,
density 0.35; 40 → x1.14, 0.48; 60 → x1.44, 0.61; 90 → x1.88, 0.81; 120 → x2.30, 1.00; and beyond
120 it holds at the ceiling rather than running away.
Particles are also **born bigger, expand faster and settle larger**: the growth curve is now
[birth 0.75 → 2.30 by 32% of life → 3.10 at death] against the old [0.30 → 1.85 linear], and
**life is 4.6 s, up from 3.2 s**. Base sprite 0.42 → 0.52 m.

**Tyre smoke now BUILDS under pressure and subsides slowly**, like a real tyre. It integrates
pressure rather than tracking it, so a long drift makes a column and a quick stab does not, and
lifting tapers instead of switching the smoke off. Measured: under sustained slip the column
reaches 0.39 after 1 s, 0.77 after 2 s and full at 2.6 s; once the pressure is off it falls to 0.60
after 2 s, 0.20 after 4 s and is gone by 6 s. The build-up drives SIZE (x0.75 with no build, x2.00
at a full column) and density, while instantaneous pressure drives opacity.

**Sizes are smoothed before they reach the shader.** `scale_min`/`scale_max` are uniforms the GPU
reads every frame, not values baked at spawn — writing them raw would resize every live particle at
once, the same class of bug as the earlier colour flicker. They ease over ~0.7 s so a change reads
as the cloud swelling.

**Not drive-tested — visual.** Knobs: `dust_size_start` / `dust_size_ceiling` / `dust_size_full`
for the speed ramp, `dust_density_start` / `_ceiling` for frequency, `smoke_build_time` (2.6 s) and
`smoke_decay_time` (5.0 s) for how fast the column comes and goes, and the `grow` arrays in
`LAYERS` for the per-particle expansion.

## 2026-08-14 (particles rebuilt on research)

**Particle system rebuilt as a data-driven layer table, after the first attempt looked wrong.**
Symptoms this closes: *"the plumes are in the middle and move to each side the moment I touch
steering"*, *"they look identical, like a weird oblong shape"*, *"wrong colour"*, *"the single
streak on gravel starts at any speed"*.

**The identical-shape bug, which is worth remembering.** A `CPUParticles3D` has ONE mesh with ONE
texture, so every particle in a system draws the SAME sprite. The previous "5 variants" only varied
between emitters, not between particles — so a 60-particle plume was 60 copies of one shape, which
is exactly what read as a single oblong blob. The fix is the standard flipbook route: a **2x2 atlas**
with `billboard_mode = BILLBOARD_PARTICLES`, `particles_anim_h/v_frames = 2`, and per-emitter
`anim_offset_min/max = 0/1` with `anim_speed = 0`, so each particle picks a random static frame.
Verified: the 4 frames differ in coverage 0.097–0.194 (2x) with distinct centroids.
**Sprites are now clusters of overlapping circles** (max of soft circular falloffs, merged into one
lumpy silhouette), because that is what a dust or smoke puff actually looks like.
**Born small, swelling, fading to nothing:** `scale_amount_curve` takes dust 0.30 → 1.85 over its
life while `color_ramp` alpha ends at 0. Ending on alpha 0 is documented as the single biggest
factor in whether a particle effect reads as believable.
**Emission is from a small BOX** at each contact patch rather than a point, so a cloud has body.
**Soft particles:** `proximity_fade` fades the sprite where it cuts the ground instead of showing a
hard intersection line.

**No more centre streak.** The plume was ONE car-level emitter offset along the velocity vector, so
it sat in the middle and swung sideways the instant the velocity direction changed under steering.
All three layers are now per-wheel, born at the contact patch, and left in world space — the plume
forms behind the car because the car drives away from it, not because it is placed there.

**Dust now needs SPEED and SLIP, multiplied — not added.** The old version added a rolling term, so
it trailed a plume at walking pace. The speed gate takes whichever is larger, road speed or slip
speed, so a spinout still raises dust while a crawl cannot. Measured: crawling 0.00, cruising
90 km/h gripping 0.00, 90 km/h light slide 0.42, 90 km/h big drift 0.94, 40 km/h big drift 0.22,
standing burnout 0.67.

**Colour.** Particles are UNSHADED again but tinted by the sun's current colour and energy. Shaded
billboards are lit through a camera-facing normal, so their brightness changed as the camera swung
— that was the "wrong colour". Tinting keeps them in step with the time of day without the artefact.
Base colour still comes from `ground_color()`, which includes the wear line's dark tint.

**Smoke is deliberately much less than dust**, as asked: alpha ceiling 0.30 against dust's 0.44,
scaled by a further `smoke_scale` 0.55, smaller (0.30 m vs 0.42 m) and shorter-lived (2.4 s vs 3.2 s).

**Structure.** Layers are now declared in a `LAYERS` dictionary — amount, life, size, gravity,
growth curve, alpha ceiling, spread, damping, emission box, render order — and `_build_layer()`
turns a declaration into four per-wheel emitters. Adding water spray, snow or mud is a dictionary
entry, not new code. **Not drive-tested — visual.**

## 2026-08-14

**Particle system rebuilt as THREE layers, plus two rendering artefacts fixed.**
Symptoms this closes: *"the smoke flickers in brightness when braking"*, *"smoke fades in and out
of the tyre tracks"*, *"the particles don't match the colour of the dirt tracks"*, *"the worn line
doesn't darken with the ground at dusk"*.

**Three layers, because they are three phenomena and not one effect at three sizes.**
1. **SMOKE** on hard surfaces — white-grey burnt rubber, from drifts and hard stops.
2. **PLUME** on loose surfaces — the big billowing cloud a rally car drags behind it. Driven by
   SPEED, not just slip: a tyre shears loose material simply by rolling over it, which is why a
   gravel car trails a cloud down a straight at constant throttle. Measured: 0.16 at 29 km/h
   cruising with zero slip, 0.49 at 90 km/h, rising to 0.87 at 90 km/h with half slip. Born
   `plume_back` (2.4 m) behind the car, big (0.85 m), slow, long-lived (2.8 s).
3. **GRIT** on loose surfaces — small stones and sand thrown ballistically from the contact patch.
   Heavy (gravity −19), short-lived (0.55 s), tight 26° fan, no air damping. Needs slip: cruising
   throws a plume and no grit.

**Flicker fix — the cause was mine and it is worth remembering.** `CPUParticles3D.color` is a
UNIFORM over the whole system, not a per-particle value set at spawn. The code wrote it every
physics frame from a raw intensity, so every live particle was re-tinted at once — and under
braking the load pumps through the bump stops at a few Hz, which showed up as the entire cloud
pulsing in brightness. The driving signal now goes through an **envelope follower with fast attack
(0.18 s) and slow release (1.60 s)**: it swells the instant a slide starts but rides over the
troughs instead of dipping into each one. Measured on a 4 Hz oscillating input: raw swings 0.64
peak-to-peak, smoothed swings **0.13 — 80% of the flicker removed**, sitting at 0.87–1.00 rather
than tracking down to 0.36. Grit gets its own short release (0.14 s) because stones are discrete:
they stop when the slip stops, and a lingering trickle of gravel looks wrong.

**Sorting fix.** Smoke drifting over a skid mark could flip behind it and back, because transparent
surfaces are sorted per object. Explicit `render_priority` now pins the order: marks (−1) under
grit (0), plume (1) and smoke (2).

**Colour match.** Dust sampled `stage._surface_color()` — the BASE terrain — but `wear.gd` paints
the driven line toward a dark worn brown at up to 0.84 alpha, and the car spends its life on
exactly that line, so the dust was far too pale for the ground it came off. `ground_color()` now
recovers the wear fraction from the grip the wear node reports versus the stage's base grip
(`wn = (g_worn/g_base − 1) / wear_grip`) and applies the same tint the overlay does — no new
plumbing, and it stays correct if wear.gd's tuning changes.

**The wear line's own rendering issue: it was UNSHADED** while the terrain beneath it is lit. It
kept its noon brightness through the whole time-of-day cycle, so it read as a glowing stripe at
dusk and night instead of darkening with the ground it is painted on. Now `SHADING_MODE_PER_PIXEL`,
as are the particles, so all three stay in the same light.

**Not drive-tested — visual.** First knobs if it is wrong: `plume_speed_ref` (28 m/s for a full
rolling plume), `slip_ref` (6 m/s), `smoke_power_ref` (45 kW), and `release` if any flicker remains.

## 2026-08-13 (evening, later)

**Tyre smoke on hard stops, and particles that look like dust instead of flying squares.**
Symptoms this fixes: *"stamping on the brakes on tarmac produces no smoke"*, *"the particles look
like squares flying"*, *"dust puffs around the car instead of trailing behind it"*.
**Smoke had one cause and needed two.** It gated on M7 tyre temperature alone, so a panic stop
made none — the tread had not had time to heat up, which is precisely when a real tyre smokes
most. Smoke now takes whichever route is stronger: THERMAL (a tyre worked hot over a long drift)
or POWER — friction power at the contact patch, P = mu.Fz.v_slip, which a locked wheel dumps into
the tread instantly. Measured: a hard stop on cold tyres (60 C, 5 kN, 25 m/s of slip) now reads
**1.00 where the temperature-only gate read 0.00**; a cold lock-up at 30 km/h reads 0.68; threshold
braking with small slip reads a faint 0.07; cruising stays at 0.02. Colour is white-grey (0.90,
0.90, 0.92) burnt rubber.
**Particles** now use procedurally generated soft puff sprites — 5 variants, each with its own
lobed silhouette and internal mottling from its own seed, generated in code like everything else
(no image assets). Each particle also gets a random start rotation, its own spin, a wide scale
spread (0.35–1.7), randomised lifetime and air damping, and a gradient that fades it in and
dissolves it rather than blinking it out. Verified: ~145 of 256 sampled pixels per sprite are
partial alpha, where a flat square would be 0. Dust is smaller (0.20 m) and there is more of it
(44 per wheel), which is what reads as dust rather than debris.
**Dust now trails.** Material is thrown BACKWARD along travel (`dust_trail` 0.65 of the kick)
instead of straight up, so a plume streams behind the car rather than puffing around it.
**Still not drive-tested** — visual, so only driving can judge it. `slip_ref` (6 m/s for full
intensity) and `smoke_power_ref` (45 kW) are the first knobs to reach for if it is too eager or
too shy.

## 2026-08-13 (evening)

**M11 dust, smoke and skid marks — now driven by physics instead of a threshold.** New
`scripts/effects.gd`, self-contained; the old inline code in `world.gd` is gone.
Symptoms this fixes, in driving words: *"sliding sideways on gravel throws no dust"*, *"dust
looks identical on grass and on the gravel loop"*, *"tyre smoke on tarmac whenever a wheel
spins, even stone cold"*, *"skid marks vanish mid-corner"*.
The old test was `w.slip > 0.35` — slip RATIO only — so it saw wheelspin and lock-ups and was
blind to everything else. Effects now scale with **contact-patch slip velocity** (m/s of rubber
actually sliding, combining slip ratio AND slip angle) times **load**, so a lightly loaded wheel
throws less. Measured on synthetic cases: a pure sideways slide at 25 km/h reads 12.0 m/s of slip
and full intensity where the old test emitted **nothing**; a big slide on an unloaded wheel drops
to 0.20 intensity where the old test emitted at full; a blip at a standstill drops to 0.19 (a
puff, not a plume); gripping at 108 km/h stays at 0.00.
**Smoke is thermal, not merely frictional** — it gates on M7's per-tyre temperature, starting at
110 °C and reaching full at 165 °C (optimum is 85 °C), so a cold lock-up puffs and a long drift
billows. **Dust takes its colour from the ground it came from** via `stage._surface_color()`, so
the gravel loop throws dusty tan and the grass verge throws olive — no per-surface colour
constants. **Marks** moved from 600 individual nodes to one MultiMesh with per-instance alpha and
a 14 s fade, so the pool wrapping thins the oldest mark out instead of making it disappear.
*Owed follow-up: the new `@export`s (slip_ref, smoke_temp, mark_fade, …) have no tuning-panel rows
or HELP lines yet — `tuning_panel.gd` was held by the B2 session at the time. Add them when it is
free, per the convention.* **Not yet drive-tested — this is a visual change and only driving can
judge it.**

## 2026-08-13 (later — gravel lateral peak to 16 deg, and four sliders renamed)

**`peak_alpha_gravel` 14 -> 16 deg** (user's call, after the "feels good" verdict). Widens the
self-correcting window on gravel: the car stays on the RISING side of the lateral curve to 16 deg
of slip instead of 14, which is where a slide still pulls itself straight. Still inside realistic
gravel numbers.

**"Couldn't find the peak slip angle gravel slider" — four sliders were named almost identically.**
The panel sorts A-Z, and there were FOUR rows beginning "Peak slip", landing adjacent: "Peak slip
angle gravel/tarmac" (LATERAL, degrees of slip angle) and "Peak slip gravel/tarmac" (LONGITUDINAL,
% slip ratio). Two pairs governing completely different axes, distinguished only by the word
"angle" buried mid-label. Renamed so the axis is the first thing you read and the four still group
together:
`Grip peak LAT gravel` / `Grip peak LAT tarmac` (degrees) and `Grip peak LONG gravel` /
`Grip peak LONG tarmac` (% slip). The HELP lines now open with **TYRE, LATERAL (cornering)** or
**TYRE, LONGITUDINAL (drive/brake)** for the same reason. Audit after: 86 rows, no duplicate
labels, no row missing help, no orphaned help.
*Convention reinforced: when two tunables differ only by which AXIS they act on, the axis belongs
at the FRONT of the label, not buried in it.*

## 2026-08-13 (slide fix — new lever + a latent bug found)

**`_mf_peak_u` was silently clamping, putting the force peak in the wrong place.** Latent bug, no
symptom until now. The solve bisects over a hard-coded `[0, 60]` bracket, but the peak parameter
grows fast as the Pacejka shape factor C falls: C 1.65 -> ~4, 1.40 -> ~20, **1.20 -> ~73, 1.10 ->
~181**. Anything below C ~1.3 hit the ceiling, so the derived B came out too small and the force
peaked LATER than the exported angle asked for — measured 17.3 deg at C 1.20 and **42.3 deg at
C 1.10**, against a requested 14. It never bit before because Cx (1.65) and Cy (1.40) both sit
inside the bracket; it would have bitten the moment anyone lowered a shape factor. The bracket is
now derived from C instead of fixed, and the peak holds at 14.0 deg at every C tested.

**New lever for "the car lets go too easily once sideways": `cy_gravel`.** The lateral curve's
post-peak SHAPE is now a surface property, like its peak location already was. `Cy` is the tarmac
shape, `cy_gravel` the gravel one, both on the Tab panel, and `_lat_shape()` returns (B, C) per
wheel so the two stay consistent. **Default `cy_gravel` = 1.40 = identical to the previous car**,
verified — it is new tuning surface, not a feel change.
What it buys, measured as the RESTORING SLOPE per degree past the peak (negative = sliding more
gives less grip, so the slide amplifies itself): C 1.40 gives -0.0006 to -0.0011/deg, C 1.20 about
halves that to -0.0005/-0.0006, and C 1.10 nearly removes it at -0.0002/-0.0001. The peak stays
at 14 deg throughout, so this forgives an overshoot WITHOUT making the tyre unrealistically sticky.
**Framing that matters for tuning:** the dominant term is still `peak_alpha_gravel`, because it
decides where the strongly self-correcting region ENDS — the old By=10 car had roughly +0.006/deg
of restoring gradient still pulling at 25 deg, where the B4 car has -0.0009. `cy_gravel` shapes
what happens beyond the peak; `peak_alpha_gravel` decides where beyond starts.

## 2026-08-13 (B4 diagnosis — RESOLVED, see the entry above)

**"Much easier to lose control of the slide", "maintaining a good entry has got harder" after B4.**
**RESOLVED 2026-08-13 — re-drive verdict "feels good", on the UNCHANGED B4 defaults** (9/14 deg
peaks, `sigma_lat` 0.55, `cy_gravel` 1.40). The fix was the `cy_gravel` lever plus the
`_mf_peak_u` bracket bug above; the user did not need to move a slider in the end, and noted they
may tune again later. **If it comes back: `peak_alpha_gravel` first (it decides where the
self-correcting region ends), then `cy_gravel` (it shapes what happens past the peak).**
Measured cause: **the old fixed
`By = 10` put the lateral force peak at 114.8 degrees of slip angle**, i.e. beyond ANY angle a car
can reach. Every slip angle you could actually drive was on the RISING side of the curve, so grip
kept increasing the further you slid — at 40 deg you still had 0.988 of peak and climbing. The
tyre never let go, and a slide was always self-correcting.
B4's derived `By` moved the peak to **14 deg on gravel and 9 deg on tarmac** (realistic; real tyres
peak at 6–10 deg on tarmac). Past those angles the curve FALLS. So normal cornering moved from the
rising side to the falling side, and that flips the sign of the feedback: on the rising side more
slip gives more restoring force (self-correcting), on the falling side more slip gives less
(self-amplifying). **The magnitude of the drop is tiny — 0.989 of peak at 30 deg on gravel — so
this is not about losing grip, it is about losing the SLOPE that used to catch the car for you.**
Post-peak the curve settles at 0.809 of peak (set by `Cy` 1.40 via sin(Cy*pi/2)).
Secondary contributor: relaxation length adds ~28 ms of lag at 20 m/s before the correction
arrives (`sigma_lat` 0.55 m).
Levers, all on the Tab panel: `peak_alpha_gravel` / `peak_alpha_tarmac` (widen the stable window)
and `sigma_lat` (shorten the lag). If those are not enough the code option is a surface-dependent
`Cy` — a flatter curve on gravel, which forgives past the peak WITHOUT moving the peak.

## 2026-08-13 (B4 + B5)

**B4 — the car takes a set instead of darting.** Symptom this addresses: *"steering feels darty"*,
*"the car changes direction instantly"*, *"a Scandinavian flick can't be timed"*, and *"gravel and
tarmac break away the same way"*. Three changes.
**Relaxation length** (`sigma_lat`, 0.55 m): a tyre must ROLL about sigma metres before its lateral
force builds, so the force now follows a relaxed slip angle (`w.alpha_rel`) rather than the
instantaneous one. Expressed per distance rolled, not per second — measured 63% of a step reached
after **0.533 m at 8 m/s and 0.500 m at 30 m/s**, i.e. the same distance at very different speeds,
which is the proof it is a tyre property and not a frame-rate or speed artefact.
**Surface-derived `By`**: the fixed `By = 10` is gone. Lateral stiffness now derives from where
each surface peaks — `peak_alpha_tarmac` 9 deg, `peak_alpha_gravel` 14 deg — exactly as `Bx`
already did longitudinally. Measured peaks land on 9.0 and 14.0 deg exactly. Gravel now slides
deeper and more progressively before letting go; that gap IS the surface difference.
**CoM height** is an export (`com_height`, still -0.45) so raising it toward -0.30 is a slider A/B
rather than a code edit.
Stability checked on the STRAIGHT drag strip (the asphalt ring is curved, and testing there first
gave a false 0.544 rad/s "weave" that was just the road): peak yaw **0.000 rad/s at both 1 m/s and
250 km/h** — no shimmy, no weave.
`hs_blowoff` baked to **0.45** (user's call after the B2 drive).

**B5 — prune found nothing to prune, which is the point.** Every retired system had already been
cleaned up by the phase that retired it: `_t_drive`, `torque_rise_time`/`torque_fall_time` (A1),
`lsd_lock` (A3), `rear_grip_cut` and `brake_force` (A5), `spring_k`/`damper_c`/`arb_front`/
`arb_rear` (B1) and the interim single `zeta` (B2) are all absent from the code — the only
surviving mentions are comments explaining what was removed and why. Tuning panel audited: **83
spec rows, 83 HELP entries, zero rows missing help and zero orphaned entries.** The two M1-only
rows (`engine_power`, `launch_boost`) are deliberately kept — the panel skips any row whose
property the loaded car lacks, which is what lets one panel serve both vehicles.
`docs/ROADMAP.md` updated: M15 marked done, and the Tier-3 torque-delivery entry now carries an
explicit **"do not resurrect `_t_drive`"** warning, since that entry still describes a system A1
replaced and a future session reading it cold would otherwise rebuild it.

## 2026-08-13 (later still)

**B2 CLOSED — drive verdict: "feels good".** Asymmetric digressive damper accepted.

**Suspension travel cut from 500 mm to 320 mm — the "vertical budget" was never the problem.**
Symptom this closes: *"all four corners bottom out on the rally loop"*, *"suspension bottoming
going uphill at 100 km/h"*, and the instinct that follows it — *"the car needs more travel"* /
*"raise the ride height"*. It does not. Real gravel WRC cars run **250-300 mm of TOTAL wheel
travel**; this car had 500 mm, i.e. **373 mm of BUMP travel alone — more than a real rally car's
entire stroke — and it still pegged 100%**. Travel was never the constraint, and the ride-height
lever taken earlier (0.45 → 0.50) made it worse, not better. Ground clearance had reached 538 mm
against a real gravel car's ~300 mm.
Measured on the rally loop at ~100 km/h, 500 mm vs 320 mm: peak travel 100% in both, 4/4 corners
pegged in both, frames on the stops **50 → 177**, and — the counter-intuitive part — **peak Fz
28.8 kN → 23.1 kN**. Less travel produced LOWER peak loads, because the spring keeps building
force over the whole stroke: at full compression it made 12.1 kN of spring force at 500 mm
against 7.7 kN at 320 mm. The inflated travel was manufacturing its own load spikes.
Static sag is unchanged at 127 mm (springs untouched, B1 is drive-verified), so sag is now 40% of
total travel and bump travel is 193 mm; body clearance 358 mm.
**What to expect, and what NOT to diagnose as a bug:** the car now rides its bump stops often
(177 frames vs 50). That is correct — a real rally car on rough gravel is on the stops constantly.
It is also exactly why the stop wants to become **hydraulic** (velocity-sensitive, dissipating
energy as heat) instead of the current pure displacement spring, which stores the impact and
hands it straight back. That is the outstanding B3 revision, and it is now the ONLY remaining
suspect for bottoming harshness: B2 was tested and disproven as the fix (it cut peak load 23% but
slightly increased stop contact), and travel is ruled out by the numbers above.

## 2026-08-13 (later)

**B1 CLOSED — drive verdict: "feels good".** The derived suspension setup is accepted, and the
verdict covers the 5 cm ride height and the `chassis_mass` slider fix as well, since both landed
before the drive. B2 is now unblocked.

**Tuning panel: A–Z ordering and a live explanation banner.** The B1 drive surfaced that
`roll_gradient_target` was unintelligible — and the cause was structural, not that one label: the
panel was ~76 sliders in one flat list, in source order, with no explanation of any of them
anywhere in the game. Every control now carries a one-line explanation, shown in a fixed banner
under the title on hover (and as the native tooltip), and the list is sorted alphabetically so a
control can be found by name. Each explanation opens with the system it belongs to — ENGINE,
DIFF, SUSPENSION, TYRE — because alphabetical order scatters related knobs and the tag is what
carries the grouping. Coverage is verified: 76 of 76 sliders have help, with no orphaned entries.
*Convention added: a phase that adds a tunable adds its HELP line in the same commit.*

## 2026-08-13

**Drag strip extended to 4 km, with markers and barriers.** `strip_x1` now derives from a new
`strip_len` (4000 m) instead of being hand-set, so the strip re-marks itself if the length
changes. Distance posts every 100 m down both shoulders as a single MultiMesh (taller and orange
on each kilometre), a billboard call-out per kilometre, and a W-beam guard-rail arc round the far
lip of the runoff pad — 46 collision panels, 183 posts, beam top 0.75 m. `_guard_rail(polyline)`
lays panels and posts along any polyline and is reusable for new areas. *Note for top-speed runs:
at 259 km/h you need ~174 m to stop but there are only 91 m from the 4 km mark to the rail, so be
on the brakes by the 3.9 km post — or raise `runoff_r`.*

**B3 travel budget resolved — the car is jacked up 5 cm.** `rest_length` and `max_travel` 0.45 →
0.50, settling the item B3 left open. Ride frequencies deliberately untouched: stiffening them
would walk back the softness B1 exists to provide. Spring rates derive from corner mass and ride
frequency rather than ride height, so static sag in metres is unchanged — what changed is the room
above it. Measured: no corner bottoms at rest, and the bump stop now engages from 0.40 m instead
of 0.36 m, about **+4 cm of free bump travel per corner, +15% total**. Costs ~5 cm of CoM height
and so ~16% more roll moment, so **B1's roll couple wants a re-check on the next drive**.

**Fixed: the car-weight slider desynced the body from its own suspension.** `mass = chassis_mass`
is assigned once in `_ready()`, and the Tab panel's "Car weight" row drove the RigidBody's `mass`
only — so `chassis_mass`, the single authority for corner masses, roll gradient, the tyre load
reference (`_mu_load`) and rolling resistance, stayed at 1250 whatever the slider read. The row now
drives `chassis_mass`, and `_derive_setup` keeps the body's `mass` following it, so a live weight
edit re-rates the whole car. Only reachable by moving the slider to an extreme, which is why a
stress test found it and normal driving never would.

**Stress-test findings (user drove every slider to its goes-faster extreme).** None of these are
defects; they characterise the model's edges. Recorded in full in `docs/ROADMAP.md`.
- **Top speed is a numeric clamp, not a force balance.** 490 km/h is the wheel-spin clamp
  (±400 rad/s × 0.34 m = 489.6 km/h), with the valve-float ceiling (1.35 × redline through 6th)
  landing within half a km/h of it by coincidence. `top_speed_kmh()` knows about neither, so the
  speedo it graduates can under-read by >100 km/h at extreme settings.
- **The ~1 km stop from 490 km/h is correct physics.** Probed and swept: `mu_long` 0.9 → 856 m /
  1.13 g, 1.6 → 589 m / 1.65 g, 2.6 → 433 m / 2.22 g. With `drag_k` slidered down to 0.05 the aero
  term falls from ~13 kN to ~0.7 kN, so nothing but the tyres slows the car. An earlier attribution
  blaming the weight slider was wrong and has been corrected in the roadmap.
- **The car pogos above ~400 km/h, and it is underdamping — not aero.** Coasting with no input,
  suspension load collapses below 15% of static weight on 0% of frames at 299 km/h, 4% at
  468 km/h and 34–45% at 489.6 km/h. With `drag_k` at 0.0 it is unchanged (drag is a central force
  with no vertical component and no downforce model exists); with `zeta` 1.2 it drops to 3%, and
  2.5 to 0%. **This is B2's target and its headless success metric** — do not "fix" it by raising
  `zeta`, which would undo B1's compliance.
- **Nothing has ceiling behaviour.** Engine torque holds flat above redline instead of collapsing;
  tyre temperature reaches 128–299 °C against an 85 °C optimum with no upper bound. The model is
  well-behaved inside its envelope and simply extrapolates outside it.

**Planning.** Arc D (`docs/PLAN-stages-ground-map.md`) planned: the ground map and real
point-to-point stages, built on Arc C1's roughness field. **Settled decision: new maps go in a NEW
area — the existing circuits, centre patch and 4 km strip stay untouched as the calibration bed**,
because every baseline the project has is expressed in their terms. C1's execution prompt written.

## 2026-08-12

- **Fixed the real top-speed limiter:** Godot's default linear damping (COMBINE mode) was capping
  the car around 130 km/h. The 3rd-gear-redline ~140 reading was a separate red herring.
- **Speedo scales to the car's real top speed**, circular see-through dial.
- **A real engine thermal model** plus a cluster restyle; bottom-right outside-view cluster with
  warning telltales for the exterior cameras.
- **Camera:** right-stick look-around, click to glance behind.

## 2026-08-11

- **B1 — derived suspension setup.** `spring_k`/`damper_c`/`arb_*` are gone; springs come from
  ride frequency (1.4/1.6 Hz), dampers from `zeta` 0.65, bars from a target roll gradient and front
  roll couple, re-derived each tick so live edits and drive-mode CoM shifts both re-rate the car.
  First drive exposed the inside driven wheel overheating: the bars were sized only to reach the
  roll-gradient target, so they solved to zero and the springs' own distribution set the balance
  (43.4% front against a 55% setting). `_derive_setup` now enforces the couple first. **Still
  awaiting its drive verdict.**
- **B3 — bump stops, brought forward ahead of B2** because B1 testing bottomed. Progressive cubic
  stop over the last 20% of travel, sized off each corner's own static load; `w.bottomed` is now
  available to M7 as a clean hard-hit puncture trigger (not yet wired).
- **A4 and A5 closed, both drive-verified.** A5's first attempt was rejected as "way too strong"
  and reworked so sliding tyres take their force direction from the slip velocity.
- Cabin work: analog tacho and speedo dials, restyle, binnacle clipping fixed.
- Plan: Arc C added (surface roughness, self-aligning torque, wheel input, FFB), then C1 inserted
  ahead of the FFB phases.

## 2026-08-09 – 2026-08-10

- **A3 differentials drive-verified**; diff presets `[1]/[2]/[3]` marked a permanent keeper.
- **A4 shift model + launch and stability assists**, including a money-shift guard; stability
  assist later fixed for cutting power through ordinary corners.
- **DualShock 4 support** in an Assetto-Corsa-style rally layout — analog pedals live.
- Plan: the reusable headless input-probe harness pattern recorded in §0.

## 2026-08-04 and earlier

Initial repository snapshot: **M0–M10 complete plus the drivetrain arc through Phase A3.** That
covers the procedural stage (three concentric circuits, drag strip, deformable centre patch), the
combined-slip Pacejka tyre model with load sensitivity, the two-inertia engine and clutch driveline,
selectable differentials, tyre temperature/wear/punctures, the damage model, pace notes over OS TTS,
time-trial ghosts with sector splits, surface wear, and the live tuning panel. See the milestone
history in `docs/ROADMAP.md` for the detail behind each.
