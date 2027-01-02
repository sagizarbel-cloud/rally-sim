# Monte Carlo: barriers first, then looks

Found by an independent test of a6154d8 on 2026-12-30. L/R = side of the road in driving direction,
numbers = km.

**What is good now, keep it:** all nine sections load without errors, the slowest stretches are 1.0 to
1.8 ms faster than d783fa0, the MC3 terraces have no face over 2.5 m, the MC9 4.04 fall is gone, and
the ground beside the asphalt is clearly better. Leave speed as it is. No new speed work in this round,
but nothing here may cost frame time either. Resolution and effects stay unchanged.

## 1. Put back the barrier that protects a drop (do this first)

About 1.7 km of barrier was removed, and part of it guarded real drops. 65 cars fired at 13 places in or
beside the gaps: 16 held (47 on d783fa0), 17 fell more than 1 m (4 on d783fa0).

| Place | Deepest fall now | On d783fa0 |
|---|---|---|
| MC6 4.55 R | 9.5 m | none |
| MC7 0.68 R | 9.3 m | 2.1 m |
| MC9 7.85 R | 8.0 m | none |
| MC5 1.02 R | 6.5 m | none |
| MC4 4.80 L | 5.3 m | none |
| MC7 6.68 R | 4.2 m | 1.6 m |
| MC6 1.63 R | 3.3 m | none |

The ground there falls gently at first and then keeps going, 4 to 7 m within 20 to 30 m, so a check of
the first metres misses it. Put barrier wherever the ground falls more than 4 m within 30 m of the road
edge. Leave it out where the ground stays level: too much barrier was the old problem.

Then fire cars at **every** piece that was removed since d783fa0, not only at the barrier that is still
there. The usual launch points follow the barrier, so they never test a gap. Goal: no fall over 1 m.

MC8 2.96 to 2.98 L still throws cars back across the road (1 of 15 held). There is no fall, so leave it
if a simple fix does not work.

## 2. Looks

1. **Too green for January.** Stronger than in 0776217, worst on MC5, MC7, MC8 and MC9. Use duller
   olive and straw tones mixed with brown and frost, matched to your winter photos.
2. **Repeating bushes.** The same pale yellow and coral-red ones stand everywhere and look bright and cut
   out in shade. Vary size, tint and mirroring, and darken them where the ground is in shade. Some grass
   tufts are a thin stick when seen from the side.
3. **Plants that hide the road** from driver height: MC1 3.51 and 3.81, MC2 1.11 and 1.58, MC4 3.33,
   MC5 4.98, MC7 5.75, MC8 2.38 and 6.72, MC9 0.91 and 7.52. Clear the inside of those bends.
4. **Plants in the wrong place.** 21 stand on the road side of a barrier. 10 hang more than 10 cm above
   the ground, the worst 33 cm at MC9 7.63. On MC1 3.81, bushes grow out of the stone walls.
5. **MC3 terraces** still read as one tall stone wall from the road, because the shelves are narrow and
   bare. Put grass, bushes and moss on the shelves, in the picture where possible.
6. **Ground close to the road:** still plain on MC8 and smeared in places on MC7 and MC9.
7. **Bare stone on MC1 and MC3:** add moss and dead leaves in the picture, not as geometry.

## Not needed

The fast MC3 descent on ice at 0.57 to 0.93: the game now fits studded tyres there, and with them the car
goes through at 40 and 50 km/h without a touch. Do no more work on it.

## When you finish

Commit after each fix. End with "notes 8 finished", the crash results for every removed piece, and
pictures of the same views before and after.
