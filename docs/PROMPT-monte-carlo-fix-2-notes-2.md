# Fix pass 2: independent test of all nine sections

Tested 2026-12-23 on a copy of `astra/monte-carlo-3` at 858e145 plus the uncommitted
barrier-height work (only MC3, MC4 and MC9 rebaked). L/R = side of the road, numbers = km.

**Leave as they are, they pass on all nine:** road surface (worst step 2.5 cm), grip order,
driven line, building footings, trees clear of asphalt, spectators, unprotected drops, map picker.

## First
Run `git status`. The barrier-height change is half done: finish it on all nine or replace it,
rebake, and commit before starting anything else.

## Fix, most important first
1. **Humps in the road**, probably errors in the height data; check the source profile first.
   MC3 km 1.02 (flat, then a 24% drop), 2.33 and 2.56 (short climbs on a downhill road);
   MC4 km 3.95 and 4.00 (22% and 25% drops). Correct the profile and keep the real climb.
   Then scan all nine profiles for the same pattern.
2. **Cars getting past barriers.** Height alone does not fix it: MC3 already has the taller
   barriers and held only 73/80 and 74/80. Trace each exit and fix its cause.
   - Independent spots: MC1 L3.68 R4.44; MC3 R0.86 L1.53 L2.34 L2.80 L3.55; MC4 R1.45 L4.67;
     MC5 L6.87; MC7 R0.15 L0.20 L3.73 L5.51 R6.10; MC8 L5.28 R5.38 L6.14.
   - Your spots: MC3 L0.57 L2.35 R2.67 L4.62 L5.37; MC4 L0.15 L0.89 R3.14; MC5 L0.15;
     MC7 L0.20 R3.08; MC8 R0.20; MC9 R0.89.
   - Target: no car passes a barrier that continues at least 11 m beyond the impact.
3. **High walls.** MC4 km 3.10 (12.8 m) and 3.27 (12.7 m), MC1 km 3.39 (8.2 m), MC3 km 5.31
   (7.9 m), MC2 km 1.53 (8.2 m, still one tall wall). Use terraces or a graded bank where the
   survey does not show a cliff.
4. **Bank checker.** It accepts a cliff of any height built from triangles up to 2.45 m tall.
   Measure the whole connected face, and show that it fails on the 12.8 m wall at MC4 km 3.10.
5. **Dashed vertical line in the sky**, in several sections. In a test, changing
   `filter_linear_mipmap` to `filter_linear` in the sky shader in `world.gd` removed it on MC9.
6. **Evening and night.** Evening turns houses deep red and hardly changes the trees; at night
   houses are solid black. Trees, houses and ground must take the same light.
7. **False resets.** 3 m past the edge the car can be sent back for "another leg": 2 places on
   MC2, 3 on MC3, 4 on MC4. A car that close to its own leg must be left alone.
8. **Barrier beside flat ground**: remove it where there is no drop, wall or house behind it.
   MC2 still has 2,140 of 4,302 m; MC5-MC9 have it on 62-88% of their barriers.
9. **Looks:** near-identical hotels at the col and one facade shared by every section; broken
   pale stone pieces between hairpin legs (MC1, MC2, MC5); distant trees smeared into vertical
   stripes (MC2 km 3.0); bare near hills; mirrored conifers.
10. `CHANGELOG.md` and `docs/ROADMAP.md` link to `docs/MC_FIX2.md`, which does not exist. Write it.

## Order and finish
The usage allowance is limited, so commit after each item, with 1-4 first. Rebake and retest only
the sections an item changes. Finish with the frame time of every section, at most 14.2 ms, or
say plainly that it was not measured. List anything left undone.
