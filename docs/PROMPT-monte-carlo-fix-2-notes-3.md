# Fix pass 2: what is left after 8f54cb3

Tested 2026-12-23 on a copy of `astra/monte-carlo-3` at 8f54cb3, all nine sections.
L/R = side of the road in driving direction, numbers = km.

**Fixed, leave alone:** the line in the sky, evening and night light on houses, false resets,
the bank checker, the biggest road humps. Road steps, grip order, driven line, pace notes,
building footings, trees clear of asphalt, spectators and the map picker also still pass.

## Fix, most important first
1. **Barriers stop too early.** Total length went from 29.0 to 16.2 km. Removing rail beside flat
   ground was right, but too much went at real drops. In the ram test 524 of 685 cars were held:
   93 left past an end or through a gap, and 68 bounced and left on the opposite side. None went
   through a continuous rail, but escapes within about 4 m of an end count as past the end, so
   check whether some rail ends give way. Protect the whole hazard, including the run-out before and after it, on both
   sides where a rebound can reach a drop.
   - Longest falls: MC2 5.23 R (24 m), MC8 6.14 L (22 m), MC3 2.34 L (21 m), MC2 0.10 L (18 m),
     MC1 1.57 R (15 m, held before), MC4 0.15 L (15 m), MC9 0.89 R (14 m).
   - Hillside falling more than 8 m within 20 m of the road, with no barrier or house: 6.5 km,
     up from 3.6 km. Look for hazards that far out, not only within 8 m. MC4 3.19 L is an 8.6 m
     drop 8-12 m from the road. MC5 4.28 L still has a 2.0 m drop within 8 m.
   - Keep the flat stretches free of rail (now 2.8 km, was 13.6 km).
   - Remove the stray bent piece of rail halfway through MC9. Move the right-hand barrier at
     MC4 3.20 off the asphalt edge.
2. **Speed.** Limit 14.2 ms at 2880x1800. Independent medians agree with your table within 0.3 ms.
   MC5, MC7 and MC9 pass. Over at their slowest stretch: MC1 16.0 (km 1.45), MC2 15.8 (0.55),
   MC3 15.7 (3.85), MC4 15.2 (2.45), MC6 15.1 (1.35, and 14.4 at its opening), MC8 14.6 (6.95).
   Cost here is mostly per pixel. No lower resolution, and no effect turned down to pass.
   Say what each change saves.
3. **MC3 km 0.91.** At about 40 km/h on ice the car slid into the rock bank and got stuck, twice
   out of two; at 29 km/h it passed. Give the bank a face the car can slide along and leave.
4. **Walls.** MC1 5.90 L (6.9 m), MC3 5.44 R (6.7 m), MC8 5.52 and 5.69 R (5.9 m, was 3.7 m).
   Your own checker fails every section except MC6.
5. **Road.** Smooth the sharp crest at MC3 1.42. The car body touches the road at about 40 km/h at
   MC1 1.94, MC3 1.43, 2.42, 2.50, 3.52 and MC4 2.87, 3.83, 3.87.
6. **Looks.** Big hotels are plain boxes; broken pale stone patches, clearest in the MC5 hairpin;
   bare hills in MC6 and MC7; trees are darker than before. Detail comes from pictures, not geometry.

7. **Headlights go dark on climbs** (sagi, 2026-12-24). At night the road goes black 20-30 m ahead
   while far walls stay lit. `_batch()` in `scripts/mc_ribbon.gd` fills every normal with
   `Vector3.UP`, so a climbing road is lit as if it were level. Give the road and its shoulder
   their real slope normals; the code is at the end of this file. It was tested on a ribbon made
   from the MC2 centreline, not yet inside this build. The play build may already have it: keep
   one copy. Check the same MC2 climb at night and at noon, before and after.

## Finish
Commit after each item. Drive every section on the FINAL build, after the last change: the drives
in `docs/MC_FIX2.md` were done before the last road, barrier and reset changes. Then retime all
nine sections and list what is left.

## Code for item 7
Add above `_batch()`:

```gdscript
## The surface's own normals, so a lamp near the road lights it on a climb. With every normal straight
## up, a road rising g per metre is shaded as if the lamp were below it once distance > height / g:
## the WRC97's lamps (0.63 m) on Turini's 7% went black 9 m ahead while the walls stayed lit.
static func _slope_normals(verts: PackedVector3Array, idx: PackedInt32Array) -> PackedVector3Array:
	var sum := PackedVector3Array()
	sum.resize(verts.size())
	for i in range(0, idx.size(), 3):
		var a := idx[i]
		var b := idx[i+1]
		var c := idx[i+2]
		var face := (verts[b]-verts[a]).cross(verts[c]-verts[a])     # area-weighted
		if face.y < 0.0:
			face = -face                                             # the ground faces up
		sum[a] += face
		sum[b] += face
		sum[c] += face
	for i in sum.size():
		sum[i] = sum[i].normalized() if sum[i].length_squared() > 1e-12 else Vector3.UP
	return sum
```

In `_batch()`, after `normals.fill(Vector3.UP)`:

```gdscript
	if key in ["road","grit"]:
		normals = _slope_normals(arr[Mesh.ARRAY_VERTEX],arr[Mesh.ARRAY_INDEX])
```

Leave the flat normals on snow banks, trees and buildings: real ones would change the daytime look.
