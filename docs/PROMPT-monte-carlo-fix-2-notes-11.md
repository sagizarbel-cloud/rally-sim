# Monte Carlo: a road that looks poured on the ground

From the person who drives the game, 2027-01-01, in their words: "add normal maps to the asphalt and whats
close to it on MC, and also make a small stair from the asphalt, like it was poured on top of the ground,
and make the side stripes of the ground be a bit less straight, so it wont look so symmetrical".

Start from e8ea50f. Applies to all nine sections. L/R = side of the road in driving direction, numbers = km.
Work only in `rally-monte-carlo-3`, `rally-sim` and your own files in /tmp. Do not list or read the home
folder or other projects, and never ask for access to them.

Look at photos and onboard videos of these roads first: how thick the asphalt edge is, how it crumbles, how
gravel, grass and dirty snow creep over it.

1. **Normal maps** on the asphalt and on what lies next to it: verge, gravel, grass edge and the foot of
   the banks, about 4 m each side.
   - SHAKEDOWN and the starting map already have this. Reuse their pictures and method from `origin/main`:
     `assets/ground/`, `tools/ground_detail/make.py`, `shaders/stage_ground.gdshader`, and the changelog
     entries of 2026-12-29 (normal maps). None of this is in e8ea50f, so copy the pictures, the
     `ground_detail` value in `project.godot` and the Tab switch under the same names.
   - Known traps: large dents on asphalt make it shine like rippled water, so keep them under about
     0.5 mm. The verge and hillside shader has its own Burley light, with a sun normal that
     points straight up on purpose: add the relief on top of that, and to the separate normal for the
     headlights. Average daylight brightness must stay as it is now: compare pictures.
   - Keep the base colours, the olive grass, the worn line, patches and edge lines as they are. On ice and
     packed snow the stones should be mostly filled in. Headlights must light the road as far as now.
   - Fade the relief out with distance, and read only the pictures a pixel shows. "Ground detail" OFF
     gives today's look.
2. **A small step at the asphalt edge.** The asphalt is a layer lying on the ground: a dark, slightly broken
   side face, 3 to 5 cm high, varying along the road and sometimes buried by gravel, grass or snow.
   - No step at walls, bridges, village kerbs, junctions, or the start and finish.
   - What is seen is what the wheels feel. Make the drop in the collision too, as a short slope about 10 to
     15 cm wide and not a vertical face, so a wheel neither catches on it nor jumps. The ground already
     falls about 22% from the edge: the 3 to 5 cm come on top of that slope.
   - The asphalt keeps its height, width and grip. Lower the ground beside it and blend back to today's
     height within 1 to 1.5 m, and within 0.7 m where there is a rail, post or wall (rail faces stand about
     0.75 m out). Nothing may float and no gap under a rail may grow.
3. **Less straight side strips.** Every strip beside the road (gravel, dirt, grass edge) now keeps its
   width (the verge is 1.36 m on both sides almost everywhere) and runs parallel to the asphalt. Let the widths wander differently on the left and right, slowly
   over 5 to 30 m with small irregular bites on top. Here and there grass reaches the asphalt or gravel
   spreads out. Let the asphalt edge wander too, but only outwards, by up to about 10 cm. Calculate it from
   position and seed, with no visible repeat.
   - The mesh has one row of points per metre. Bites finer than that may be drawn by the shader only, as
     long as the drawn edge stays within about 5 cm of the step the wheels feel.
   - Keep the stored road width for the edge lines and barriers. Use one shared function for the extra 0 to
     10 cm of asphalt in the mesh and in the grip. Grip off the asphalt stays as it is.
4. **Left over from e8ea50f:** at MC7 4.93 L cars go through the barrier. The hillside at MC6 4.20 is still
   a little too bright.

**Check:** on MC2, MC5, MC6 and MC8 drive off and back over the edge at a shallow angle and at 30 degrees,
at 15, 30 and 40 m/s, both sides, at places without a rail: no jump, catch or spin that e8ea50f does not have. Drive all nine to the
finish without resets. Take pictures before and after from the same places, from the driver's view and from
low beside the road, in daylight and at night.

**Speed:** same resolution and effects. Aim for at most 0.3 ms more than e8ea50f in the slowest stretch.
Time it only when the Mac is on mains with no game open. Otherwise skip it and say so. Do not close a game
window that you did not open.

Commit after each of the four points. End with "notes 11 finished" and what you could not check.
