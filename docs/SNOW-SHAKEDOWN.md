# SNOW SHAKEDOWN

The sixth map uses SHAKEDOWN’s centreline and gate positions. It has its own times and ghosts. Use [the commands sheet](COMMANDS.md) for launch, tests and benchmarks. The first fresh stretch on the default road starts around 62 m after the timing gate. The second starts about 656 m after it and covers one side.

## What the model represents

The hard road extends beneath the bank, then blends back into the hillside 7–14 m beyond the edge. Neither wheel nor body collision shapes move with snow. The seeded road grid supplies bank height, freshness, curvature and distance from traffic. Each wheel reads a triangular interpolation and a signed displacement in a sparse 5 cm grid. The GPU sees a sliding window of 6.4 m tiles with one shared texel on each edge. Geometry follows the coarse vertices. Fine grooves use lit height gradients, so the silhouette does not resolve every 5 cm ridge. The shader fades worked detail from 39 to 50 m. CPU tiles survive until reset or a stage rebuild.

Grip shares, snow properties, penetration and resistance are estimates. The assumed tread is 205 mm wide and contact length is 150 mm. A pressure–sinkage power law estimates how much loose cover remains under load. Slip excavates more of it. The residual support offset is limited to 45 mm and moves at up to 0.32 m/s. Studded grip interpolates between exposed base and loose cover. The polished fraction increases where traffic overlaps tight turns.

The body pushes a submerged area at the bumper, sump and leading sill. The model combines yield pressure, normal momentum flux and a depth-dependent wedge pressure. Snow resistance is horizontal, applied off-centre to allow yaw, with a shared 2.65 g limit. The limit is a safeguard. It does not cap a hit on a solid tree or rock. The volume ledger splits displaced bulk into compaction and deposited snow. Snow spray and snow powder visualise that transfer and do not add a second mass to the map.

## Godot 4.4 and WRC97 v6 checks

- 11 seeded fresh stretches cover 13.39% of timed road length, counting a half-width patch by its length. They preferentially occupy low ground. The placement check excludes tight curvature through the patch and for another 60 m.
- A rolling pass cut 23.85 mm at the sampled section. The combined width cut deeper than 2 mm was 0.50 m rolling and 1.05 m sliding. The test relocates the car 508 m away and back, reloads the terrain, checks the saved depth and presses R. This is a streaming test. The end-to-end drives use actual throttle, brake and steering.
- In the bank suite, 0.4 s coasting from 80 km/h lost 0.96 km/h on the driven road, 12.61 on the first fresh pass and 2.68 on the repeat. The two road sections have different grades. The second pass uses the same section as the first.
- The rolling pass moved 0.09026 m³, packed 0.06856 m³ and deposited 0.02170 m³. Integrating the saved tiles independently, excluding texture borders, also gave a net loss of 0.06856 m³. The six deep runs had less than 0.001% discrepancy against the deposition ledger.
- Separate 720-tick input traces on SHAKEDOWN and RALLY LOOP matched all printed positions at e376b27. They cover launch and a steering input. The tests retain digests of those traces.

### Bank entries

Four locations at 88, 112, 125 and 175 m, both sides, 10°, 25° and 45°, with each speed below. The 72 tests end at 30% speed loss or 2.5 m beyond the edge to isolate the bank before solid obstacles. Six additional runs drive directly along the deep shoulder at 5.85 m offset until below 1 m/s.

| Entry km/h | Peak snow resistance in g | Angled test distance in m | Exit km/h | Deep distance to half speed in m | Deep distance to below 1 m/s in m |
|---:|---:|---:|---:|---:|---:|
| 50 | 2.49 | 2.88–20.53 | 34.6–35.0 | 6.79–6.85 | 14.29–14.30 |
| 90 | 2.65 | 5.23–20.72 | 62.3–70.9 | 9.80 | 22.29–22.33 |
| 130 | 2.65 | 5.31–27.51 | 90.3–116.6 | 19.27 | 35.29–35.39 |

The table is Astra's first bank. The final bank has a higher, lumpy crest (about 0.55 to 0.78 m) and lower snow behind it. Stopping distance with it, same test: 50 km/h 11.4 to 11.6 m, 90 km/h 20.7 m, 130 km/h 33.8 to 34.6 m, still capped at 2.65 g.

No rollover. The smallest vertical component of the car’s up axis was 0.982. On the first three sites the maximum vertical speed was 1.203 m/s. The 175 m site climbs and bends. Absolute upward speed reached 4.624 m/s there. The test subtracts the largest uphill velocity implied so far by the hard terrain grade across one wheelbase. The largest remaining rise was 1.057 m/s. This estimates the kick above the climb and does not establish an absolute 1.5 m/s world-space limit.

### Visual checks

Compared in-game views with both reference photos. The forest retains procedural facets, especially in silhouette. Ice, pressure coefficients, bank technique, audibility, chase-view visibility and steering feel still need a driver’s judgement. No material from either photo is in the game.

## Drive and timing results

The scripted v6 used first gear with a 12 m/s speed target reduced for curvature. Both noon and night finished the timed 4,800 m in 424.442 s without a reset. Maximum centreline offset was 0.715 m. This checks route continuity at conservative speed. In the final run with the longer bank cases added before the coasts, the 80 km/h losses were 0.96, 12.61 and 2.68 km/h. Before those extra cases they were 0.96, 11.45 and 2.81. The coast harness repositions the car and retains some preceding tyre and suspension state.

Measured on an M1 at 2880 × 1800, Metal Forward+, uncapped, nominal thermal state and AC power throughout. The Mac’s input idle time rose from 392 to 598 seconds. The standard benchmark carries a frozen car at 25 m/s in chase view from 369 to 844 m. It measures the renderer and streamer. It does not exercise live tyre excavation, bank forces or their peak particle cost.

| Configuration | Median ms | p95 ms |
|---|---:|---:|
| SHAKEDOWN | 16.99 | 20.64 |
| SHAKEDOWN repeat | 16.99 | 19.50 |
| SNOW SHAKEDOWN | 16.44 | 22.26 |
| SNOW SHAKEDOWN repeat | 16.28 | 20.28 |
| Night clear | 18.29 | 24.36 |
| Night snowfall | 19.71 | 26.66 |
| Night clear repeat | 18.66 | 24.36 |

Day medians met the 1.5 ms allowance. The first daytime snow p95 was 1.62 ms higher. Snowfall added 1.42 and 1.05 ms against the two clear-night medians, and 2.30 ms at p95. These are single-machine samples.
