# Astra fix pass 1: Col de Turini (paste into the Codex chat that built the map)

```text
GOAL
I drove MC2 COL DE TURINI. The atmosphere, the shape of the road and the feel of ice and asphalt were
convincing: keep them. Four things were not, and this pass fixes them on MC2 through the shared code,
so that the other eight sections inherit the fixes:
1. The road has stair-like bumps and the ground beside it is jagged, worst at hairpins.
2. Textures, trees, buildings and mountains look poor for what they cost: too much geometry, too
   little picture.
3. Walls and guard rails are lacking.
4. Grip must reward the line other cars have driven.
Do not start scenery on other sections. Stop when MC2 is ready for me to drive.

START FROM
Branch claude/monte-carlo-combined (local, worktree /Users/sgyzrbl/rally-monte-combined): your map
merged with the current game. Make a new branch astra/monte-carlo-2 from it in a new worktree, then
merge origin/claude/project-thread-uxi5x1 (or origin/main, if PR 13 is merged by then). That brings
fixes that are already done. Keep them, do not redo them:
- centreline.gd nearest_point() returned the wrong side on the outside of bends. It tilted the road
  the wrong way and made 0.4 to 0.55 m bumps and jumping wall tops.
- pace notes are graded by the driven line. Your sections must use that path (by_line).
- road_reset.gd puts the car back after 12 m off the road. Point it at the active MC section.
Follow CLAUDE.md, as before. All boundaries of the first task still apply, except where this prompt
changes them.

WHAT WAS MEASURED (positions are km from MC2's start line; L/R in driving direction)
Probes, logs and pictures: /Users/sgyzrbl/rally-mc-diagnosis-2026-12-22/
A. The centreline is a chain of straight pieces. 80% of its 1 m steps do not turn at all; the turning
   sits in corners ~5 m apart, up to 75 degrees at km 5.914 and 43 degrees at km 5.844. Width jumps
   5.5 -> 15 m and back within 1 m at the col.
B. The whole hillside is squeezed into 4.5 m beside the road (stage_area.gd sample_at). 92% of the
   stage has over 1 m of height change within 1 m, 2 to 6 m past the edge. Worst: km 0.930 L (8.3 m),
   2.141 L, 2.078 L, 0.875 L, 0.971 L, 1.934 L, 0.738 L.
C. Where hairpin legs run close, "nearest road" flips from one leg to the other and leaves a cliff:
   6.4% of the stage. Worst: km 1.302 L, 1.320 L, 1.342 L, 1.437 L, 1.451 L, 1.528 R, 1.550 R, 1.678 R.
   The stacked-leg handling covers only one 45 m tile.
D. The 1.4 m ground grid cannot draw a 5.5 m road or a bank, so edges look sawn.
E. Your 5 cm check only tests tile seams. Road height error is printed but cannot fail, and the
   verge is never sampled. That is why the checks passed.
F. 54 of 167 wall pieces are 6 m or shorter; a parapet floats up to 4.6 m at km 1.426 L. 9 of 32
   buildings stand on ground falling over 3 m (one wall is 18 m tall, km 5.799). 14 trees grow inside
   buildings. There are no guard rails.
G. Distant mountains are about 60% of all triangles, 190k to 240k, against 18k on SHAKEDOWN. Walls and
   buildings are one mesh for the whole stage, so all of it is drawn into the shadow map every frame.

1. ROAD AND VERGE: what done looks like
- A smooth centreline with continuous curvature that stays within the 1.0 / 2.5 m survey tolerance,
  and width that changes gradually, as a real road does.
- The road, its shoulders, ditch and the first metres of bank are their own strip of geometry that
  follows the road, drawn and collided from the same data. The coarse ground meets its outer edge
  without a gap. No flat 1.4 m grid triangles on the driven surface.
- Beside the road the ground has believable earthwork: bank slopes, rock cut or retaining wall. A
  vertical face is always a wall or rock mesh, never a stretched ground triangle.
- Between stacked legs, both legs shape the ground between them together, at any tile boundary.

2. LOOK: pictures instead of geometry
The rule for this pass: LESS GEOMETRY, MORE DETAIL. The detail comes from images, not from triangles
or shader maths. A good 2D picture of a tree seen from a distance looks far better than a 30-triangle
shaded 3D tree, and costs less. Steer everything toward the tricks that made Colin McRae Rally 2 and
Richard Burns Rally look convincing on weak hardware. This replaces "prefer procedural shaders" and
"no painted mountains" from the first task.
For each kind of object, ask first: can a picture do this from where the driver sees it? Use real
geometry only where the car touches it, where it is within a few metres, or where the outline or
parallax would give the trick away.
- Trees: pictures by default. Make a small atlas of real-looking trees (fir, spruce, larch, bare
  beech and oak, snowy versions) from CC0 photos, or by rendering detailed trees offline from several
  directions with their lighting. Show them as one card facing the camera, or two crossed cards close
  to the road. No low-poly 3D trees at any distance. A real trunk only where the car can hit it.
- Forest: rows of trees as long strips with one picture of a whole treeline, layered up the slope for
  depth. Beyond that, forest is part of the hillside's picture.
- Mountains: a picture of the REAL view. Render the real 20 km terrain offline with good snow, rock,
  forest and light, then show it as a painted backdrop behind the stage. Keep a very light 3D shell
  only for hills near enough to shift as I drive. The skyline must still match the real one.
- Buildings: plain boxes with rich facade pictures: shutters, windows, stone, stains, roof tiles. Paint
  the depth and shade into the picture. Nothing small modelled in 3D.
- Rock faces and walls: photo textures with cracks, moss, ice and shade painted in, on simple shapes.
- Rails, fences, signs, branches, grass tufts, spectators: cut-out pictures. Collision stays simple.
- Road: photo-based asphalt with patches, tar seams, cracks and dirty edges as strips and decals,
  because that is where I look most.
- Light and shade baked into the textures and vertex colours. Soft painted shade under trees, walls
  and houses. The car keeps its real shadow.
- Sky: a good photographic January sky that matches the sun direction and haze.
Textures of 256 to 1024 are fine, shared in atlases. Vary size, mirror, tint and picture so repeats
do not show. Record the source of every image; only CC0, or made by you.
Where these tricks usually fail, and must not here:
- Hairpins look DOWN on trees, where cards look flat. Use pictures rendered from higher angles there.
- Cards must not spin visibly, pop, shimmer, glow against the haze or have white or dark outlines.
  Their light, colour and fog must match the ground they stand on, at every time of day.
- Cards stacked deep cost fill rate on the M1. Cut each card close to the picture's outline, use hard
  cut-outs instead of blending, and use one strip instead of many cards in the distance.
- Keep distant walls and buildings out of the shadow map, and split them so unseen ones are skipped.
Prove it: build one 300 m stretch this way first, near km 5.9 with the col and the mountain view. Put
it beside the current version in pictures from the driver's eye, with triangle counts and frame cost
for both. Go on only if it looks better AND is cheaper; otherwise improve the pictures first.

ROAD MARKINGS (part of the look)
- On some stretches, paint white lines along both edges of the asphalt, like a normal French road.
  They are there to help me judge scale, width and where the car is, so I must see them clearly from
  the driver's seat and well ahead into a bend.
- Real French size: 15 cm wide, 3 m dash and 3.5 m gap (type T2, width 3u with u = 5 cm). Source:
  https://equipementsdelaroute.cerema.fr/IMG/pdf/iisr_7epartie_vc_20250404.pdf
- Set them about 15 cm inside the asphalt edge (my choice; the rule gives no distance), at a constant
  distance as the width changes. Add a centre line only where the road is at least 5.2 m wide and
  imagery shows one.
- Put them where imagery shows them. Where it does not tell, choose the wider, better kept parts, the
  col and the villages. Marked stretches are long (at least 200 m), begin and end at a believable
  place such as a junction, village or change of asphalt, and leave the narrow old parts bare. List
  which stretches have lines, and which of those are from imagery and which you chose.
- Worn, cracked and dirty in places, and hidden where snow or ice covers the road. Crisp at a
  distance, without shimmer. They follow the smoothed road edge, never float, and add no bump.
  No grip change.

3. WALLS AND GUARD RAILS
- Every drop of more than 2 m within 5 m of the edge has a barrier: low stone parapet at hairpins and
  old masonry, steel W-beam rail elsewhere. Leave one out only where imagery shows an open edge, and
  list those places.
- Continuous runs that follow the smoothed road edge, with proper ends, no stubs, nothing floating or
  buried. Retaining walls meet the ground at top and bottom.
- They are solid, and a car sliding along one does not snag on joints.

4. GRIP ON THE DRIVEN LINE
- Cars before me have cleaned a line. It follows how a rally car takes the road: wide in, clipping the
  inside, wide out, not simply the centre. It has two wheel tracks about 1.5 m apart.
- On frost, ice and snow, grip in the tracks is always better than beside them. Away from the line
  the ice is fresh and slippery. Today, in snowy settings, clearing snow exposes ice and makes the
  tracks WORSE on 22% of the stage; that must be impossible at any weather setting.
- On dry road the line makes little difference. Loose dirt collects off the line in corners.
- Compute it across the road for each wheel, not from the 1.4 m grid, which loses half the effect. The
  picture uses the same line; now the dark wheel mark is painted 1.45 m from centre, the grip at 0.8 m.
- The verge is not asphalt: it has almost full asphalt grip now. Give it grass, gravel or snow.
- Sliders in the Tab panel: how clean the line is, and fresh-ice grip.

PROVE IT, with checks that can FAIL
- Before fixing, extend the checker so that it fails on the current build at the places listed above.
- Road surface: sampled every 0.25 m along and 0.25 m across on the collider the car drives on, no
  bump over 3 cm from the intended smooth surface.
- Verge to 8 m from the edge: no height change over 0.3 m within 1 m unless a wall or rock mesh
  covers it; no jump where legs meet.
- Tracks at least as grippy as beside them at weather 0, 0.25, 0.5, 0.75 and 1.
- Edge lines stay on the asphalt, 15 cm +/- 5 cm inside its edge, along every marked stretch.
- No floating, buried or road-crossing scenery; no trees in buildings; no unprotected drops.
- All earlier checks still run on all nine sections. Two known failures to resolve or explain: MC2 and
  MC4 are about 70 m short, and six sections fail the hairpin match. If the reference is at fault,
  show me evidence; do not loosen a check.
- Frame cost: bench MC2 and SHAKEDOWN alternately, three times each, on a cool, plugged-in Mac with no
  other game window open. Report cost per system. The limit stays 1.5 ms over SHAKEDOWN.
- Pictures from the same camera positions before and after: km 0.93, 1.32, 1.43, 4.34, 5.91, the widest
  mountain view, and driver's eye every 500 m. Look at each one critically and fix what is wrong.

WHEN YOU STOP, GIVE ME
The command to play it, one table of checks, before/after pictures, cost per system, and an honest
list of what still looks weak. If the look or the frame limit cannot be reached in Godot 4.4, tell me
which measured cost blocks it. Do not start moving to another engine.
```
