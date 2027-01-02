# Astra list 2: SNOW SHAKEDOWN

For GPT-6.3 Astra in Codex on the Mac. Written by Claude on 2027-01-02 after sagi's first drive of your
build plus Claude's changes (commit e9c872d). The rules of `docs/PROMPT-snow-shakedown.md` still hold.

## What sagi said after driving

> the snow shakedown works very well for this stage, tho the particles are very intensive on the
> performance, and the snow banks are even more intensive and drop the fps to 10-20 fps, also tho the
> banks work surprisingly well except the obvious, i think they should also 'lift' the car a bit, like
> hugging it- because the snow on top is less dense then the snow on the bottom and the center of mass of
> the vehicle is higher the the wheels, thus stopping the car from the wheels/generally lower then the
> center of mass would cause a lifting inertia on the vehicle if i got it right. another thing is maybe a
> soft normal map for the driven on snow. besides the performance improvements you have made very good
> progress on this stage, the last thing i think would tie it all together is subsurface scattering, tho
> it should be weighed against its costs.

> also a moderate change i wanted is the ruts in the snow to feel like 'rails' that steer the car to stay
> in them- because the other snow would have more resistance and the car goes easier in the path with less
> resistance

So the drive, the banks' braking and the look are liked. Keep them.

## Where and how to work

- sagi plays from `/Users/sgyzrbl/rally-snow`. Do not touch that folder now. From `~/rally-sim` run
  `git fetch origin`, then
  `git worktree add ~/rally-snow-2 -b astra/snow-shakedown-2 origin/claude/project-thread-290zhk`, import
  once, and work only there. Stay inside the rally folders. No push.
- One commit per part, in this order, with the part's number first in the message. Part 1 is the urgent
  one. Finish it completely before part 2.
- After part 1 write "snow 2 part 1 finished"; at the end write "snow 2 finished".
- Before each M1 speed run check that no other Godot is running (sagi may be driving) and that the Mac is
  on mains. If not, carry on with other work and run it later. Two speed rounds in all: after part 1 and
  at the end.
- Update `CHANGELOG.md`, `docs/SNOW-SHAKEDOWN.md` and, for any command, slider or key,
  `docs/COMMANDS.md` in the same commit.

## 1. Speed: no more 10-20 fps in the banks

