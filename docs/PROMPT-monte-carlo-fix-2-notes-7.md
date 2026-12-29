# Monte Carlo: what the test of d783fa0 found

Tested independently on 2026-12-29 on a copy of d783fa0, compared with 4561e55. If your notes-6 work
already fixed something here, say so and skip it. L/R = side of the road in driving direction,
numbers = km.

**Better:** the three big falls (MC9 4.06 R, MC7 5.59, MC5 4.94 R), the crest at MC4 1.38, MC3 walls
(places over 5 m: 30 to 6), and grass on MC6, MC7 and MC9. All nine sections were driven to the end
at 40 km/h with no resets.

## Fix, in this order
1. **Speed.** d783fa0 was timed on 2026-12-29 on power at 2880x1800. Median ms in the slowest
   stretch, limit 14.2: MC1 16.3 (km 1.45), MC2 16.6 (0.55), MC3 15.5 (3.85), MC4 15.5 (3.95),
   MC5 14.3 (5.35), MC6 15.5 (1.35), MC7 14.5 (2.55), MC8 14.5 (1.75), MC9 14.0 (5.05). The MC6
   opening is 14.6. It is not faster than 4561e55. For MC1 and MC2, find out which part of the
   picture costs the most by switching one part off at a time at the slowest place, and fix that.
   MC5, MC7 and MC9 rose by 0.7 to 1.1 ms and also got the most new barrier; that is not proven to
   be the cause, because other work ran during part of the test.
2. **MC9 4.04-4.06 R.** Cars that leave at 4.04 still get past the barrier start; one fell 4.2 m.
3. **Rebounds.** 611 of 700 test cars were held, 637 before. 71 bounced off a barrier and left on
   the other side, 40 before. All of them ended on level ground. Worst: MC8 2.96-2.98 L and
   MC4 2.77 L. Look at the angle and bounce of the barrier before adding more of it.
4. **Too much barrier.** The total grew from 32.6 to 49.2 km, counting both sides, mostly on MC5,
   MC7, MC8 and MC9. Rails and walls now line places that were open, such as the start of MC6, MC7
   and MC9, and a wall stands in front of the house at MC9 4.06. A real road has a rail where a car
   would really fall. Where the ground stays level for 20 m, use one only if a car can still roll on
   down to the drop, and remove the rest.
5. **MC3 walls.** 47 places over 2.5 m, the highest 6.1 m at 5.43 R.
6. **MC3 0.57-0.93.** On road tyres the scripted car gets stuck near 0.87 at 50 km/h. The game now
   fits studded tyres on this section, and with them it gets through, so this comes last.
7. **Ground close to the road.** The new pasture picture looks smeared and blurry near the car. On
   MC7 there is a hard edge where the grass meets the brown hillside, about halfway along.
   MC1 to MC5 and MC8 are still brown.
