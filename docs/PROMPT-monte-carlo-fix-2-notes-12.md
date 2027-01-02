# Monte Carlo: gentler asphalt edge, livelier strips

From an independent test of b31e62f on 2027-01-01. Normal maps, step, grip at the edge, headlights and
daylight brightness are good: keep them. Start from b31e62f. L/R = side in driving direction, numbers = km.
Work only in `rally-monte-carlo-3`, `rally-sim` and your own files in /tmp. Do not list or read the home
folder or other projects, and never ask for access to them.

1. **The car's underside catches the step.** Coming back onto the asphalt at about 7 degrees and 30 to
   40 m/s, the solid body hits the edge for one tick. Worst at MC3 4.49 R, MC4 4.47 R, MC8 6.38 R and
   MC9 6.22 R: at 40 m/s the typical turning jolt rose from 0.06-0.13 to 0.17-0.40 rad/s, the upward kick
   from at most 1.2 to 1.7 m/s.
   - In a trial, a slope 30 to 34 cm wide (`lip` in `tools/mc_edges.py`) at the same height about halved it.
     Make the slope at least that wide, rounded at the top and bottom, and the step lower where the ground
     still rises towards the road or the car comes in compressed. Target: the values of e8ea50f.
   - The step must still be seen: the broken dark side face can be drawn steeper than the slope the car
     feels, within about 5 cm.
   - Test with the car from `origin/main` (its body differs from the one in your branch): 13 runs at each
     of the four places, at 30 and 40 m/s, old against new. The big jolts were all on right-hand edges: find
     out why, and check left edges just as much.
2. **From the driver's seat the strips still look fairly even.** They now vary from 0 to 1.1 m, but it is
   seen mainly from low beside the road. Make it read at driving height: stronger difference in colour and
   relief between gravel, dirt and grass, grass tongues that reach the asphalt, a few wide gravel or mud
   patches where cars cut the inside of bends, and a few places where one side has almost no strip. Keep the
   asphalt width, edge lines and olive grass.
3. **MC6 4.20:** the hillside is only slightly darker than before. Bring it to the brightness of the
   hillsides 200 m before and after.
4. **MC2 catch fence:** at 10 points the gap under it grew by up to 1.7 cm. Close it.
5. **MC1 3.02 L:** no rail there, and a car at 40 m/s and 30 degrees ends 35 m down (also on older versions).
   Add a rail of the kind used nearby, as long as the drop, and look for other drops over 3 m next to the
   road that have no rail.

Speed, resolution and effects as in notes 11. Pictures before and after from the driver's seat. Commit
after each point and end with "notes 12 finished" and what you could not check.

## Added after an early test of 40b5438

The jolt is cured (MC3 4.49 R 0.40 to 0.13 rad/s, as on e8ea50f), and the rounded 38-42 cm slope stays. But
the step the driver asked for is largely gone: only 2 to 10% of the edge on MC1-4 and 23 to 46% on MC5-9 is
still more than 1 cm below the old ground. It was 64 to 77%. From the driver's seat no step is visible.

- The `load` fade in `tools/mc_edges.py` removes up to 88% of the step. Use about .50. In a trial the jolts
  were 0.15 (MC3 4.49 R), 0.10 (MC4 4.47 R) and 0.08 rad/s (MC8 6.38 R), which is fine. Where the road is
  slow, such as in and just after hairpins, keep the whole step.
- The slope alone does not look like poured asphalt. Draw the dark, broken side face along nearly the whole
  edge, also where the felt step is small, and judge it from the driver's seat in daylight and at night.
- Forget the question about right-hand edges. Left edges jolt just as much where there is a step.