What Claude measured (Linux, software renderer, so the milliseconds are not the M1's):

| 120 ticks of driving | whole tick, mean / p95 ms | wheels, mean ms | body plough, mean / p95 ms | snow powder, screens blended per frame: 3815652 / now |
|---|---|---|---|---|
| road, straight | 3.4 / 5.3 | 0.48 | 0.42 / 1.75 | 0.05 / 0.07 |
| road, drift | 4.7 / 8.9 | 0.68 | 0.35 / 2.16 | 0.26 / 0.32 |
| along the bank | 2.9 / 5.6 | 0.40 | 1.62 / 2.74 | 0.56 / 1.23 |
| sideways in the bank | 2.6 / 4.5 | 0.49 | 1.45 / 3.41 | 0.69 / 2.68 |

- Claude's thicker snow powder (bigger, more and longer-lived puffs in `snow_effects.gd`) blends four
  times as much as yours in a bank, every pixel lit and shadowed at 2880 × 1800, right in front of the
  chase camera. That is the first suspect.
- Digging in GDScript is the second. Each 5 cm cell costs dictionary lookups in `change()`, and a slow
  frame then runs more physics ticks (up to 8), which makes the next frame slower still.
- Not measured: the cost of `update_layer` on Metal, and the extra noise Claude put in
  `snow.gdshaderinc`.
- Your bench used a parked car, so it could not show any of this.

Do this:

1. Add a **driving** bench row: the same scripted 20 s on every run, with a stretch of road, a drift, 3 s
   along a bank, 3 s sideways in a bank and a fresh patch, by day and by night. Report median, p95 and
   worst frame for each piece, plus physics and process time, so a stall can be blamed.
2. Measure first, switching off one thing at a time: powder, spray, digging, uploads, snow shader noise.
   Write the table in `docs/SNOW-SHAKEDOWN.md`, then fix in order of cost.
3. Likely cures: fewer, better puffs (a soft picture with real shape instead of many round blobs), lit
   per puff and not per pixel, without shadow lookups, fading out near the camera. Dig on packed arrays
   with the tile looked up once per row, skip cells already at the floor, and put a hard limit on work
   per tick that drops detail, never force. Upload a tile at most once per drawn frame and only the
   tiles that are near.
4. Target on the M1 at 2880 × 1800: every piece of the driving bench within 3 ms (median) and 5 ms (p95)
   of plain driving on the same stretch, and no frame over 33 ms. If a target cannot be met, say which
   and why.

The flying snow must look at least as full as it does now, and the ruts as sharp. sagi does not accept
lower resolution, upscaling or a switched-off effect as a speed fix.

`tools/snow/probes/` holds Claude's probes: `dig_cost.gd` (tick cost), `overdraw.gd` (screens blended),
`pictures.gd` (stills). They are rough; replace them with something better if you like.

## 2. The bank lifts and hugs the car

Now: `resist()` sets the vertical force to zero and applies everything at the height of the centre of
mass, so the snow can neither lift the car nor tilt it.

sagi's idea is right in its main point, and the full picture has three parts:

- **Bearing.** Snow under the sump, sills and floor is squeezed and pushes up. Deep snow is denser, so
  the push grows faster than the depth (pressure-sinkage, as at the wheels). This is what lifts the car
  and, when it is deep enough, takes load off the tyres so it sits on its belly.
- **Wedge.** The raised nose and bumper ride up on the snow they push: part of the ploughing force points
  up, at the face that is buried.
- **Height.** The braking force acts low, at the centre of pressure of the buried part, denser at the
  bottom. Below the centre of mass that pitches the nose down and lightens the rear when driving
  straight in, and rolls the car towards the bank when it slides in sideways. Bearing and wedge work
  against that on the buried side. The sum should feel like a cushion that catches and holds the car.

Limits: squeezed snow does not spring back, so there is no bounce and no added energy. No launches: at
50, 90 and 130 km/h, straight, at an angle and sideways, both sides, upward speed of the body stays under
1.5 m/s and the car stays upright. Lift should be visible (Claude's suggestion: 5 to 15 cm at the buried
side at 60 to 90 km/h). Braking distances stay within 15 % of the table in `docs/SNOW-SHAKEDOWN.md`.
Reverse must still get the car out in every test dive. One slider for the strength, 0 gives today's car.

## 3. Ruts like rails

Now: the rut wall's side force is limited to 180 N per wheel, far too little to feel, and the ruts Claude
drew on the driven road exist only in the shader: `traffic()` in `snow_field.gd` does not know them.

- Make one rut shape, used by both the physics and the drawing, so the rut the driver sees is the one
  that holds the tyre.
- A tyre in a rut that moves sideways meets the wall: a side force that grows with wall height and how
  far the tyre has climbed, in proportion to the wheel's load. Outside the rut the looser snow drags
  more. Inside it the tyre rolls easier.
- The front wheels also turn gently towards the rut's direction, as a real steering wheel tugs, and the
  cockpit wheel shows it. The driver always wins.
- "Moderate" is sagi's word. Suggested measure: at 60 and 90 km/h, steering released, a car that enters
  the ruts at 2° follows them through a gentle bend where it runs wide today. Half steering climbs out
  within about 15 m without a snap or spin. In 20 cm fresh snow the car's own ruts hold more than the
  shallow ones on the driven road. Crossing ruts in a drift must not trip or jerk the car. Show the
  numbers before and after. One slider for the strength, 0 gives today's car.

## 4. Soft normal map for driven snow

Extend `tools/snow/make.py` with a tileable normal picture of packed, driven-on snow: soft tread prints,
small crumbs, smoothed polish along the road. Use it on the driven road, with a softer, rounder one for
banks and fresh snow if one picture can hold both. It should replace most of the noise Claude computes
per pixel in `snow.gdshaderinc` and so cost nothing or less. No visible repeat from the driver's seat, no
shimmer at speed, calm at a distance.

## 5. Light inside the snow (subsurface scattering), if it is cheap enough

Snow lets light in: soft edges between light and shade, a bluish glow inside ruts and in shadow, thin
bank crests that light up when the sun or a headlight is behind them.

- First choice: do it in the snow's own light function, which the stage already has, from the slope, the
  light's direction and the depth of snow we already know. Target: at most 0.3 ms on the M1.
- Measure Godot's built-in screen-space subsurface scattering once for comparison and write its cost
  down. Claude expects it to be too expensive at this resolution.
- Give it a Tab switch, and take pictures with and without: low sun behind a bank, noon, and night
  headlights. If the difference is hard to see, or it costs over 0.3 ms, leave it off and say so.

## Done means

- `./check.sh` clean on the default map and on all three shakedowns. All tests in `tests/` pass, with new
  checks for lift, rails and the work limit. Other maps drive exactly as before.
- The whole stage driven by script at rally pace, day and night, without reset.
- A final table: the driving bench before and after, parts 2 to 5 included.
- State plainly what you did not reach or test. Feel is for sagi to judge.
