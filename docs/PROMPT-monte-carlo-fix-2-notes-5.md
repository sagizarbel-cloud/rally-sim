# Monte Carlo: next round after 4561e55

Tested independently on 2026-12-29 on a copy of 4561e55, all nine sections. L/R = side of the road
in driving direction, numbers = km.

**These pass, leave them alone:** road surface (largest error 2.5 cm), grip order, driven line, open
drops close to the road, walls on every section except MC3, resets, building footings, trees clear
of the asphalt, spectators, pace notes, map picker, fog. All nine sections were driven to the end
at 40 km/h with no falls and no resets. Both headlight fixes are in correctly.

## Fix, most important first
1. **Speed.** Time the opening and the slowest stretch of all nine sections on 4561e55 first. The
   Mac is on power now. Limit 14.2 ms at 2880x1800. At 8f54cb3 the slowest stretches were MC1 16.0,
   MC2 15.8, MC3 15.7, MC4 15.2, MC5 13.9, MC6 15.1, MC7 13.7, MC8 14.6 and MC9 13.3 ms. Find out
   what the slow stretches draw that the fast ones don't, then fix the biggest cost first. No lower
   resolution, and no effect turned down to pass. Say what each change saves.
2. **Three places where cars still fall.**
   - MC9 4.06 R: no barrier. All five cars left the road and fell 4-13 m. The steep part starts
     beyond 20 m from the road, so the 20 m drop rule misses it. Fix the rule, then check all nine
     sections for the same case.
   - MC7 5.59: cars that hit the left barrier bounce across and leave on the right at about 5.60,
     before the right-hand rail starts. All five speeds leave the road and three fall 3.8-5.2 m.
     Your own `--guards` test shows it.
   - MC5 4.94 R: all five cars get past the barrier end, worst fall about 4 m.
3. **MC3 walls.** 53 spots are still over 2.5 m, 30 of them over 5 m: 5.44 R (6.8 m), 5.32 R
   (6.7 m), 1.22 R (4.4 m), 4.99 L (3.4 m). Use the stepped ledges that worked on MC1, MC2 and MC4.
4. **Barrier beside flat ground.** 4.3 km, up from 2.0 km at 8f54cb3. Flat means less than 2 m of
   drop within 20 m of the road. Most is on MC2 (760 m), MC4 (723 m), MC1 (637 m), MC5 (501 m),
   MC3 (460 m) and MC6 (424 m). Remove it where a rebound can't reach a drop either.
5. **Rough spots.** MC4 1.38 has the sharpest crest on the map. MC3 0.63-0.91 on ice: at 50 km/h the
   car bounces between barriers and banks and takes 218 s for a 40 s stretch.
6. **Looks.** MC7 and much of MC6 are bare brown hills. Jagged pale stone patches inside the MC1 and
   MC5 hairpins, and jagged brown ones along wall feet (MC2 1.53). Box-shaped buildings. The tree
   strip at MC9 7.54 ends in a straight cut. Detail comes from pictures, not from more geometry.

## How to work
- Work in `/Users/sgyzrbl/rally-monte-carlo-3` only, and commit after each item.
- The lamps, the new car and the SHAKEDOWN work live on `claude/project-thread-j5mogj` and are
  merged separately. Don't copy them in. Keep `scripts/mc_ribbon.gd` as the single copy of the
  surface lighting.
- Time frames only when no other Godot is running, the Mac is on power and nobody is using it. If
  the Mac isn't free, go on with item 2 and come back to the timing.
- After the last change, drive every section from start to finish and retime all nine.
- Finish with what is fixed, what is left and what was not measured.
