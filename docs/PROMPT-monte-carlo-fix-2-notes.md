# Notes for Astra while finishing fix pass 2 (independent test of MC2 at 3c58fa0 + uncommitted files)

Good: verge grip follows the weather and never beats the road, snow covers the verge, 80 of 80 ram hits
held, 32 of 32 buildings stand on their bases, no tree card over the asphalt, and banks over 1 m per
metre fell from 72% to 9% of the stage. Finish these with the rest of ASTRA-PROMPT-fix-2.md:

1. SPECTATORS ARE 5 KM AWAY. In tools/mc_ribbon.py the line `feet[:,::2]=xy0.mean(0)+...` overwrites z
   without the -5000 that xyz() applies. Confirmed on MC2, MC5 and MC9; probably all nine. Fix, rebake
   all nine, and add a check of their distance to the road and that they stand behind a barrier.
2. THE BANK CHECK STILL CANNOT FAIL. mc_surface.gd exits 0 on 945f43d, because rock-textured ground there
   answers on the same collision layer as the panels. On the new build every ground triangle steeper than
   28% within 9 m becomes a "retaining" panel, and every panel is accepted. Judge a wall by its shape,
   height and slope, not by its label; the check must fail on 945f43d as committed.
3. HAIRPIN FACES, km 1.28 to 1.72, are near-vertical and up to 13.3 m high (km 1.714; also 8.3 m at 1.528
   and 1.678, 6.7 m at 1.302, 6.1 m at 1.451). Break them into terraces with lower dry-stone walls.
4. BARRIERS: a 2.7 m drop at km 0.191 R has none. 3.5 km of barrier now stands beside nearly flat ground;
   keep it only where imagery shows it.
5. LOOK: evening light changes only the road and ground, not sky, trees or houses. Trees are snowy while
   the ground at weather 0.48 is bare brown nearly everywhere. The hotels at the col are identical blocks on
   blank stone bases up to 6 m high. Stone walls repeat one pattern and go very dark in shade. Near hills
   seen from km 4.0 and the col show facets and almost no trees. A loose pale piece, probably a rail end,
   sticks out on the left just past km 3.0. Some conifers are obvious mirror images.
6. FINISH: commit item 8, take new pictures after the last bake, run the road, ram, drive and picture checks
   on the other eight sections, and measure frame cost. The new shadow, barrier and forest meshes have not
   been measured.
