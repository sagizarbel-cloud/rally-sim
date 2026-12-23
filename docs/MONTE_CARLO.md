> Historical first pass. See [MC2 review](MC2_REVIEW.md) for the shared road and visual assets and [section results](MC_SECTIONS.md) for the eight subsequent builds.

# Monte Carlo survey preview

The nine imported sections use the same Centreline, StageArea and StageChunks as SHAKEDOWN. Selection is per launch. The generator, relaxation, gravel berms and rut displacement are bypassed. [Commands and checks](COMMANDS.md) cover the workflow.

## Sources and licensing

* Road segments, carriageway widths, relative structure levels and MC2 building footprints come from [IGN BD TOPO](https://geoservices.ign.fr/bdtopo). MC2 vegetation polygons come from [IGN BD Forêt V2](https://geoservices.ign.fr/bdforet). Downloaded via the [Géoplateforme WFS](https://data.geopf.fr/wfs/ows?SERVICE=WFS&REQUEST=GetCapabilities).
* Terrain comes from [IGN LiDAR HD](https://geoservices.ign.fr/lidarhd) bare-earth MNT in Lambert-93, sampled at 1 m through [Géoplateforme WMS](https://data.geopf.fr/wms-r/wms?SERVICE=WMS&REQUEST=GetCapabilities). The 32 m background uses ELEVATION.ELEVATIONGRIDCOVERAGE.HIGHRES. The same layer returned repeated blocks at 1 m in this area. The native Lambert-93 lidar layer resolved this. IGN orthophotography was used for visual reference only.
* © IGN, retrieved 22 December 2026, [Licence Ouverte 2.0](https://www.etalab.gouv.fr/licence-ouverte-open-licence/). The project transformed, sampled and combined the sources.
* Route selection and independent turn checks use the supplied traces, © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), via Overture Maps 2026-12-16, [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). The combined route database is provided under ODbL 1.0. This attribution covers the data separately from the game code.

## How to interpret the data

Each source route is matched to a connected graph of BD TOPO road vertices. Cost is segment length weighted by squared departure from the supplied route. Each gate is projected onto that path. The outermost road extensions choose connected continuations by road number and direction. Gate placement and extension choice are inferred. Sections overlap by 150 m at either end. The projection check rejects grid distortion above 1 in 2000. The horizontal origin in each JSON is Lambert-93 easting and northing in metres. In Godot, east is +X, north is −Z and the area origin is (0, 0, −5000).

The road binary begins with two little-endian 32-bit counts, stations and blocks. Each station contains five float32 values for local X, altitude, local Z, full width and January direct sun exposure. Each 64 m block stores two signed 32-bit coordinates, a 65 × 65 signed decimetre grid and a 16 × 16 byte forest mask. Backgrounds share a 1500 × 1500 signed decimetre grid per route. Negative sentinel cells beyond survey coverage are omitted. Where the near mesh ends the lower background can show a visible transition. The widest views near the Italian border have incomplete coverage.

Height is inferred from a robust fit to the lidar and the road Z values. Missing Z values are interpolated along the same road. Structure levels are proxies for bridge and tunnel spans. The JSON lists each such metre relative to the start gate, with positive levels above ground and negative below. Terrain conflicts are zero-based station indices including the approach. Width fallback indices are metres relative to the gate. No width fallback was needed in this bake.

Winter exposure samples nine January hour angles at 44° N and tests terrain along each sun ray. Forest shade, lapse rate, traffic clearing, crossfall, banking and grip ratios are estimates. Weather in the streamed mesh and tyre queries interpolates the same vertex field on the full-detail grid. The Tab controls apply to imported roads. The existing sound mix and asphalt effects respond to that field. Dedicated snow audio and snow spray are absent.

MC2 building heights use the survey where available and otherwise assume 6 m. Wall finishes, windows, roofs, vegetation instances and placement of parapets and retaining walls are procedural guesses. The wall rule uses terrain rise four metres beyond the shoulder. Building outlines near the driving corridor can be skipped for clearance. The small spectator groups and tape are illustrative. Other sections only have road and terrain data. Separate bridge and tunnel models, drainage, guard rails and the full crossroads layout remain unfinished.


## Measured results on 22 December 2026

The checker reads game-exported Centreline stations and gate distances. Horizontal error is distance to the matched IGN line at the stations and halfway along each segment. The reference is the same survey used for construction, so this measures import fidelity, not absolute survey accuracy. Height error compares stations to IGN MNT outside flagged spans. All errors and lengths are in metres. The bridge and tunnel columns give sample count and p95 terrain separation, not deck or bore measurement error.

| Section | Length | XY p95 / max | Height p95 | Turns matched | Bridge | Tunnel | Failed checks |
|---|---:|---:|---:|---:|---:|---:|---|
| MC1 | 6041.0 | 0.001/0.123 | 0.110 | 7/9 | 150 / 8.35 | 66 / 54.91 | hairpins |
| MC2 | 6130.0 | 0.000/0.142 | 0.107 | 5/9 | 203 / 8.55 | — | length, hairpins |
| MC3 | 5706.8 | 0.000/0.112 | 0.224 | 8/8 | — | — | — |
| MC4 | 5533.7 | 0.001/0.143 | 0.217 | 6/6 | 122 / 10.87 | 59 / 40.62 | length |
| MC5 | 7993.1 | 0.000/0.120 | 0.027 | 6/8 | 129 / 4.16 | — | hairpins |
| MC6 | 6308.1 | 0.000/0.083 | 0.031 | 0/1 | 40 / 0.63 | — | hairpins |
| MC7 | 7014.1 | 0.000/0.235 | 0.032 | 2/3 | 19 / 4.02 | — | hairpins |
| MC8 | 7210.3 | 0.000/0.235 | 0.039 | 6/6 | 63 / 2.31 | — | — |
| MC9 | 8111.8 | 0.000/0.192 | 0.036 | 5/6 | 76 / 6.18 | — | hairpins |

Both totals pass the 1% test. Turini measures 23,411.47 m and Sisteron measures 36,637.41 m. The MC2 and MC4 gates remain at the projected supplied splits. No gate was moved to secure a pass. MC2 is 70 m short of 6,200 m and MC4 is 66.3 m short of 5,600 m.

The checker unwraps one-metre headings, detects local peaks of turn within 70 m and matches same-direction peaks within 15 m one-to-one. Counts differ from the brief's approximate table. Some supplied traces double back near the splits and the summit, so unmatched turns warrant manual review. No synthetic hairpins were added. The cached bake reproduced all 20 output files byte for byte. Each section including its shared background is below 10 MB.

The Jolt sweep sampled 662,803 vertical rays on nine sections. There were zero misses, zero non-ground hits and a maximum matching chunk-border difference of 0.000000 m. These are discrete checks. They do not prove every possible driving line, streaming order or vehicle speed. The largest edge-to-centre height difference on MC2 was 0.745 m near the width transition by the col. It includes crossfall and mesh interpolation. That location deserves a driving check.

A pure-pursuit driver used throttle, brake and steering actions with the normal physics. MC2 registered a 692.29 s run, with 1.28 m maximum lateral offset. A shader warmup error during that test was subsequently fixed. Camera captures use a separate frozen-car survey. Driver feel, sound and high-speed stability still require human assessment.

## Frame cost and visual review

Full-resolution Forward+ on the Apple M1, 2880 × 1800, with the existing benchmark's opening baseline at 25 m/s. The first full runs measured 15.91 ms on SHAKEDOWN and 21.21 ms on MC2, with substantial drift in MC2's later baseline while other checks ran. The subsequent 1,800-frame runs used the same benchmark and resolution, in sequence, after splitting the mountain mesh for frustum culling and projecting distant leafless branches as silhouettes.

| Final opening baseline | Median | p95 | Triangles | Draws |
|---|---:|---:|---:|---:|
| SHAKEDOWN | 33.46 ms | 62.30 ms | 459k | 461 |
| MC2 | 38.89 ms | 54.98 ms | 754k | 373 |

The median difference is **+5.43 ms**, above the +1.5 ms budget. The absolute times varied considerably between sessions. The opening benchmark only covers the first part of each stage. The full runs and the later measurements used different builds, so they do not isolate the speedup from any one change.

The [16 captures](../.mc-cache/views/index.html) are local in this worktree. The [camera command](COMMANDS.md) regenerates the PNGs. Reference material included an IGN orthophoto over the section and [Jérémie Forget’s valley photograph](https://commons.wikimedia.org/wiki/File:20080520_-_col_de_Turini.jpg). The latter shows the region in another season and is not a matched viewpoint. The overhead hairpin still exposes the near-terrain boundary. Buildings, roadside protection, road markings and tree silhouettes are simplified. The exact skyline at L’Authion has not been validated.
