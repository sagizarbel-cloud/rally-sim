# Astra fix pass 2: all nine Monte Carlo sections (for the Codex chat that built them)

```text
GOAL
All nine sections are drivable and fast. On MC2, checked independently: no road bump over 3 cm (it was
297 places), every drop over 2 m has a barrier, the driven line never grips worse than beside it, and
the frame went from 18.4 to 12.2 ms. Keep all of that. This pass fixes what is still wrong beside the
road and in the look, in the shared code, so that all nine sections get it. Prove it on MC2 first, then
roll it out to the others. Stop when all nine are ready for me to drive.

START FROM
astra/monte-carlo-sections (945f43d, /Users/sgyzrbl/rally-monte-sections). Make branch
astra/monte-carlo-3 from it in a new worktree, then merge the local branch monte-pass2-test (8caaf11,
/Users/sgyzrbl/rally-monte-test3): the current game, with my Xbox pad, the map picker that switches
sections while playing, close fog on [F] and the newer road reset. Keep all of those working and do not
redesign them. Two things need care in the merge:
- The colder start weather (0.66) of MC5 to MC9 is set only at launch. Picking a section in the map
  picker must set that section's weather too, and remove the previous section's skyline and scenery.
- Run Godot --import after the merge.
Leave the existing worktrees as they are and do not push. Follow CLAUDE.md. The earlier prompts still
apply except where this one changes them.
MC2 before/after pictures: /Users/sgyzrbl/rally-mc-diagnosis-2026-12-22/pass2/

WHAT IS STILL WRONG, in the order to fix it
1. GRIP BESIDE THE ROAD (all sections). The verge has a fixed grip of 0.80 in every weather. On MC2 at
   weather 0.75 it beats the middle of the road on 87% of the stage and the cleaned tracks on 36%. At
   their own start weather it already beats the tracks on 17% of MC3 and 10% of MC8. So cutting onto the
   snow is faster than driving the road. Done: the verge follows the weather like the road does, and at
   every weather it grips less than the road beside it. In the dry it stays about as it is now.

2. STEEP BANKS (measured on MC2; the same code runs everywhere). 72% of the stage has over 1 m of height
   change within 1 m, 4 to 8 m past the edge. Worst: km 1.325 (5.9 m), 1.528 R and 1.678 R (5.6 m),
   0.930 L (3.7 m), and nearly all of km 1.28 to 1.72. It passed because every slope over about 28% gets
   a rock texture and your checker skips rock. A texture does not make a cliff right.
   - Shape the ground between road and hillside believably: graded earth or snow banks where there is
     room, a rock cut or retaining wall only where the slope is truly steep (above about 45 degrees).
     On MC5, MC7 and MC9 more than half the "rock" is under 30 degrees: that is grass, scree or snow.
   - Between stacked hairpin legs, use terraces and dry-stone walls, as on the real road.
   - Rock and wall faces are their own shaped meshes, not stretched ground triangles.
   - Change the checker: steep ground counts as covered only by a wall or rock MESH, never by a texture.
     It must fail on the current build before you fix it.

3. ROCK. On MC2 it is one flat orange-tan texture with saw-tooth triangle edges against the snow, the
   most visible flaw. Your greyer, blended rock on the other sections is the right direction: bring it
   to MC2 and take it further on all nine. Done: rock in the real colour of each place, with layers and
   cracks, darker when wet, snow on the ledges, a soft broken edge into snow, grass or scree, and no
   repeat visible from the driver's seat.

4. SNOW BESIDE THE ROAD (all sections). A dark brown strip of constant width runs along both edges and
   stays brown when the road is snowed over. Done: verge and banks follow the same weather as the road,
   with a ploughed snow edge, and dirt and grass showing through unevenly. On MC2 the ground further out
   must follow the weather too, as it already does on the others.

5. SHADE (all sections). No scenery casts a shadow, and nothing shades the road or its edges, so it looks
   flat and pasted on. Bring depth back cheaply: forest and terrain shade baked into the road and ground
   for the sun's position, soft contact shade under trees, walls, rails and houses, and simple stand-in
   shapes for the few live shadows close to the car. It must stay right when I change the time of day,
   or fade to neutral shade. On MC2 live shadows still cost 1.6 ms: find out what is casting them and
   remove what cannot be seen.

6. FOREST AND DISTANCE. Forests are thinner than the aerial photos, mainly downhill on MC1 and MC3, and
   MC9 lacks the small tree belts between fields. The far hills are grey, faceted and nearly bare. Done:
   tree density follows the photos using treeline strips and painted forest, and the backdrop shows
   forest, rock, snow lines, valleys and haze from the real terrain, with no facets and no visible seam.

7. MISSING SCENERY. Many buildings were dropped (MC1 97 of 281 kept, MC2 19 of 32, MC3 1 of 19, MC4 105 of
   249, MC8 35 of 86). Put back every one that can be seen from the road, on stepped bases that meet the
   slope; distant villages can be pictures. List what you leave out and why. Give villages their
   rooflines and chapels. Put cut-out spectators in small groups at the col, the villages and the
   hairpins, behind the barriers and never on the road.

8. SMALLER THINGS, seen on MC2; check the others for the same. Road cracks repeat every 6 m. Some tree
   cards are thin slivers edge-on, and 11 reach over the asphalt. Three building walls float (up to
   0.76 m). At km 3.17 left the barrier let the car through in 2 of 80 ram tests. The driven line jumps
   sideways up to 1.37 m within 1 m at the col.

The rule for the look has not changed: less geometry, more detail, and the detail comes from pictures.

BUDGET
No section above 14.2 ms, fullscreen 2880x1800, on a cool, plugged-in Mac with no other game open. Do
not measure only the opening: also measure each section's heaviest stretch, and on MC2 the col and km
1.28 to 1.72. Report what each item above costs on MC2.

PROVE IT
- Every earlier check still passes on all nine sections, plus the changed bank check and a new one that
  compares verge and road grip at weather 0, 0.25, 0.48, 0.66, 0.75 and 1.
- Known survey differences may stay as you documented them. Do not bend the road to pass.
- Pictures: MC2 from the same spots as in pass2/, and three telling spots on every other section, at the
  section's own weather and at 0.75, plus one evening picture each. Look at every picture critically,
  next to real photos of the place, and fix what looks wrong before you stop.
- Scripted drive of every section: no false resets, no contact with scenery. Then switch through all
  nine sections and back in one session with the map picker.

WHEN YOU STOP, GIVE ME
The command to play it, one table of checks per section, the before/after pictures, the cost of each
item, and an honest list of what still looks weak. Commit locally, one commit per item.
```
