# Monte Carlo: next round after 4b04424

This list comes from your own closing report at 4b04424 and from sagi's drives. An independent
test of 4b04424 on all nine sections is running on a separate copy. Its results will be added at
the end of this file, under "Independent results". Read this file again before you start each item.

## Fix, most important first
1. **Barriers.** Repeat the full impact test on all nine sections, not only the 45 targeted spots.
   For every escape, say whether the car went past an end, bounced to the other side or pushed a
   rail end aside, and fix that cause. Protect the run-out before and after each drop, including
   hillsides that fall more than 8 m within 20 m of the road. Keep flat stretches free of rail.
2. **High walls.** 295 sampled positions are still over the 2.5 m connected-face limit, mostly on
   MC3. Terrace or grade them where the survey doesn't show a cliff, and keep the road width.
3. **Speed.** Limit 14.2 ms at 2880x1800 for the slowest stretch of every section. Six are over.
   Find out what the slowest stretches draw that the fast ones don't before changing anything.
   The cost is mostly per pixel: overlapping tree cards, large transparent areas and expensive
   ground shading are the first suspects, not yet proven. No lower resolution, and no effect
   turned down to pass. Say what each change saves.
4. **Headlights on climbs.** Sagi's play branch `claude/project-thread-j5mogj` has two tested fixes
   in `scripts/mc_ribbon.gd`: 7bb45dd (road and shoulder normals) and f05bb7a (hillside, rock,
   walls and trees). Bring both in, keep one copy if you already have a version, and compare an
   MC2 climb at night and at noon.
5. **Looks.** Bare village ground, repeated building details, tree cards visible from above, abrupt
   rock edges and the 12 missing buildings. Detail comes from pictures, not from more geometry.
6. **Survey.** MC2 and MC4 are still short, and six sections have turns that don't match the
   reference. Fix what the data supports, and list what it doesn't.

## How to work
- Work in `/Users/sgyzrbl/rally-monte-carlo-3` only. Commit after each item.
- Other tests may be running on this Mac. Run at most two Godot copies at once, and time frames
  only when no other Godot is running, the Mac is on power and nobody is using it.
- After the last change, drive every section from start to finish and retime all nine.
- Finish with what is fixed, what is left and what was not measured.

## Independent results
Not in yet.
