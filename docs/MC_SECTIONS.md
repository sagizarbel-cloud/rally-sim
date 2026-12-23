# Monte Carlo · Eight-section drive review

[Launch commands](COMMANDS.md#monte-carlo-preview) · [147 survey pictures](../.mc-cache/sections.html) · [Engine survey](../.mc-cache/tests/finalsurvey.log) · [Jolt checks](../.mc-cache/tests/verified.log) · [Repeat bake](../.mc-cache/tests/repeat.log)

Use the local branch `astra/monte-carlo-sections` in `~/rally-monte-sections`. The previous MC2 build stays in its original worktree. All images and test logs linked here are local to the new worktree.

The checker column includes the original nominal length and independent turn tests. The road column is the maximum height error against the intended bank and crown under a 25 cm Jolt grid. The scripted driver uses throttle, brake and steer inputs at low speed. Times measure completion rather than rally pace. Cost is the opening fullscreen median in the existing quick benchmark, with the difference from [SHAKEDOWN](../.mc-cache/tests/bench0.log) in parentheses. That baseline was 15.12 ms on the same M1 at 2880 × 1800, on AC. The opening stretch cannot predict a whole stage.

| Section | km | Checker | Road | Drive | Frame (Δ ms) | Inferred |
|---|---:|---|---:|---:|---:|---|
| [MC3 TURINI DESCENT](../.mc-cache/sections.html#mc3) | 5.692 | Pass | 1.81 cm | [581.57 s](../.mc-cache/tests/drive3.log) | [10.40 ms](../.mc-cache/tests/bench3.log) (-4.72) | Cold patches and masonry runs |
| [MC1 LA BOLLENE](../.mc-cache/sections.html#mc1) | 6.025 | Turns 7/9 | 1.35 cm | [673.33 s](../.mc-cache/tests/finaldrive1.log) | [12.19 ms](../.mc-cache/tests/bench1.log) (-2.93) | Bore height and bridge sides |
| [MC4 MOULINET](../.mc-cache/sections.html#mc4) | 5.517 | Length short | 2.91 cm | [573.67 s](../.mc-cache/tests/drive4.log) | [11.52 ms](../.mc-cache/tests/bench4.log) (-3.60) | Tunnel profile and village roofs |
| [MC8 FONTBELLE](../.mc-cache/sections.html#mc8) | 7.197 | Pass | 0.88 cm | [737.07 s](../.mc-cache/tests/finaldrive8.log) | [11.28 ms](../.mc-cache/tests/bench8.log) (-3.84) | Snow retention under tree cover |
| [MC7 AUTHON](../.mc-cache/sections.html#mc7) | 7.003 | Turns 2/3 | 1.49 cm | [680.06 s](../.mc-cache/tests/drive7.log) | [10.31 ms](../.mc-cache/tests/bench7.log) (-4.81) | Exposure of shaded cuts |
| [MC5 SISTERON](../.mc-cache/sections.html#mc5) | 7.980 | Turns 7/8 | 0.80 cm | [831.64 s](../.mc-cache/tests/drive5.log) | [10.05 ms](../.mc-cache/tests/bench5.log) (-5.07) | Barrier type and buildings |
| [MC6 SAINT-GENIEZ](../.mc-cache/sections.html#mc6) | 6.305 | Turns 0/1 | 0.49 cm | [598.02 s](../.mc-cache/tests/drive6.log) | [11.35 ms](../.mc-cache/tests/bench6.log) (-3.77) | Winter ground cover and facades |
| [MC9 THOARD](../.mc-cache/sections.html#mc9) | 8.096 | Turns 5/6 | 1.17 cm | [797.25 s](../.mc-cache/tests/drive9.log) | [10.26 ms](../.mc-cache/tests/bench9.log) (-4.86) | Town boxes and hillside detail |

## What the data changed

- The surveyed road in MC5 and MC6 is 4.0 m wide, despite the brief describing wider roads. MC7 and MC8 narrow to 3 m. MC9 is 4 m on the timed section. All eight have supplied width values. No fallback width was needed.
- The Sisteron route starts at 0.66 on the adjustable MC winter control. With MC2's 0.48 setting, the lower elevation of the Sisteron passes left even Fontbelle practically dry. The chosen difference models a morning 2.16 °C colder. It changes the climate input shared by road pictures and tyre grip. Based on the baked elevation and sunlight, the fraction of stations reaching the ice transition is about 28% at Fontbelle and 11% at Authon. It rounds to zero at Sisteron, Saint-Geniez and Thoard. These are estimates, not weather observations.
- The two-sided T2 edge dashes are inferred from sustained widths of at least 5.2 m. They run the timed length of MC3, on MC1 from the start to about 1.65 km and from 1.71 km to the finish, and on MC4 to about 5.50 km. MC5–MC9 remain unmarked. No new centre stripes or open-drop exceptions were assumed.
- The IGN structure flags locate decks and bores. Geometry is inferred from the road edges, with tunnel arch spring points 3.7 m above the deck and a crown at 5.4 m. Bridge sides approximate the exposed fascia. The sections do not model a fully traversable second world above tunnels or beneath every bridge.

## Checks that still fail

MC4 is 5,517.2 m against 5,600 m. The supplied polyline is 5,552.5 m before matching, the unfiltered IGN path about 5,536 m. Both route totals pass. The 15 m turn match is unchanged. On MC1 the local turn at 3.033 km reaches only 133.4°, and the 184° turn at 4.194 km peaks 16.9 m from the reference. MC7 reaches 128.6° near 2.341 km. At the unmatched end turns on MC5, MC6 and MC9 the local 70 m changes are only 56.5°, 13.5° and 16.8°. The supplied traces each reverse near their endpoint. MC6's brief actually lists zero hairpins. See [MC2 survey history](MC2_REVIEW.md) for the original evidence. No invented turns or shifted gates were used to force a pass.

The remaining eight sections have zero road gaps, errors over 3 cm, uncovered rises over 30 cm/m in the first 8 m of verge, or worse wheel-track samples across five weather settings. The scenery audit uses actual indexed meshes and found zero uncovered drops, roof overlaps with tree centres, or barrier segments crossing the road. Each section fits the 15 MB section budget including its elevation grid and panorama, with shared texture assets counted separately.

## Visual limits and credits

The [MC2 texture sources](MC2_REVIEW.md#image-sources) and [IGN and OpenStreetMap data credits](MONTE_CARLO.md) apply throughout. Each additional ridge image is an offline rendering of the real elevation grid and the same CC0 sky, anchored at an exposed high station in that section. The near shell changes with position, but the distant panorama stays fixed. Some slopes look bare, the forest can look flat from overhead, and the snow boundary is still visible in places. Buildings use simplified oriented boxes, with unsupported sites omitted. Rooflines, village details, chapels, spectators and signage are incomplete. The engine loads the selected section up front. Pictures and the benchmark were checked using Godot 4.4 directly from the source tree. A standalone app export was not tested.

### Local aerial spot checks

IGN ORTHOIMAGERY.ORTHOPHOTOS, viewed through Géoplateforme WMS in Lambert-93. These 240 m squares were used for comparison only. They are outside the game and Git. The comparisons cover one area per section and do not confirm the winter conditions or every roadside detail.

- Midpoints of [MC3](../.mc-cache/tests/ortho3.jpg) and [MC1](../.mc-cache/tests/ortho1.jpg) show denser forest than the game, particularly on the downhill side. The [MC4 finish](../.mc-cache/tests/ortho4.jpg) has a denser mix of small roofs, driveways and yards than the simplified village.
- The closed canopy in [MC8](../.mc-cache/tests/ortho8.jpg) contrasts with the exposed scree in [MC7](../.mc-cache/tests/ortho7.jpg). Both are visible in the game, though the ground on the latter looks too uniform.
- [MC5](../.mc-cache/tests/ortho5.jpg) has wooded bends and small clearings, while [MC6](../.mc-cache/tests/ortho6.jpg) opens onto pasture. The [MC9 finish](../.mc-cache/tests/ortho9.jpg) lies among fields outside the town. The small tree belts between those fields are underrepresented.

The Cols Cyclisme galleries for [Turini from the west](https://www.cols-cyclisme.com/prealpes-de-nice/france/col-de-turini-depuis-d-2565-c140.htm), [Turini via Moulinet](https://www.cols-cyclisme.com/prealpes-de-nice/france/col-de-turini-depuis-sospel-c141.htm), [Sisteron](https://www.cols-cyclisme.com/prealpes-de-digne/france/col-de-fontbelle-depuis-sisteron-c1007.htm) and [Thoard](https://www.cols-cyclisme.com/prealpes-de-digne/france/col-de-fontbelle-depuis-thoard-c2583.htm) provided roadside comparisons only. The game simplifies the stonework and lacks some prominent roadside trees and signs. A painted centre stripe in one Turini photo could not be located precisely enough to assign a stretch.
