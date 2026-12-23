# Monte Carlo · Fix pass 2

Local branch `astra/monte-carlo-3` in `~/rally-monte-carlo-3`. Start [MC2](COMMANDS.md#monte-carlo-fix-pass-2) and use the map picker to change sections. The car, Xbox controls, close fog on F and reset come from the local game merge. Input feel needs a drive on the Mac.

```bash
cd ~/rally-monte-carlo-3
/Applications/Godot.app/Contents/MacOS/Godot --path . -- --mc=2
```

[Local comparison gallery](../.mc-cache/fix2.html) · [Test logs](../.mc-cache/tests/) · [Original reference comparisons](MC_SECTIONS.md#local-aerial-spot-checks). Captures and source imagery stay on this machine outside Git.

## Results

The road column compares Jolt with the intended surface. Whole face gives the highest contiguous steep rise on either side. The next column counts failing station sides. Held counts launches staying within two metres beyond the edge throughout the test. Zero attempts means no rail at a requested location. A dash means no reported site. Turns are the original survey matches.

| MC | Road mm | Whole face m | Over 2.5 m | Held / tried | Fans | Buildings | Turns | Start ms | Slowest ms @ km |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 | 13.5 | 6.90 | 82 | 10/10 | 53 | 277 | 7/9 | 11.954 | 16.279 @ 2.952 |
| 2 | 12.5 | 3.90 | 32 | 4/5 | 30 | 32 | 6/9 | 13.249 | 15.756 @ 0.552 |
| 3 | 18.1 | 6.68 | 199 | 12/15 | 27 | 19 | 8/8 | 13.146 | 15.725 @ 3.852 |
| 4 | 29.1 | 4.42 | 23 | 10/15 | 51 | 247 | 6/6 | 14.93 | 15.242 @ 2.452 |
| 5 | 8.0 | 3.10 | 4 | 0/0 | 21 | 69 | 7/8 | 10.74 | 13.689 @ 4.152 |
| 6 | 4.9 | 0.00 | 0 | — | 15 | 127 | 0/1 | 14.067 | 14.963 @ 1.352 |
| 7 | 14.9 | 4.14 | 2 | 11/15 | 24 | 176 | 2/3 | 10.784 | 13.715 @ 5.152 |
| 8 | 8.8 | 5.94 | 29 | 10/10 | 15 | 81 | 6/6 | 10.917 | 14.563 @ 6.952 |
| 9 | 11.7 | 4.17 | 6 | 2/5 | 33 | 125 | 5/6 | 11.425 | 13.258 @ 0.252 |

The road probe covers 4,926,798 positions on 25 cm spacing. The nine collision sweeps found no missing ground, road intrusions or seam gaps. The grip checks use the same ground query as the wheels. They compare at 0, .25, .48, .66, .75 and 1 on the verge, and at 0, .25, .5, .75 and 1 on the line. The largest line movement is below 0.221 m per metre. The mesh audit checks foundations, road clearance, tree cards, painted edge offsets where present, drops and each spectator's feet. The outermost crowd member is about 2.15 m beyond the asphalt. A ray to the nearest asphalt edge must cross the barrier footprint.

The picker used both menu rows in one session, from MC2 through MC3, MC1, MC4, MC8, MC7, MC5, MC6 and MC9 back to MC2. All previous chunk objects were released. Each sky changed, winter switched between .48 and .66, and the furthest spawn error was 0.105 m rounded up. No controller input was simulated for this menu test.

On MC3 the original pursuit controller crossed the edge near km 0.912 by 27 mm. Earlier braking and a speed cap of 8 m/s let it finish. These changes apply only to the optional test driver. MC6's first concurrent headless run crashed in AudioDriverDummy on Godot 4.4. The backtrace is in [drive6.log](../.mc-cache/tests/drive6.log).

## Banks and barriers

The new checker on a clean archive of 945f43d exited 1 with 532,620 uncovered samples and a maximum 5.968 m change in 1 m. It reconstructs a separate probe from physical faces with nonzero run, at least 45 degrees and 0.16 to 2.45 m of rise, then intersects the actual test interval horizontally. A texture or panel name alone cannot pass. The generator grades the apron, blends neighbouring stations, cuts 1.94 m courses and welds the geometry into the ground collider. The rise bound applies to individual faces. Adjacent courses can still read as a tall wall, particularly near MC2 km 1.43 and 1.53. The MC5 drain near km 4.854 needed a wider transition.

Coverage uses the graded terrain, surveyed structures, banks that continue to fall beyond five metres, runouts and crowd protection. The MC2 right drop near 0.191 is protected. There are no claimed photographic exceptions. Short flat stretches remain for spectators, bridge approaches and runouts. Their full extent is an engineering choice and lacks site-by-site photo confirmation.

Shortening runs left 2,350 barrier segments on MC2. Some level ground remains under terminals. The mesh audit found all 269 final spectators behind protection.

The stricter checker follows consecutive 25 cm steps steeper than 60 degrees in one direction out to 9 m from the edge. On 858e145 it returned 1, identifying 12.829 m on the left at MC4 km 3.10237 and 353 failing station sides in total. The count is now 23 on MC4. Only MC6 passes everywhere. At MC3 km 5.326 just 0.84 m separates decks differing in height by 5.92 m. Narrowing the gutter and introducing shelves helps but some treads are narrower than the probe interval. The road positions have priority over flattening the escarpment.

The upper catch fence and its collision use the same panels. The targeted replay before trimming rails ran 150 launches with zero exits where at least 11 m of rail continued. After trimming, 59 of 75 launches stayed within the strict lateral bound. The remaining 16 exits were through short ends, open edges or rebounds. None crossed a measured continuous run of 11 m. The trace samples the exit side at half-metre intervals starting at the first edge crossing. 80 other planned launches found no barrier in the search window, including both MC5 sites. They do not count as successful impacts. The search found no rail at MC3 L2.34, L2.35, L3.55, L4.62, L5.37, R0.86 and R2.67, MC4 L0.15 and R3.14, MC5 L0.15 and L6.87, MC7 L3.73, R0.15 and R6.10, and MC8 L6.14 and R5.38. These are kilometres from the start and sides in driving direction. The original broad 80-launch test on each section predates the final changes.

The 3 m shoulder sweeps on MC2, MC3 and MC4 recorded zero resets on either side. Deliberate wrong-deck landings and 13 m excursions still reset the car. The last full scripted drives on all nine were clean before the later source profile, containment and reset changes. Those drives do not establish final-build handling.

## Scenery and omissions

Omitted building IDs are zero-based indices in the section building arrays. Their fitted footprint entered the road clearance. MC1 omits 39, 81, 201 and 242. MC4 omits 21 and 42. MC7 omits 6, 51, 84, 86 and 172. MC8 omits 0, 4, 57, 59 and 80. All other supplied buildings are represented. Roof counts in the audit include secondary chapel roofs. Footprints come from IGN. Façade colours, roof profiles and spectator groups are interpretations. The crowd, catch fence, chalet and inn use original SVG artwork. Existing [image credits](MC2_REVIEW.md#image-sources) and [data credits](MONTE_CARLO.md) apply.

MC2 has 34 matched earlier/current pairs plus evening and night frames. The other eight have three viewpoints in two weather settings and evening and night frames each. The aerial comparisons sample canopy, field boundaries and villages. They cannot establish January snow cover or every roadside object. The hotels still read as boxes, the retaining texture repeats across large faces and the bare hills around the MC4 finish and MC9 fields still show facets. At overhead hairpins the forest cards are easy to spot. Tunnel interiors are dark. Low sun can make the façades very warm. The panorama is fixed and the nearby hills supply parallax. These captures do not test shimmer at driving speed or a standalone export.

## Survey and repeatability

The horizontal alignments and reference thresholds are unchanged. MC2 measures 6,114.9 m against 6,200 m and MC4 measures 5,517.2 m against 5,600 m. The two totals pass at 23,349.1 and 36,580.6 m. See [the original offsets and turn evidence](MC_SECTIONS.md#checks-that-still-fail) and [MC2 history](MC2_REVIEW.md). Only MC3 and MC8 pass every survey test.

Raw terrain and all bakes matched byte for byte at 858e145. The latest visuals have not had a second complete repeat bake. The source scan found a 35.8% terrain descent over 10 m near MC3 km 1.02 against a surveyed road grade of 9.8%. Local profile correction reduced the game grade from about 24% to 9.3%. Only MC2–4 changed. Non-structure height errors at the 95th percentile were 0.136, 0.442 and 0.345 m respectively. Both timing gate heights are fixed.

## Rendering

At the MC2 shadow probe, the original game submitted 53 shadow draws and 123,800 triangles. Excluding the vehicle left four draws and 3,072 triangles. After removing hidden vehicle casters and limiting nearby scenery proxies, the probe recorded 23 draws and 98,280 triangles, of which eight draws and 4,356 triangles remained without the vehicle. Counts reflect a single view.

Godot 4.4 on the M1, AC connected, no second Godot process and no reported thermal or performance warning. Each reported run verified fullscreen mode, a 2880 × 1800 window and framebuffer, and scale 1. The benchmark places the frozen vehicle along the road with the game camera active. It records frame intervals at the opening, scans every 100 m, then replays three slow candidates over 110 m each. The table reports the largest replay median and its start kilometre. This samples slow stretches and cannot prove the absolute maximum. The 14.2 ms limit is exceeded on MC1, MC2, MC3, MC4, MC6 and MC8.

MC2 km 1.28–1.72 measured 12.757 ms and km 5.75–6.05 measured 12.193 ms. In a separate earlier run with a full-size render texture presented at 2880 × 1694, the slowest replay measured 16.710 ms near km 5.252. That run is excluded from the table. Small sample windows and the choice of slow candidates make the results variable.

