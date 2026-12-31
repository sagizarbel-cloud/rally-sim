# Monte Carlo: make the low walls safe at high speed

From an independent test of 534698a on 2026-12-31. This is the best version so far: the grass is right,
the meadow views are open again, speed is unchanged. Only small things are left. L/R = side of the road
in driving direction, numbers = km.

Work only in `rally-monte-carlo-3`, `rally-sim` and your own files in /tmp. Do not list or read the home
folder or other projects, and never ask for access to them.

1. **MC9 2.787-2.815 R: new deep fall.** The rail with wire became a low stone wall there. A car at
   40 m/s and 30 degrees goes over it near 2.82 and falls 7.8 m, at 35 m/s 1.8 m. On 842d1df there was
   no fall. Put the rail and wire back on those 28 m. Then fire at 2.78 to 2.82 R with 35, 40 and 45 m/s
   at 25, 30 and 35 degrees.
2. **The other low walls.** Your tests use one fast shot per spot (40 m/s at 30 degrees), so more of the
   100 low walls may hide the same weakness, above all near their ends. Fire at every low wall and every
   opened piece with 35, 40 and 45 m/s at 25, 30 and 35 degrees, in the middle and within 10 m of both
   ends. Where a car falls more than 1 m, put the rail back, with wire only if the rail alone fails.
3. **Known spots:** MC8 1.49 R still falls 1.1 m and MC8 1.66 L 1.6 m. At MC2 3.21 R nobody falls any
   more, but all five cars leave the road.
4. **Looks, small:** the road side of the low walls on MC6 and MC7 is light and plain: give it weathered
   stone, moss and a few gaps in the picture. The hillside at MC6 4.20 is a little too bright, and so is
   the moss at MC3 0.90 R. Change nothing else about the grass.

No timing runs, resolution, effects, car physics and road grip unchanged. Commit after each fix and end
with "notes 10 finished", with a table of every piece you changed back.
