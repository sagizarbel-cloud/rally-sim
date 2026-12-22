# MC2 COL DE TURINI · drive review

The branch `astra/monte-carlo-2` starts at the local combined map and merges `origin/claude/project-thread-uxi5x1` at 25f1402. It retains the bend sign correction, line-graded notes and RoadReset bound to the selected StageArea. [Launch and reproduce](COMMANDS.md#monte-carlo-preview) · [local matched pictures](../.mc-cache/mc2.html).

## The drive

The first drive confirmed the atmosphere, alignment, asphalt and ice. The new run needs a human verdict on the surface, on moving between tracks, on sliding along the barrier, and on the appearance of tree cards in motion. The automatic driver cannot judge those.

The [input-only drive](../.mc-cache/drive.log) completed the timed stage in 665.125 seconds. Maximum lateral offset was 0.78 m. This is a low-speed completion test.

The bake filters the horizontal survey and height at roughly metre stations, with extra smoothing where the radius approaches the road width. The tightest MC4 and MC9 turns need a smaller smoothing radius to keep the inside edge from folding. The centreline still uses linear interpolation between stations. It approximates continuous curvature. A Gaussian width filter with a 19 m scale replaces metre-wide jumps. A 20 cm crown, banked asphalt halves, sloping shoulders and shallow ditch inverts share edges with a constrained triangulation. All bordering shoulders contribute to intervening elevations with inverse-fourth-power distance weights. Rock-textured faces take slopes over approximately 28% close to the road. The entire collision surface shares one Jolt shape. View culling is by batch. These sections load their geometry up front.

The line uses the difference between short and long averages of signed curvature and leaves room for two wheel paths 1.50 m apart. The shader and wheel resolver use the same centre offset and 0.42 m falloff. Cleaning interpolates the weather-dependent grip toward dry asphalt, so snow clearing cannot uncover a worse coefficient. A small cornering penalty represents loose material. Both MC line cleaning and MC fresh ice grip are in Tab. The verge resolves as grass. The legacy and SHAKEDOWN physics paths are unchanged.

### Chosen markings and barriers

Both edges have 15 cm T2 dashes, 3 m on and 3.5 m off, on km 0–0.510, 2.760–3.180 and 5.470–finish. These are design choices for the opening, settlement and col approaches. None is claimed as imagery-confirmed. No centre line. Paint fades under ice and snow. The design inset measures to the outside of the stripe. Source for the pattern is the [supplied French road marking reference](https://equipementsdelaroute.cerema.fr/IMG/pdf/iisr_7epartie_vc_20250404.pdf).

The protective runs use both the source elevations and the finished ground. The bake expands hazard intervals by 14 stations at each end and chooses masonry for runs dominated by tight turns, steel elsewhere. There are no deliberate open-drop exceptions. The bottom edge has a 4 cm seating allowance and the ends taper. Beam art includes posts. Collision is a continuous sheet within each run. Some runs are conservative where the source hillside was reshaped.

## Evidence

The baseline is the merged game including the earlier sign correction. Its [failing sweep](../.mc-cache/before.log) detected 5,430 road errors over 3 cm with a 72.63 cm peak, a maximum rise of 8.35 m in one metre, 12,252 asphalt verge hits and 1,689 / 4,462 / 277 worse track samples at weather 0.5 / 0.75 / 1.

* [Quarter-metre sweep](../.mc-cache/finalcheck.log) covers 598,634 MC2 asphalt samples over whole metres of timed distance. Maximum deviation 1.255 cm. No gaps. Maximum unprotected rise 28.27 cm over 1 m. The terrain test excludes actual rock triangles via a separate ray mask. No asphalt verge hits or worse track readings at the five settings. Grip compares each track with the midpoint once per metre.
* [Indexed mesh audit](../.mc-cache/a4.log) counts 218,919 welded ground triangles, 6,570 barrier segments and 7,512 stripe samples at 12.02–15.05 cm. Both sides have zero uncovered drops on a quarter-metre grid extending 5 m from the edge. All 1,967 trunk colliders and the centres of the individual cards clear the 19 retained roofs. The check excludes 13 unsupported or conflicting buildings by construction. It does not verify every pixel of the canopy or every foundation edge.
* [Original collision checks](../.mc-cache/all9.log) have zero missing or non-ground hits. The old per-tile heightmap seam field has no meaning on a welded mesh. The separate topology audit catches open interior edges on MC2.
* [Nine-section survey output](../.mc-cache/allref.log) includes lengths, survey offsets, terrain comparisons, widths, deck counts, totals and sizes. Horizontal p95 is at most 0.167 m, maximum 1.525 m. Terrain p95 reaches 0.229 m outside spans. The 1 mm width check applies to the unmodified import. A second 1 mm check compares the game to the filtered widths. The largest section including its shared elevation grid is 14,249,739 bytes. Shared artwork is separate and occupies about 5.8 MiB.

### Remaining survey failures

The original failure thresholds remain active. Turini totals 23,349.07 m and Sisteron 36,580.59 m. Both totals pass. No timing gate moved. MC2 measures 6,114.86 m against 6,200 m. The supplied polyline measures 6,208.16 m, the projected IGN path about 6,132 m, and smoothing and chord sampling remove about 17 m more. The supplied line reverses by 180° at 5,888 m on two consecutive 11.4 m legs and by 175° just before the finish. The first reversal alone traverses 22.8 m without advancing. MC4 measures 5,517.21 m against 5,600 m. Its supplied line is already 47.49 m below the nominal target. IGN gives roughly 5,536 m and the remaining 19 m is lost to sampling and smoothing. These are real discrepancies. The reversals do not explain all the distance.

[Reference geometry](../.mc-cache/ref.log) and the matching report show where the 135° over 70 m detector differs. MC2 misses three peaks around the summit and finish, including one 15.88 m from the IGN line. MC5, MC6 and MC9 each miss one near the finish. The supplied final reversals are 167°, 179° and 174° respectively. MC7 reaches only 128.6° near its unmatched turn. MC1 misses one turn at 133.4° and a second where the game actually turns 184° but the peak fails the 15 m one-to-one position rule. These cases remain failures. No geometry was lengthened artificially and no matching radius was increased.

## Fullscreen frame cost

Apple M1, Godot 4.4 Forward+, 2880 × 1800, VSync off. Three alternating pairs on AC, MC2 first. Each configuration uses a 3 s settling period followed by 6 s of measurement. The camera follows the opening road at 25 m/s from 220 m after the start. Only the opening baseline is used for the limit. Each stage is restarted for every run. The Mac reported AC power and no thermal warnings. Temperature was not directly measured. The opening stretch has little building coverage, so these costs do not describe a crowded view at the col.

| Pair | MC2 ms | SHAKEDOWN ms | MC2 minus SHAKEDOWN ms | Baseline drift, MC2 / SHAKEDOWN ms |
|---|---:|---:|---:|---:|
| 1 | 12.56 | 15.04 | -2.48 | -0.30 / +0.02 |
| 2 | 12.45 | 15.09 | -2.64 | +0.00 / -0.25 |
| 3 | 12.30 | 14.90 | -2.60 | +0.02 / +0.11 |

Median paired difference **-2.60 ms** against a limit of +1.50 ms. [Local logs](../.mc-cache/pairs-20261222-191630/).

The estimates below subtract each feature-off median from its own opening baseline, then take the median across runs. These changes overlap and cannot be added. A negative change means disabling the feature made that sample slower. Small readings can be obscured by run-to-run drift. Hiding the terrain or road also removes pixels that would otherwise occlude the background. The sky row substitutes the Godot procedural sky.

| Feature | MC2 ms | SHAKEDOWN ms |
|---|---:|---:|
| Terrain, cuts and shoulders | +4.78 | — |
| Asphalt and paint | +1.72 | — |
| Buildings | +0.12 | — |
| Barriers | -0.04 | — |
| Trees | -0.51 | +2.27 |
| Sun shadows | +1.65 | +2.72 |
| Sky change | -0.12 | +0.05 |
| Fog | +0.85 | +0.88 |

## Visual limitations

The five fixed cockpit views at 5.750, 5.825, 5.910, 5.975 and 6.050 km had median frame cost 7.24 ms before and 5.42 ms in the pilot, with median visible triangles 387,559 and 93,204. The separate elevated camera had 253,791 versus 10,583 triangles but its ten-frame pilot timing was worse at 12.24 versus 4.36 ms. That short sample is outside the cockpit comparison. The full capture script now samples 80 frames there. The [gallery](../.mc-cache/mc2.html) contains the pilot and final drive survey.

The skyline comes from one summit panorama. It cannot match the changing skyline everywhere on a six-kilometre drive. The near shell still shows facets and its edge can be visible above the trees. Some rock cuts look uniformly tan. The cards can look thin from oblique angles, and distant trees, facades, shadows and markings need assessment in motion. The sloped shoulders and barriers are simple. Foundations and rooflines are simplified, and the col has fewer buildings. The sky is a low-sun photographic approximation. It does not rotate with every lighting preset. There is no separate spectator, grass tuft or sign pass.

## Image sources

All downloaded picture inputs come from [Poly Haven under CC0](https://polyhaven.com/license). The offline bake uses [Asphalt 02](https://polyhaven.com/a/asphalt_02) for the road, [Rock Wall 03](https://polyhaven.com/a/rock_wall_03) for cuts, [Old Stone Wall](https://polyhaven.com/a/old_stone_wall) and [Mossy Stone Wall](https://polyhaven.com/a/mossy_stone_wall) for masonry, [Plaster Stone Wall 01](https://polyhaven.com/a/plaster_stone_wall_01) for facades, [Grey Roof Tiles](https://polyhaven.com/a/grey_roof_tiles), [Snow 02](https://polyhaven.com/a/snow_02), [Gravel](https://polyhaven.com/a/gravel), [Winter Leaves](https://polyhaven.com/a/winter_leaves) and [Syferfontein 18d Clear Puresky](https://polyhaven.com/a/syferfontein_18d_clear_puresky). Winter leaves are retained in the material library. The additional Asphalt 05 download is unused. Original offline artwork includes the fir, spruce, larch, beech and oak projections, snow and overhead variants, forest strips, steel beam and post cut-outs, windows, shutters, patches and cracks. The mountain image composites the sky and an offline rendering of the [IGN terrain credited here](MONTE_CARLO.md). No runtime downloads.
