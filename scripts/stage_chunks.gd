extends Node3D
class_name StageChunks
## D4 - the generated stage's ground, built as streamed CHUNKS instead of one static slab.
##
## Replaces StageArea._build(). The generator is untouched: every chunk asks `area.sample_at(x, z)`,
## the same pure function of world position and seed that D3's single mesh asked, so chunk contents
## cannot depend on load order (§0 repeatability, §5 probe 4) and a seam cannot be a discontinuity.
##
## WHAT THIS PHASE'S PLAN GOT WRONG, MEASURED BEFORE ANY OF THIS WAS WRITTEN (probe, 2026-08-30).
## §3.4 and the D4 prompt both say the collider COOK is the spike to design around. It is not:
##
##     32 cells (45.0 m span, 1089 verts):  sample_at 15.45 ms | mesh 0.60 ms | cook 0.11 ms
##     64 cells (90.0 m span, 4225 verts):  sample_at 64.27 ms | mesh 2.28 ms | cook 0.35 ms
##
## The cook is 0.5% of the cost. **96% of it is sample_at**, at 11.4 us per corridor vertex, because
## every vertex pays Centreline.nearest_point() - the provably-correct expanding ring search that
## 2026-08-28 installed after the old fixed 3x3 was found wrong at 9.85% of road-edge positions.
## That search is NOT to be traded away for a cheap local one: a stage with a hairpin folds back on
## itself inside a single chunk, which is exactly where a local search picks the wrong branch.
##
## So the spike is not avoided by cooking early - it is avoided by never doing a chunk's work in one
## frame. A build is a RESUMABLE JOB with a hard per-frame time budget, so the worst frame is
## bounded by that budget by construction rather than by hoping a cook lands between wheels. Lead
## distance is then derived from the MEASURED cost of a vertex, the budget, and the car's speed -
## see _derive(). Nothing here is a picked constant.

var area                                  ## StageArea - the height field authority
var car: Node3D
var forest: StageForest                   ## Arc E: the roadside spruces each chunk grows

# --- lattice -------------------------------------------------------------------------------------
# The chunk lattice is GLOBAL and shared by every chunk: vertex (i, j) of chunk k sits at world
# ((k.x * chunk_cells + i) * cell, ., (k.y * chunk_cells + j) * cell). Two neighbours therefore
# compute their shared edge from the IDENTICAL integer expression, so the seam is bit-exact rather
# than nearly-exact - which is what makes §5 probe 3 pass structurally instead of by tolerance.
# `cell` stays the area's own 1.40625 m: D3 found the road's edges stair-step at anything coarser
# (area_cells 320 -> 512 was the fix), and a height-field probe cannot see that - only a screenshot
# can. Chunking must not silently coarsen the corridor.
var cell := 1.40625
var chunk_cells := 32
var span := 45.0

# --- budgets and derived radii -------------------------------------------------------------------
var build_budget_ms := 1.0                ## main-thread build work allowed per physics tick
var chunk_budget := 256.0                 ## how many chunks may be RESIDENT (drawn) at once
var v_max := 66.0                         ## m/s the ground must stay ahead of (car's real top speed)
var r_solid := 0.0                        ## full detail + COLLIDER out to here
var r_detail := 0.0                       ## full detail, mesh only
var r_view := 0.0                         ## coarsest LOD ends here
var r_open := 0.0                         ## ground this near is built wherever it lies, further out only in the road window.
                                          ## r_detail, except between a hillside stage's tree walls: one chunk
var _sight := INF                         ## hillside stages: the longest view along the road (StageHillside)
var _tick := 1.0 / 120.0

# measured, and fed straight back into the lead distance
var _us_per_vertex := 12.0
## LIKE WITH LIKE. `_derive()` turns this into t_chunk, the time to build one FULL-DETAIL chunk whose
## every vertex pays the nearest_point search - the worst kind, and the kind the car is about to
## drive on. So that is the only kind of chunk allowed to move it.
## It used to be `max(this chunk's average, previous * 0.98)` over EVERY chunk. Off-road chunks cost
## ~1 us/vertex against ~12 on the road, so a run of cheap ones decayed the figure 20% in eleven
## chunks and the next road chunk snapped it back: it was tracking the MIX being built, not the
## machine. MEASURED (2026-11-16): 131 re-derives in 55 s of driving, r_solid swinging 65-100 m
## (72-103 m in the running game) and r_detail with it. Every one re-marked the far-field band
## (4 ms in one physics tick) and about every other one moved the band's edge by a whole chunk
## row. That is an 8-10 ms physics tick about twice a second while driving and five times a second
## during the fill after [B] - the "hiccups".
## The figure is now the worst cost seen TWICE among the last few comparable chunks: once could be
## a build the OS interrupted, twice is the machine. Do NOT "fix" a wandering radius by widening the
## 20% re-derive band in _finalise() - that hides the wobble and leaves the lead distance wrong.
var _cost_window := PackedFloat64Array()
const COST_WINDOW := 5
var _worst_build_ms := 0.0
var _peak_chunks := 0
var _built := 0

const LOD_STRIDES := [1, 2, 4]            ## chunk_cells must divide by the largest

var _live: Dictionary = {}                ## Vector2i -> {mi, col, lod}
var _job: Dictionary = {}                 ## the one resumable build in flight
var _mat: ShaderMaterial
var _derived_at_us := 12.0
var _prev_p := Vector3.ZERO
var _have_prev := false
## Chunks that have left the view are KEPT, hidden, instead of being destroyed. Every ArrayMesh
## this class creates has to be uploaded to the GPU the first time it is drawn, and that upload is
## invisible to physics timing and to average fps - which is exactly the shape of the drive report
## "hiccups but i didnt catch any fps drops". Measured before this cache existed: **30.6 new chunk
## meshes per second** while driving, most of them chunks being rebuilt rather than seen for the
## first time. A hidden MeshInstance3D keeps its mesh resident, so coming back costs nothing.
var _cache: Dictionary = {}               ## Vector3i(kx, kz, lod) -> record
var _cache_order: Array = []              ## least-recently-used first
## DERIVED from the resident budget, not picked. It was a hard-coded 256 - SMALLER than the live
## set it is meant to back (338 chunks at the default budget), so it could never hold the ground
## behind you and its own comment above ("coming back costs nothing") was simply untrue.
##
## MEASURED 2026-11-12 over a 1200 m out-and-back, each run from a cold cache:
##     cache 256  -> the return pass rebuilds 101% of the outbound, 156 MB
##     cache 1024 -> 43%, 195 MB
##     cache 2048 -> 30%, 271 MB, and the cache self-limits at ~1155 (the real working set)
## x4 the resident budget lands on 1024 at the default, which is most of the benefit for about a
## third of the extra memory. The cache is the memory ceiling §5 probe 2 cares about, so this is
## deliberately not "as big as possible".
##
## WHAT DOES NOT HELP, so nobody re-tries it: more LOD hysteresis. Measured at 1, 2 and 3 chunk
## spans the total build count is 1148 / 1164 / 1160 - flat. The LOD changes are not band-edge
## dithering, they are genuine transitions as the car drives past ground, so widening the band
## cannot remove them. 68% of all churn is a tile being rebuilt at a different detail.
var cache_max := 1024                     ## set by _derive() from chunk_budget; see above
var _cache_hits := 0
## ARC E: THE FAR FIELD IS A ROAD WINDOW, NOT A BAND OVER THE WHOLE ROUTE.
## Until 2026-11-17 everything within `band_w` of ANY part of the road was eligible, tested by
## straight-line distance - so wherever the route folds back on itself, ground belonging to road you
## drove ten minutes ago (or will drive in ten) sat inside the view radius and was built. MEASURED on
## the default seed, driving 1500 m at 30 m/s: ~600 chunks resident against a slider of 256, and 1909
## chunk builds. The band was also derived WIDE (band_w ~ 4 chunks a side) because a narrow band showed
## its own edge against the sky.
##
## The roadside forest (stage_forest.gd) is what makes a narrow window safe: a sight line through a
## forest survives with probability exp(-density * crown width * depth), which at the forest's own
## density and two chunks (90 m) of depth is ~1e-5. So the window is `band_chunks` chunks either side
## of the road - a slider, default 2 - and only along the stretch of road from `road_behind` metres
## behind the car to `road_ahead` metres ahead of it, MEASURED ALONG THE ROAD. Both lengths derive from
## the chunk budget: it now buys road LENGTH, not width.
##
## The window is re-marked only when the car's arc-length crosses a half-chunk quantum (the step the
## centreline is walked at), so it costs ~one marking per 22 m of road, not one per scan.
var band_chunks := 2              ## lateral reach of the window, whole chunks each side (Tab panel)
var road_ahead := 800.0           ## m of road ahead kept resident - derived in _derive()
var road_behind := 200.0          ## m of road behind - derived in _derive()
var _win: Dictionary = {}         ## Vector2i -> road priority (m); -1 = hysteresis margin, keep only
var _win_q := -(1 << 40)          ## the arc-length quantum the window was marked for
var _win_params := Vector3.ZERO   ## (ahead, behind, reach) it was marked with
var _s_car := 0.0                 ## the car's arc-length when the window was last marked

## AN IDLE STREAMER MUST COST NOTHING, and until 2026-11-16 it cost more than the car.
## `update()` re-asked the whole question on every tick that had no job in flight: walk every
## resident chunk for unloads, then every cell of the view window for wants - 338 + 1521 iterations
## of GDScript. MEASURED IN THE RUNNING GAME, per 16.7 ms frame (two ticks):
##     car PARKED on the start line, nothing left to build:  4.34 ms   (the car's own physics: 2.29)
##     far field filling after [B]:                          4.74 ms
##     car on the LEGACY map, where no chunk can be wanted:  2.25 ms
## So a quarter of every frame went on confirming that nothing had changed - and it was backwards
## under load: a late frame runs up to 8 catch-up ticks, and each one re-ran the scan.
##
## What should be built or dropped is a function of exactly two things: which chunks are resident,
## and where the car is. So the question is asked once per LATTICE CELL the car stands in, and the
## answer is kept as a work list (`_q_keys`) and a drop list (`_drops`). `cell` is the ground's own
## resolution - nothing the streamer builds can tell two positions inside one cell apart - so that
## is a derived quantum, not a tuned one. Taking the next entry off the list is not an approximation
## of rescanning: a chunk's priority depends only on its OWN state and distance, so the list IS
## what a rescan from the same cell would pick, in the same order. Probed against the per-tick scan
## along a driven path - see CHANGELOG 2026-11-16 for the count.
##
## NOT the fix, though it is the first thing to reach for: a timer ("rescan every N ticks"). That
## makes the ground late by a TIME, which at speed is a distance the lead-distance derivation in
## _derive() knows nothing about. A cell is a DISTANCE, and a fixed one.
## Nor is it fewer LOD levels: the scan costs the same with one.
var _scan_q := Vector2i(1 << 30, 1 << 30) ## the lattice cell the last scan was made from
var _scan_valid := false                  ## false once anything the scan read has changed
var _pq := Vector3.ZERO                   ## that cell's centre: the position every decision uses
var _q_keys := PackedInt64Array()         ## work list, nearest-first: (priority in um << 20) | index
var _q_cells: Array = []                  ## index -> chunk key, in scan order
var _q_at := 0
var _drops: Array = []                    ## chunks that scan found droppable, in _live's order
var _drops_at := 0
var _scans := 0
var _scan_us := 0                         ## cumulative time spent scanning, for probes and [J]
var _band_marks := 0
var _finalise_us := 0
var _scanned_r := PackedFloat64Array([0.0, 0.0, 0.0])   ## (r_solid, r_detail, r_view) that scan
                                          ## compared against - 64-bit: a Vector3 would round them

const EDGE_SHADER := """
shader_type spatial;
// The road edge is a DISTANCE FIELD carried in UV.x (metres outside the carriageway edge, negative
// on the road), thresholded HERE - per pixel - instead of per vertex. Interpolating an already
// thresholded colour puts the edge on the triangulation, which is the sawtooth D3 fixed once by
// raising resolution and which came straight back at 1.41 m/cell. This costs no extra vertices.
// D6 carries the SURFACE MIX in UV.y the same way - 0 gravel, 1 sealed - because it is the same
// kind of quantity: a field that must be read per pixel, not a class decided per vertex. It costs
// no extra attribute and no extra nearest_point search, since StageArea memoises that per position
// and sample_at has already paid for it at this very vertex.
// ARC E: `source_color`. Without the hint these sRGB colours were used AS LINEAR, which lifts every
// one of them - the gravel came out near-white and the grass pale (0.58 sRGB drawn as 0.58 linear is
// 0.79 on screen). That, more than any missing polygon, is why the stage looked washed out.
uniform vec3 grass_col : source_color;
uniform vec3 road_col : source_color;
uniform vec3 seal_col : source_color;
uniform vec3 litter_col : source_color = vec3(0.21, 0.17, 0.12);   // needle litter under spruce
uniform vec3 moss_col : source_color = vec3(0.24, 0.30, 0.14);
uniform float blend_m = 2.0;
uniform float forest_edge = 5.0;     // StageForest.clearance: where the trunks start
uniform float track_pos = 0.76;      // the two wheel tracks: metres either side of the driven line
uniform float track_w = 0.42;        // StageArea.track_width
uniform float track_dark = 0.40;     // how much darker the packed base is than the loose gravel on it
uniform float track_depth = 0.05;    // metres a track LOOKS pressed in; light only, the ground is not lower
// DETAIL PICTURES (tools/ground_detail/make.py), 4 m of ground each: RG slope (the normal map), B light and
// dark, A height. One height field makes all four, so a stone is lit, coloured and shaded as one thing.
uniform sampler2D gravel_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D verge_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D asphalt_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;   // 2.5 m
uniform float hillside = 0.0;        // 1: a cut bank of bare earth, a ditch, and a gravel edge that wanders
uniform float detail = 1.0;          // Tab panel "Ground detail": 0 = the plain ground from before 2026-12-28
varying float edge_d;
varying float mix_t;
varying float bank;                  // 1 on the hill side of the road (StageArea.lattice_at)
varying vec3 up_n;
varying float line_d;                // metres from the driven line, signed (StageArea.line_offset_at)
varying vec3 wpos;
// Cheap value noise. Surface DETAIL with no textures: the ground is one colour per surface type,
// and real ground is never one colour. A few octaves at sizes from 0.3 m to 30 m break that up,
// and it costs a handful of ALU per pixel rather than texture bandwidth.
// Arithmetic hash (Hoskins' hash12): no sin(), which is a slow multi-instruction op on many GPUs
// and was evaluated 12 times per ground pixel. Per-pixel cost is what the fullscreen drive was bound by.
float hash2(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x),
			mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() {
	edge_d = UV.x;
	mix_t = UV.y;
	line_d = UV2.x;
	bank = UV2.y;
	up_n = NORMAL;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 p = wpos.xz;
	float n_big = vnoise(p * 0.035);                 // ~30 m patches
	float n_mid = vnoise(p * 0.21 + 7.3);            // ~5 m
	// Stones and tufts. The second gravel reading is turned and larger, so that the 4 m tile does not
	// show as a grid. The branch is on a uniform: switched off, the pictures are not read at all.
	vec4 gr = vec4(0.5);
	vec4 gr2 = vec4(0.5);
	vec4 ve = vec4(0.5);
	vec4 as1 = vec4(0.5);
	vec4 as2 = vec4(0.5);
	vec2 px = dFdx(p);
	vec2 py = dFdy(p);
	float n_fine;                                    // ~0.4 m: individual stones / tufts
	float edge = edge_d;
	if (hillside > 0.5) { edge += 0.22 + (vnoise(p * 0.8) - 0.5) * 1.1; }
	// What this pixel can be, from the edge alone: `ragged` below moves the edge by less than 0.9. Plain road reads
	// no verge picture and verge no gravel picture, and neither computes the other's colour. These pictures are
	// the most expensive thing in the chase view, which is half ground (CHANGELOG 2027-01-02).
	float e0 = edge + (n_mid - 0.5) * 0.8;
	bool has_verge = e0 + 0.9 > 0.0;
	bool has_road = e0 - 0.9 < blend_m;
	bool has_earth = hillside > 0.5 && has_verge && (up_n.y + (n_mid - 0.5) * 0.12 < 0.92 || (bank > 0.0 && abs(edge_d - 1.15) < 1.9));
	if (detail > 0.5) {
		// Plain texture(), not textureGrad: that one lost the sharpness at a low angle (stones in the road went soft).
		// Its mip level is undefined only in the 2x2 pixels on a branch's border, and the 0.9 m of margin above
		// means the picture counts for nothing there.
		vec2 p4 = p * 0.25;
		if (has_road || has_earth) { gr = texture(gravel_tex, p4); }
		gr2 = texture(gravel_tex, vec2(p.y - p.x * 0.31, -p.x - p.y * 0.31) * 0.079);
		if (has_verge) { ve = texture(verge_tex, p4); }
		n_fine = 0.5 + (gr2.b - 0.5) * 2.2;
		// Asphalt is a few short stretches, so its two readings are only paid for where it is. textureGrad,
		// because a plain texture() has no defined mip level inside a branch that differs between pixels.
		if (mix_t > 0.0) {
			as1 = textureGrad(asphalt_tex, p * 0.4, px * 0.4, py * 0.4);
			mat2 turn = mat2(vec2(-0.31, -1.0), vec2(1.0, -0.31)) * 0.115;     // turned, 8.3 m: dents and dull patches
			as2 = textureGrad(asphalt_tex, turn * p, turn * px, turn * py);
		}
	} else {
		n_fine = vnoise(p * 2.7 + 1.9);
	}
	// --- verge and forest floor ---
	vec3 g = vec3(0.0);
	if (has_verge) {
	g = grass_col * mix(0.82, 1.12, n_big) * mix(0.9, 1.08, n_mid);
	g = mix(g, g * vec3(1.08, 1.02, 0.80), smoothstep(0.55, 0.8, n_mid));    // dry yellow tufts
	// under the trees the grass gives way to needle litter and moss
	float wood = smoothstep(forest_edge - 1.0, forest_edge + 4.0, edge_d);
	vec3 floor_c = mix(litter_col, moss_col, smoothstep(0.35, 0.7, n_mid)) * mix(0.8, 1.15, n_fine);
	g = mix(g, floor_c, wood * 0.85);
	if (hillside > 0.5 && edge_d > 6.0 && bank < 1.0) {
		vec3 dry = mix(vec3(0.36, 0.285, 0.145), vec3(0.27, 0.235, 0.115), n_mid) * mix(0.85, 1.1, n_fine);
		dry = mix(dry, vec3(0.085, 0.105, 0.042), smoothstep(0.50, 0.68, vnoise(p * 0.55) * 0.4 + n_mid * 0.35 + n_big * 0.35) * 0.9);
		g = mix(g, dry, smoothstep(6.0, 11.0, edge_d) * (1.0 - bank));       // the open valley side: dry grass and scrub
	}
	if (has_earth) {
		// too steep for grass: bare earth in beds, with the stones of the gravel picture in it
		float cut = 1.0 - smoothstep(0.74, 0.86, up_n.y + (n_mid - 0.5) * 0.12 + (ve.a - 0.5) * 0.12);
		float beds = vnoise(vec2(wpos.y * 2.6 + n_mid * 2.0, (p.x + p.y) * 0.16));
		vec3 earth = mix(vec3(0.36, 0.235, 0.125), vec3(0.47, 0.37, 0.25), beds) * mix(0.75, 1.15, n_fine);
		earth *= 1.0 + (gr.b - 0.5) * 1.6;
		g = mix(g, earth, cut);
		float dd = (edge_d - 1.15 + (n_mid - 0.5) * 0.4) / 0.6;              // the ditch's damp floor
		g = mix(g, earth * vec3(0.52, 0.55, 0.58), exp(-dd * dd) * 0.9 * bank);
	}
	}
	// --- the road ---
	vec3 gravel = road_col * mix(0.86, 1.10, n_big) * mix(0.84, 1.12, n_fine);
	// The two wheel tracks of the driven line: traffic sweeps the loose stones off them, so they are
	// darker and packed; the crown and the edges keep a lighter loose layer. This is StageArea.track_at(),
	// the same formula the tyres get their extra grip from. The noise only wobbles how dark, never where.
	float td = (abs(line_d) - track_pos) / track_w;
	float lines = exp(-td * td);
	// stones still lie in the shallow side of a track and are gone from its middle, which breaks up the edge
	float pressed = smoothstep(0.12, 0.72, lines + (0.5 - gr.a) * 0.55 * (1.0 - lines));
	gravel *= 1.0 - vec3(0.94, 1.0, 1.06) * track_dark * pressed * mix(0.75, 1.0, n_mid);
	gravel = mix(gravel, gravel * 1.08, smoothstep(-0.6, 0.0, edge_d) * (1.0 - lines));
	vec3 seal = seal_col * mix(0.9, 1.06, n_big) * mix(0.94, 1.04, n_fine);
	seal *= 1.0 + (as1.b - 0.5) * 2.2 + (as2.b - 0.5) * 1.4;
	// loose stones lie on the crown and along the edges; the wheel lines are swept and pressed flat
	float loose = mix(1.0, 0.35, lines) * (1.0 - mix_t * 0.85);
	gravel *= 1.0 + (gr.b - 0.5) * 1.9 * loose;
	g *= 1.0 + (ve.b - 0.5) * 1.6;
	vec3 surf = mix(gravel, seal, mix_t);
	// the grass ends in tufts and the gravel runs in between them: the higher of the two shows
	float ragged = (ve.a - gr.a) * 0.9;
	float t = 1.0 - smoothstep(0.0, blend_m, edge + (n_mid - 0.5) * 0.8 + ragged);
	ALBEDO = mix(g, surf, t);
	vec2 s2 = (gr2.rg - 0.5) * 1.5;
	vec2 turned = vec2(-s2.x * 0.31 - s2.y, s2.x - s2.y * 0.31);     // back out of the turned tile
	vec2 slope = mix((ve.rg - 0.5) * 6.0 * 0.55, (gr.rg - 0.5) * 2.4 * 1.15 * loose + turned * loose, t);
	// the asphalt's chippings, and the dents of the wider reading turned back out of its tile
	vec2 a2 = as2.rg - 0.5;
	slope += ((as1.rg - 0.5) * 1.9 + vec2(-a2.x * 0.31 - a2.y, a2.x - a2.y * 0.31) * 0.35) * mix_t * t;
	// The tracks are pressed in: the slope of a groove track_depth deep, across the road. Which way is across
	// comes from how line_d changes on the ground, so it needs no direction from the mesh.
	vec2 across = vec2(dFdx(line_d) * py.y - dFdy(line_d) * px.y, dFdy(line_d) * px.x - dFdx(line_d) * py.x)
			* sign(px.x * py.y - px.y * py.x);
	across /= max(length(across), 1e-9);
	slope += across * sign(line_d) * 2.0 * td / track_w * track_depth * lines * t * (1.0 - mix_t);
	NORMAL = normalize(NORMAL - (VIEW_MATRIX * vec4(slope.x, 0.0, slope.y, 0.0)).xyz);
	// Sealed road is a smoother surface than gravel, and only where it IS road.
	ROUGHNESS = mix(mix(0.95, 0.88, lines * t), 0.62 + (0.5 - as1.a) * 0.25, mix_t * t);   // chipping tops are worn smoother
	SPECULAR = 0.35;
}
"""

## The light() function of the baked-shadow ground material: Lambert diffuse and a soft highlight,
## with the sun's visibility the DARKER of the live shadow (ATTENUATION, 1 where there is none) and
## the baked one. Ambient light - sky and fog - is the engine's, darkened by the baked AO.
## The car's shadow in BAKED mode (world.gd _update_car_shadow): a ray toward the sun through the
## car's body and cabin boxes, in the car's own frame (origin at the body box's centre, -Z forward),
## and a soft sky occlusion under the footprint. Box sizes from vehicle_m2.gd: body_size 1.8 x 0.55 x
## 4.2, roof top 1.03 above the origin over the cabin.
const CAR_GLSL := """
uniform float car_on = 0.0;          // the car's SUN shadow: BAKED only (LIVE/HYBRID have the shadow map)
uniform float car_ao_on = 1.0;       // the sky occlusion under it: every mode (car_inv is set every frame)
uniform mat4 car_inv;
uniform vec3 sun_toward = vec3(0.0, 1.0, 0.0);
float car_box(vec3 o, vec3 d, vec3 lo, vec3 hi) {
	// slab test; returns how far the ray passes INSIDE the box (negative: how far it misses by)
	vec3 inv = 1.0 / (d + vec3(1e-6));
	vec3 t0 = (lo - o) * inv;
	vec3 t1 = (hi - o) * inv;
	vec3 tn = min(t0, t1);
	vec3 tf = max(t0, t1);
	float tnear = max(max(tn.x, tn.y), max(tn.z, 0.0));
	float tfar = min(min(tf.x, tf.y), tf.z);
	return tfar - tnear;
}
float car_sun(vec3 p) {
	if (car_on < 0.5) { return 1.0; }
	vec3 o = (car_inv * vec4(p, 1.0)).xyz;
	if (dot(o.xz, o.xz) > 900.0) { return 1.0; }       // > 30 m from the car: cannot be its shadow
	vec3 d = normalize((car_inv * vec4(sun_toward, 0.0)).xyz);
	float inside = max(car_box(o, d, vec3(-0.9, -0.3, -2.1), vec3(0.9, 0.3, 2.1)),
		car_box(o, d, vec3(-0.7, 0.3, -0.65), vec3(0.7, 1.03, 0.55)));
	// a few centimetres of soft edge, like the live map's filtered edge at this range
	return 1.0 - smoothstep(-0.03, 0.12, inside);
}
float car_ao(vec3 p) {
	if (car_ao_on < 0.5) { return 1.0; }
	vec3 o = (car_inv * vec4(p, 1.0)).xyz;
	vec2 q = abs(o.xz) - vec2(0.9, 2.1);
	float sd = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);   // metres outside the footprint
	float under = 1.0 - smoothstep(-0.5, 0.6, sd);
	float near = 1.0 - smoothstep(0.0, 1.2, o.y + 0.85);       // only the ground just below it
	return 1.0 - 0.55 * under * near;
}
"""

const BAKED_LIGHT := """
uniform float bake_strength = 1.0;   // the sun's shadow_opacity: night shadows are softer
void light() {
	float a = ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) {
		// Near the car, the cached sun shadow map (SunCache): the trees' real silhouettes, sharp.
		// Beyond it, the per-vertex bake, blended in across the cache's last few percent.
		float ndl0 = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
		vec2 sc = sc_vis(wpos, 0.35 * (1.0 - ndl0) / max(ndl0, 0.2));
		float sv = min(mix(sunvis, sc.x, sc.y), car_sun(wpos));
		a = min(a, mix(1.0, sv, bake_strength));
	}
	// Burley diffuse, as Godot's own default lighting computes it (scene_forward_lights_inc), so
	// the baked modes light a surface exactly as the live mode does. Plain Lambert lost most of a low
	// evening sun on rough ground, where Burley's grazing-angle term is ~1.7x.
	float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float ldh = clamp(dot(LIGHT, normalize(VIEW + LIGHT)), 0.0, 1.0);
	float fd90m1 = 2.0 * ldh * ldh * ROUGHNESS - 0.5;
	float fdv = 1.0 + fd90m1 * pow(1.0 - ndv, 5.0);
	float fdl = 1.0 + fd90m1 * pow(1.0 - ndl, 5.0);
	DIFFUSE_LIGHT += fdv * fdl * ndl * a * LIGHT_COLOR / PI;
	vec3 hv = normalize(VIEW + LIGHT);
	float shine = exp2(9.0 * (1.0 - ROUGHNESS) + 1.0);
	SPECULAR_LIGHT += pow(max(dot(NORMAL, hv), 0.0), shine) * (shine + 2.0) / 8.0 * 0.04 * a * LIGHT_COLOR / PI * SPECULAR_AMOUNT;
}
"""

## ARC E - THE BACKDROP. The road window ends a couple of chunks from the road, and past it there was
## nothing: from a crest, or from the chase camera over a rise, the world stopped at a ragged forest
## edge with the sky's ground colour below it. One coarse mesh of the base terrain under the whole
## stage, shaded as distant forest canopy, fills that - one draw call, a few thousand triangles, built
## once per stage. It sits BELOW the true ground by the most its coarse triangles can over-shoot the
## fine ground (measured at build), so the real chunks always cover it where they exist.
const BACKDROP_SHADER := """
shader_type spatial;
uniform vec3 canopy_col : source_color = vec3(0.13, 0.19, 0.12);
uniform vec3 canopy_hi : source_color = vec3(0.20, 0.27, 0.16);
varying vec3 wpos;
// Arithmetic hash (Hoskins' hash12): no sin(), which is a slow multi-instruction op on many GPUs
// and was evaluated 12 times per ground pixel. Per-pixel cost is what the fullscreen drive was bound by.
float hash2(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x),
			mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	// crowns ~5 m across, and stands of lighter and darker trees on a ~60 m scale
	float crowns = vnoise(wpos.xz * 0.2);
	float stands = vnoise(wpos.xz * 0.017 + 4.1);
	vec3 c = mix(canopy_col, canopy_hi, stands * 0.8) * mix(0.65, 1.1, crowns);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
"""
var _backdrop: MeshInstance3D
const Far := preload("res://scripts/stage_backdrop.gd")      ## GREECE SHAKEDOWN's mountains, sea and villages
var _haze := Vector3(-1, 0, 0)

## BAKED SHADOWS (2026-11-18, the perf plan's step 4/5). The 2026-11-18 bench measured the live sun
## shadow at 2.8 ms of a 15.3 ms frame on the M1, almost none of it the trees' casters - it is the
## shadow map and its per-pixel lookup. The forest does not move and the sun is fixed per time of
## day, so the shadows the trees cast can be computed ONCE per chunk, when it is built, and carried
## in the mesh: per-vertex sun visibility on the ground, per-tree visibility on the trees.
##   0 LIVE   - Godot's shadow map only (what the game had).
##   1 HYBRID - live shadows close to the camera (car, near trees: crisp, moving), baked beyond.
##   2 BAKED  - no shadow map at all; the car gets a contact shadow of its own (world.gd).
## The same bake also carries AMBIENT OCCLUSION for the forest floor - the darkening under crowns
## that SSAO was being paid 2.9 ms a frame to approximate from the screen.
var shadow_mode := 0
var sun_dir := Vector3(0.0, 1.0, 0.0)     ## unit vector TOWARD the sun (or moon)
var shadow_reach_max := 60.0              ## m: a shadow longer than this is cut (evening sun)
var tree_opacity := 0.85                  ## how much sun one pass through a spruce crown stops: the
                                          ## mesh's crown is star-shaped tiers with gaps, not a solid
                                          ## cone, and the live shadow map shows light between them
var crown_fill := 0.82                    ## the solid-cone radius that matches the star crown (its
                                          ## points alternate 1.0 and 0.62 of the radius)
var _mat_baked: ShaderMaterial
var _needs_prime := false
## Tab panel "Ground detail" (world.gd passes it on).
func set_detail(on: bool) -> void:
	_set_u("detail", 1.0 if on else 0.0)

func _set_u(name: String, v: Variant) -> void:
	_mat.set_shader_parameter(name, v)
	if _mat_baked != null:
		_mat_baked.set_shader_parameter(name, v)

var _bake_us := 0                         ## cumulative bake time, for probes and the bench
var _baked := 0

func _tint_haze() -> void:
	## The far view does its own haze; it takes the colour of the scene's fog, which follows the time of day.
	var env: Environment = get_world_3d().environment
	if env == null:
		return
	var c: Color = env.fog_light_color.srgb_to_linear()
	var now := Vector3(c.r, c.g, c.b) * env.fog_light_energy
	if now == _haze:
		return
	_haze = now
	for mi: MeshInstance3D in [_backdrop] + _backdrop.get_children():
		(mi.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("haze_col", now)

func _build_backdrop() -> void:
	var t0 := Time.get_ticks_usec()
	var cells: int = 96 if area.hill == null else Far.CELLS
	var size: float = area._size * 1.6        # past the area's own edge, so the horizon is not a cliff
	var c0: Vector3 = area._origin - Vector3(size * 0.5, 0.0, size * 0.5)
	var step: float = size / float(cells)
	var n := cells + 1
	var hs := PackedFloat32Array(); hs.resize(n * n)
	for j in range(n):
		for i in range(n):
			hs[j * n + i] = area.def.elevation_at(c0.x + float(i) * step, c0.z + float(j) * step)
	# How far can a coarse triangle stand ABOVE the fine ground? Compare each cell's centre with the
	# interpolated value there; the worst over-shoot is how far the whole sheet is lowered.
	var drop := 0.0
	for j in range(cells):
		for i in range(cells):
			var a: int = j * n + i
			var mid: float = (hs[a] + hs[a + 1] + hs[a + n] + hs[a + n + 1]) * 0.25
			var real: float = area.def.elevation_at(c0.x + (float(i) + 0.5) * step, c0.z + (float(j) + 0.5) * step)
			drop = maxf(drop, mid - real)
	drop += 1.0
	if area.hill != null:
		Far.shape(hs, n, c0, step, area)
		for i in hs.size():
			hs[i] = maxf(hs[i] - drop, Far.SEA_Y)     # as low as the sheet will lie
		drop = 0.0
	var verts := PackedVector3Array(); verts.resize(n * n)
	var norms := PackedVector3Array(); norms.resize(n * n)
	for j in range(n):
		for i in range(n):
			var a: int = j * n + i
			verts[a] = Vector3(c0.x + float(i) * step, hs[a] - drop, c0.z + float(j) * step)
			var hx: float = hs[j * n + mini(i + 1, n - 1)] - hs[j * n + maxi(i - 1, 0)]
			var hz: float = hs[mini(j + 1, n - 1) * n + i] - hs[maxi(j - 1, 0) * n + i]
			norms[a] = Vector3(-hx, 2.0 * step, -hz).normalized()
	var idxs := PackedInt32Array()
	for j in range(cells):
		for i in range(cells):
			var a: int = j * n + i
			var bb: int = a + 1
			var c: int = a + n
			var d: int = a + n + 1
			idxs.append_array([a, bb, c, bb, d, c])     # same winding as the chunks: top is the front
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_INDEX] = idxs
	if area.hill != null:                  # UV.x: how near the sheet's own end, which must be lost in the haze
		var uvs := PackedVector2Array(); uvs.resize(n * n)
		for j in range(n):
			for i in range(n):
				var out: float = maxf(absf(float(i) / cells - 0.5), absf(float(j) / cells - 0.5)) * 2.0
				uvs[j * n + i] = Vector2(smoothstep(0.80, 0.99, out), 0.0)
		arr[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var m: ShaderMaterial
	if area.hill != null:
		m = Far.material()
	else:
		var sh := Shader.new()
		sh.code = BACKDROP_SHADER
		m = ShaderMaterial.new()
		m.shader = sh
	mesh.surface_set_material(0, m)
	_backdrop = MeshInstance3D.new()
	_backdrop.name = "Backdrop"
	_backdrop.mesh = mesh
	_backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_backdrop.visible = false            # _scan() shows it once the car is on the stage
	_backdrop.add_to_group("fog_hides")  # close_fog.gd: only ever seen past the fog
	add_child(_backdrop)
	if area.hill != null:
		var v: MeshInstance3D = Far.villages(hs, n, c0, step, area)
		if v != null:
			v.add_to_group("fog_hides")
			_backdrop.add_child(v)
	_backdrop_info = {"drop": drop, "ms": float(Time.get_ticks_usec() - t0) / 1000.0}

var _backdrop_info := {}

func _ready() -> void:
	var sh := Shader.new()
	# LIVE's ground gets the car's sky occlusion too (sagi, 2026-11-23: "add it for the live shadows
	# too"); its sun shadow comes from the shadow map, so only car_ao is used here.
	sh.code = EDGE_SHADER.replace("void fragment() {", CAR_GLSL + "void fragment() {") \
			.replace("\tSPECULAR = 0.35;\n}", "\tSPECULAR = 0.35;\n\tAO = car_ao(wpos);\n\tAO_LIGHT_AFFECT = 0.0;\n}")
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	var shb := Shader.new()
	shb.code = EDGE_SHADER.replace("varying vec3 wpos;", "varying vec3 wpos;\nvarying float sunvis;\nvarying float bao;") \
			.replace("\tmix_t = UV.y;", "\tmix_t = UV.y;\n\tsunvis = COLOR.a;\n\tbao = COLOR.r;") \
			.replace("\tSPECULAR = 0.35;\n}", "\tSPECULAR = 0.35;\n\tAO = bao * car_ao(wpos);\n\tAO_LIGHT_AFFECT = 0.0;\n}") \
			.replace("void fragment() {", CAR_GLSL + "void fragment() {") \
			+ SunCache.GROUND_GLSL + BAKED_LIGHT
	_mat_baked = ShaderMaterial.new()
	_mat_baked.shader = shb
	sun_cache = SunCache.new()
	sun_cache.name = "SunCache"
	sun_cache.chunks = self
	sun_cache.material = _mat_baked
	add_child(sun_cache)
	# Passed as COLOR, not Vector3: a `source_color` uniform is converted from sRGB only when it is
	# given a Color. A Vector3 goes in raw - the second half of why the stage was washed out.
	_set_u("grass_col", area.grass_color)
	_set_u("road_col", area.road_color)
	_set_u("seal_col", area.seal_color)
	if area.hill != null:
		_sight = area.hill.longest_sight()
		_set_u("hillside", 1.0)
		_set_u("blend_m", 0.9)

# ---------------------------------------------------------------- derived sizes

func configure() -> void:
	cell = area._cs
	# The quantum lives on the DEF (see StageDef.ground_bounds): the road's ends and the tunnel's
	# transition pad both have to know where the built ground stops, and that is set by this number
	# together with `cell`. Keeping a second copy here is what let them disagree by 25 m.
	chunk_cells = area.def.chunk_cells
	span = float(chunk_cells) * cell
	_tick = 1.0 / maxf(float(Engine.physics_ticks_per_second), 1.0)
	if forest == null and area.gen != null and (car == null or bool(car.get("stage_forest") != false)):
		forest = StageForest.new(area)
		forest.clearings = area.scenery.clearings
	if forest != null:
		_set_u("forest_edge", forest.clearance)
	else:
		_set_u("forest_edge", 1e6)       # no forest: no needle-litter floor
	if area.gen != null:
		_set_u("track_pos", area.gen.line_half_car_m)
	_set_u("track_w", area.track_width)
	_set_u("gravel_tex", load("res://assets/ground/gravel.png"))
	_set_u("verge_tex", load("res://assets/ground/verge.png"))
	_set_u("asphalt_tex", load("res://assets/ground/asphalt.png"))
	if _backdrop == null:
		_build_backdrop()
	if car != null and car.has_method("top_speed_kmh"):
		# The ground has to be solid at any speed the CAR can reach, not at a speed we hope it
		# drives. Taking the car's own derived top speed means re-gearing the car re-derives this.
		v_max = maxf(float(car.top_speed_kmh()) / 3.6, 30.0)
	_derive()

func _derive() -> void:
	## r_solid: the radius inside which the ground must already be built and collidable.
	## A chunk costs (chunk_cells/lod + 3)^2 vertices - the +3 is the one-vertex APRON on each side
	## that lets normals use a true central difference at the chunk edge, which is what stops a
	## normal discontinuity showing as a crease along every seam. At `build_budget_ms` per tick, one
	## chunk takes t_chunk seconds of wall time; the car covers v_max * t_chunk in that time. The
	## radius must cover one whole chunk beyond that, because the car enters a chunk at its edge.
	# The retire cache scales with the resident budget: it exists to hold the ground just behind
	# you, and "how much ground is around you" is exactly what chunk_budget sets. x4 is the measured
	# knee - see cache_max's own comment for the sweep and for what does NOT work.
	cache_max = int(maxf(chunk_budget, 1.0) * 4.0)
	var verts := float(chunk_cells + 3) * float(chunk_cells + 3)
	var work_s: float = verts * _us_per_vertex * 1e-6
	var ticks_needed: float = work_s / maxf(build_budget_ms * 1e-3, 1e-6)
	var t_chunk: float = ticks_needed * _tick
	# QUEUE_DEPTH: turning onto a new heading can make several chunks newly required at once, and
	# they are built one after another. A car crossing a chunk diagonally touches at most 3 new
	# chunks per span, so 4 is the depth that covers the worst turn with a chunk in hand.
	var queue_depth := 4.0
	# NOTHING can usefully reach past the area's own edge - there is no ground out there to build.
	# Both radii are bounded by it BEFORE anything derives from them, because `_us_per_vertex` is
	# measured and can spike: a spike inflates t_chunk, r_solid and r_detail together, and r_detail
	# then leaked past this ceiling through the clampf below (see there). Measured escaping to
	# 7893 m in a 4000 m area, which put 1543 chunks resident where the default holds ~340.
	var r_max: float = area._size * 0.5
	r_solid = minf(span + v_max * t_chunk * queue_depth, r_max)
	# Beyond the solid shell the ground is scenery: no collider, and detail falls off in strides.
	r_detail = minf(r_solid * 2.0, r_max)
	r_open = r_detail if area.hill == null else minf(span, r_detail)
	# (r_view used to be derived from a TRIANGLE budget for a disc of rings. Arc E bounds the far
	# field by the chunk budget along a road window instead - see _mark_window - and r_view is now
	# just the straight-line ceiling of that window, set below.)
	# `chunk_budget` draw calls is this subsystem's share; the static area it replaces used one
	# mesh, but one mesh cannot stream. It defaults to the 256 D4 was accepted at and is on the Tab
	# panel so a performance run can sweep it - it is the ONE number that says how much ground is
	# resident, and every far-field size below derives from it.
	#
	# Beyond r_detail the far field is CORRIDOR-ONLY, so the budget no longer buys a disc - it buys
	# LENGTH OF ROAD, which is what you actually see when driving. A full disc out to R costs
	# pi*R^2/span^2 chunks; a corridor costs (corridor width / span + 1) x (road length in R) / span,
	# and a winding road covers roughly 1.3 R of length per R of radius. That is why the view can now
	# reach kilometres instead of ~400 m for the same draw calls - the drive verdict asked for the
	# continuation to stop popping in, and this is where the budget for it came from.
	# HOW FAR YOU SEE is a driving horizon, not a disc: you should be able to see roughly the next
	# twelve seconds of road at the speed the car can actually reach, which is what stops the
	# continuation arriving in front of you. Everything LEFT of the budget after that then goes into
	# how WIDE the far field is, because a narrow band shows its own edge.
	var disc_chunks: float = PI * (r_detail + span) * (r_detail + span) / (span * span)
	if area.hill != null:
		disc_chunks = 0.0                  # no disc between tree walls: near or far, all of it is road window
	# ARC E - the budget left after the disc buys ROAD LENGTH. A window `band_chunks` wide either side
	# covers (2 * reach + 1) chunks per chunk-span of road, so that is the price of a metre of road.
	# Ahead gets the driving horizon (twelve seconds at the car's top speed, as before); behind gets
	# what is left, capped at a quarter of ahead - enough for the chase camera and the mirror, which
	# look back over a few hundred metres at most.
	var reach: int = maxi(band_chunks, 1)
	var per_m: float = float(2 * reach + 1) / span
	var road_len: float = maxf((chunk_budget - disc_chunks) / per_m, span * 4.0)
	road_ahead = minf(minf(v_max * 12.0, road_len * 0.8), _sight + span)     # behind the next bend's trees nothing shows
	road_behind = clampf(road_len - road_ahead, span, maxf(road_ahead * 0.25, span))
	# clampf(value, MIN, MAX) returns MIN when MIN > MAX - verified: clampf(791, 7893, 2000) = 7893.
	# So writing the area's edge as the MAX here did not bound anything once r_detail passed it; the
	# ceiling quietly stopped applying exactly when it was needed. r_detail is now bounded above, so
	# min <= max holds by construction and this reads as intended.
	# r_view is now only the straight-line CEILING on anything the window can hold: road ahead can be
	# no further away in a straight line than its length along the road, plus the window's width.
	r_view = clampf(road_ahead + span * float(reach + 1), r_detail, r_max)
	# The window is marked in whole chunks along a quantised arc-length, so it only has to be redone
	# when one of the three numbers it was marked with actually moves. _finalise() re-derives
	# whenever the measured vertex cost drifts 20% (see _cost_window), and re-marking on every
	# call was a measured 4 ms spike in a physics tick under the old band (CHANGELOG 2026-11-16).
	var wp := Vector3(road_ahead, road_behind, float(reach))
	if wp != _win_params:
		_win_q = -(1 << 40)
		_scan_valid = false
	# ...and the last scan's answer is void only if a radius it compared against actually moved.
	if r_solid != _scanned_r[0] or r_detail != _scanned_r[1] or r_view != _scanned_r[2]:
		_scan_valid = false
	_derived_at_us = _us_per_vertex

func lod_for(d: float, have: int = 0) -> int:
	## 0 means "not resident". Distance is measured to the chunk's nearest point, not its centre, so
	## a chunk is not demoted because its far corner is far away.
	##
	## HYSTERESIS ON THE LOD BANDS, not just on unloading. Without it a chunk sitting near a band
	## edge is rebuilt every time the car breathes across it: measured on the first driven run,
	## 702 chunk builds in the first 155 m of a 4.9 km stage, against ~245 resident - i.e. most of
	## the streamer's budget went on rebuilding ground that was already there at a different detail.
	## The margin is one whole chunk span, the same scale the unload hysteresis uses. It is ONE-SIDED
	## deliberately: a chunk resists being COARSENED, but is refined the moment it is close enough,
	## because detail arriving late is something the driver can see and detail leaving late is not.
	var m: float = span
	if d <= r_detail + (m if have == 1 else 0.0):
		return 1
	if d <= r_detail * 2.0 + (m if have == 2 else 0.0):
		return 2
	if d <= r_view:
		return 4
	return 0

# ---------------------------------------------------------------- streaming

func chunk_origin(k: Vector2i) -> Vector3:
	return Vector3(float(k.x * chunk_cells) * cell, 0.0, float(k.y * chunk_cells) * cell)

func key_at(x: float, z: float) -> Vector2i:
	return Vector2i(int(floor(x / span)), int(floor(z / span)))

func _dist_to_chunk(k: Vector2i, p: Vector3) -> float:
	var o := chunk_origin(k)
	var dx: float = maxf(maxf(o.x - p.x, p.x - (o.x + span)), 0.0)
	var dz: float = maxf(maxf(o.z - p.z, p.z - (o.z + span)), 0.0)
	return sqrt(dx * dx + dz * dz)

func _mark_window(p: Vector3) -> void:
	## Which chunks beyond the full-detail disc may exist: those within `band_chunks` of the road
	## between `road_behind` behind the car and `road_ahead` ahead of it, measured ALONG the road.
	## Each gets a priority = metres of road to reach it (behind counts double: ground you are
	## leaving matters less than ground you are about to see), so the work list builds forward road
	## first. A margin of one chunk-span of road past each end is marked "keep, do not build" (-1):
	## that is the window's hysteresis, so a car parked on a quantum boundary cannot thrash the
	## window's end chunks in and out.
	var cl = area.gen.centreline if area.gen != null else null
	if cl == null:
		return
	var step: float = span * 0.5
	var np: Dictionary = cl.nearest_point(p.x, p.z)
	var q: int = int(floor(float(np["s"]) / step))
	var reach: int = maxi(band_chunks, 1)
	var wp := Vector3(road_ahead, road_behind, float(reach))
	if q == _win_q and wp == _win_params:
		return
	_win_q = q
	_win_params = wp
	_band_marks += 1
	_win.clear()
	var s_c: float = (float(q) + 0.5) * step
	_s_car = s_c
	var length: float = cl.length()
	var lo: float = maxf(s_c - road_behind - span, 0.0)
	var hi: float = minf(s_c + road_ahead + span, length)
	var s: float = lo
	while true:
		var pos: Vector3 = cl.point_at(s)["pos"]
		var ds: float = s - s_c
		var inner: bool = ds >= -road_behind and ds <= road_ahead
		var pri: float = ds if ds >= 0.0 else -ds * 2.0
		var c := key_at(pos.x, pos.z)
		# between tree walls only what stands in front of them, and behind them by a few metres, is ever seen
		var wide: float = INF if area.hill == null else area.hill.seen_from_road(s)
		for dz in range(-reach, reach + 1):
			for dx in range(-reach, reach + 1):
				var kk := Vector2i(c.x + dx, c.y + dz)
				if wide < INF and _dist_to_chunk(kk, pos) > wide:
					continue
				var old: float = _win.get(kk, -2.0)
				if inner:
					if old < 0.0 or pri < old:
						_win[kk] = pri
				elif old == -2.0:
					_win[kk] = -1.0
		if s >= hi:
			break
		s = minf(s + step, hi)

func _want_lod(k: Vector2i, d: float, have: int) -> int:
	## The full LOD rule in one place: detail by distance, and beyond the driveable disc only where
	## the road window goes (see _mark_window).
	var l := lod_for(d, have)
	if l == 0:
		return 0
	if d > r_open:
		var w: float = _win.get(k, -2.0)
		if w == -2.0:
			return 0
		if w < 0.0:
			return have            # the window's margin: keep what is there, build nothing new
	return l

func _in_area(k: Vector2i) -> bool:
	## Chunks exist only INSIDE the generated area, exactly as D3's single slab did.
	## Without this the streamer follows the car around the LEGACY map and builds this stage's
	## landform on top of the rally loop - measured on the first run: 293 chunks of SHAKEDOWN
	## terrain built 3 km from the stage, over the circuits that §1.1 says stay untouched.
	var o := chunk_origin(k)
	var half: float = area._size * 0.5
	var ax0: float = area._origin.x - half
	var ax1: float = area._origin.x + half
	var az0: float = area._origin.z - half
	var az1: float = area._origin.z + half
	return o.x + span > ax0 and o.x < ax1 and o.z + span > az0 and o.z < az1

func prime(p: Vector3) -> void:
	## Everything the car could touch, built NOW. The car spawns into this, so it cannot be streamed
	## in behind it - it would fall through the world for the first few frames.
	# Colliders are judged from where the car is ABOUT to be, and whatever the last scan concluded
	# is void: this changes what is resident behind its back.
	_pq = _cell_centre(_cell_of(p))
	_scan_valid = false
	if r_open < r_solid:
		_mark_window(p)
	var r := int(ceil(r_solid / span)) + 1
	var c := key_at(p.x, p.z)
	var want: Array = []
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var k := Vector2i(c.x + dx, c.y + dz)
			var d := _dist_to_chunk(k, p)
			if d > r_solid or not _in_area(k) or (d > r_open and not _win.has(k)):
				continue
			if _live.has(k) and int(_live[k]["lod"]) == 1:
				continue          # already full detail; re-priming must not rebuild it
			want.append([d, k])
	want.sort_custom(func(a, b): return a[0] < b[0])
	for w in want:
		_build_chunk(w[1], 1)

func update(p: Vector3) -> void:
	## One resumable job at a time, nearest-first, within a hard per-tick budget.
	area.scenery.settle()
	if forest != null:
		forest.settle()
	if sun_cache != null and _have_prev:
		sun_cache.update(p, ((p - _prev_p) / maxf(_tick, 1e-4)).limit_length(80.0), _tick)
	if _backdrop != null:
		# The backdrop is 1.6x the area, so it reaches 800 m past the stage's ground on every side -
		# which puts its northern strip over the legacy map's south half, at SHAKEDOWN's elevation,
		# with no collider: "a big square with dark green color all over the map, which sometimes
		# clips the starting area, and has no hitbox" (2026-11-18). It is only ever needed from
		# inside the stage, so it is drawn only while the car is on (or just off) the stage ground.
		_backdrop.visible = StageDef.depth_in(area._gb, p.x, p.z) > -2.0 * span
		if area.hill != null:
			_tint_haze()
	if _needs_prime:
		_needs_prime = false
		_drain_task()
		_job = {}
		prime(p)
		_prev_p = p
		_have_prev = true
		return
	# A RESPAWN is a teleport, not driving: pressing [B] for SHAKEDOWN moves the car 3 km in one
	# tick, and the budgeted path would take seconds to lay a solid shell under it - the car would
	# fall through the world while it built. A jump further than the shell itself means none of the
	# shell can be reused, which is exactly the condition for priming again.
	if _have_prev and p.distance_to(_prev_p) > r_solid:
		_drain_task()
		_job = {}
		prime(p)
		_prev_p = p
		return
	var step_v: Vector3 = p - _prev_p if _have_prev else Vector3.ZERO
	_prev_p = p
	_have_prev = true
	_reap_orphans()
	_preempt_cool -= 1
	if _preempt_cool <= 0 and not _job.is_empty() and _job.has("bake") and _solid_shell_short(p, step_v):
		_preempt_job()
	if not _job.is_empty():
		# The car is about to run out of solid ground and this job is (by the check above) its
		# shell: finish it now rather than a slice a tick. A worse frame beats falling through.
		var urgent: bool = int(_job["lod"]) == 1 and not _solid_ahead(p, step_v, URGENT_AHEAD_S)
		_step_job(int(urgent_budget_ms * 1000.0) if urgent else -1)
		if urgent:
			_urgent_steps += 1
		return
	# Ask again only if the answer can have changed: the car is in a different lattice cell, or
	# something the last scan read has moved under it (a re-derive, a prime). See `_scan_q`.
	var q := _cell_of(p)
	if not _scan_valid or q != _scan_q:
		_scan(q)
	# UNLOADING IS WORK TOO. Freeing a chunk frees an ArrayMesh and possibly a HeightMapShape3D, and
	# a tick that drops a dozen at once pays for all of them at end-of-frame - so the build budget
	# alone does not bound the worst frame. Cap it: chunks leave the disc at about v/span per second
	# (~0.4/s at 18 m/s), so two per TICK is 240/s - two orders of magnitude more headroom than the
	# rate needs, while still bounding the spike.
	var freed := 0
	while freed < 2 and _drops_at < _drops.size():
		var dk: Vector2i = _drops[_drops_at]
		_drops_at += 1
		if _live.has(dk):
			_unload(dk)
			freed += 1
	_next_job()

func _cell_of(p: Vector3) -> Vector2i:
	return Vector2i(int(floor(p.x / cell)), int(floor(p.z / cell)))

func _cell_centre(q: Vector2i) -> Vector3:
	return Vector3((float(q.x) + 0.5) * cell, 0.0, (float(q.y) + 0.5) * cell)

func _beyond_reach(p: Vector3) -> bool:
	## True when the car is so far from the generated area that NO chunk in it can be wanted at any
	## detail - which is the whole time it is on the legacy map, 2-4 km away. Exact, not a shortcut:
	## past max(r_view, 2 r_detail + span) lod_for() answers 0 whatever is resident, and a chunk only
	## has to OVERLAP the area (see _in_area), so it can stand one span outside the box.
	var half: float = area._size * 0.5
	var dx: float = maxf(absf(p.x - area._origin.x) - half, 0.0)
	var dz: float = maxf(absf(p.z - area._origin.z) - half, 0.0)
	return sqrt(dx * dx + dz * dz) > maxf(r_view, r_detail * 2.0 + span) + span

func _scan(q: Vector2i) -> void:
	## The whole question, asked from the centre of lattice cell `q`: what is droppable, which
	## colliders are due, and everything that wants building - sorted, so the ticks that follow only
	## have to take the next entry.
	var t_scan := Time.get_ticks_usec()
	_scan_q = q
	_scan_valid = true
	_scanned_r[0] = r_solid
	_scanned_r[1] = r_detail
	_scanned_r[2] = r_view
	_scans += 1
	_pq = _cell_centre(q)
	_q_keys.clear()
	_q_cells.clear()
	_q_at = 0
	_drops.clear()
	_drops_at = 0
	var p := _pq
	if not _beyond_reach(p):
		_mark_window(p)
	for k in _live:
		# HYSTERESIS is one whole chunk span. That is the natural scale here rather than a tuned
		# margin: a chunk only becomes droppable once the car is a full chunk past the radius that
		# would re-request it, so sitting on a boundary cannot thrash a chunk in and out.
		var dk: float = _dist_to_chunk(k, p)
		if dk > r_view + span:
			_drops.append(k)
		elif dk > r_open + span and not _win.has(k):
			_drops.append(k)      # off the road window: behind the forest, or road long gone
	var c := key_at(p.x, p.z)
	if not _live.is_empty():
		# keep colliders in step with the car over the small set that could possibly need one
		var rc := int(ceil((r_solid + span) / span)) + 1
		for dz in range(-rc, rc + 1):
			for dx in range(-rc, rc + 1):
				var kk := Vector2i(c.x + dx, c.y + dz)
				if _live.has(kk):
					_sync_collider(kk)
	if _beyond_reach(p):
		_scan_us += Time.get_ticks_usec() - t_scan
		return
	# Candidates are the full-detail disc's block plus the road window - nothing else can be wanted
	# (_want_lod), so nothing else is walked. The old loop walked the whole (2 r_view / span)^2 view
	# square, 1521 cells, and spent ~2.3 ms a scan doing it (MEASURED 2026-11-17, see CHANGELOG).
	var near := int(ceil(r_detail / span)) + 1
	for dz in range(-near, near + 1):
		for dx in range(-near, near + 1):
			_consider(Vector2i(c.x + dx, c.y + dz), p)
	for k in _win:
		if absi(k.x - c.x) <= near and absi(k.y - c.y) <= near:
			continue                       # already considered as part of the disc
		_consider(k, p)
	_q_keys.sort()
	_scan_us += Time.get_ticks_usec() - t_scan

func _consider(k: Vector2i, p: Vector3) -> void:
	if not _in_area(k):
		return
	var d := _dist_to_chunk(k, p)
	var have: int = _have(k)
	var want_lod := _want_lod(k, d, have)
	if want_lod == 0 or have == want_lod:
		return
	# Inside the disc, nearest first. Beyond it, by metres of ROAD to reach it, so the road ahead
	# is built before ground to the side or behind - never less than the straight distance, so the
	# two orderings agree where they meet.
	var pri: float = d
	if d > r_detail:
		pri = maxf(d, float(_win.get(k, d)))
	# A chunk that is merely too COARSE can wait behind one that does not exist at all - but NOT
	# inside the solid shell, where "too coarse" means "no collider": a car can drive onto it. This
	# penalty put the car's own lod-2 chunk behind every missing chunk out to r_view, and with the
	# slower baked build it was still coarse when the car arrived. MEASURED 2026-11-22 (headless,
	# BAKED, 170 km/h): car on (-30,-86) at lod 2 with no job open for it, fell through; sagi
	# reproduced it on the Mac at 150-170 km/h in BAKED.
	if have != 0 and d > r_solid:
		pri += r_view
	# Sorted natively: the priority in micrometres above the scan index, so equal
	# priorities keep scan order - the same chunk the old first-minimum search picked.
	_q_keys.append((int(pri * 1e6) << 20) | _q_cells.size())
	_q_cells.append(k)

func _next_job() -> void:
	while _q_at < _q_keys.size():
		var k: Vector2i = _q_cells[_q_keys[_q_at] & 0xFFFFF]
		_q_at += 1
		# Re-ask the one question for this one chunk. Nothing but this list's own work touches a
		# listed chunk between scans, so this only ever skips an entry already satisfied.
		var have: int = _have(k)
		var want_lod := _want_lod(k, _dist_to_chunk(k, _pq), have)
		if want_lod == 0 or have == want_lod:
			continue
		if _restore(k, want_lod):
			return                     # it was still in the cache: no rebuild, no GPU re-upload
		_start_job(k, want_lod)
		_step_job()
		return

func _restore(k: Vector2i, lod: int) -> bool:
	var ck := Vector3i(k.x, k.y, lod)
	if not _cache.has(ck):
		return false
	var rec: Dictionary = _cache[ck]
	var mi: Node = rec["mi"]
	if not is_instance_valid(mi):
		_cache.erase(ck)
		_cache_order.erase(ck)
		return false
	_cache.erase(ck)
	_cache_order.erase(ck)
	if _live.has(k):
		_unload(k)
	mi.visible = true
	rec["col"] = null
	_live[k] = rec
	if sun_cache != null:
		sun_cache.add(k, mi)
	_cache_hits += 1
	_peak_chunks = maxi(_peak_chunks, _live.size())
	if lod == 1:
		_sync_collider(k)
	return true

func _sync_collider(k: Vector2i) -> void:
	## A collider exists only where a wheel can reach. Hysteresis is a whole chunk span on the way
	## out, so parking on the boundary cannot cook and drop the same shape every tick.
	var rec: Dictionary = _live[k]
	if int(rec["lod"]) != 1:
		return
	# From the position the scan was made for, not the car's raw one: every decision between two
	# scans has to be a function of the same cell, or the work list stops being exact.
	var d: float = _dist_to_chunk(k, _pq)
	var has: bool = rec["col"] != null
	if not has and d <= r_solid:
		var hh: PackedFloat32Array = rec["h"]
		var n: int = chunk_cells + 1
		if hh.size() != n * n:
			return
		var o := chunk_origin(k)
		var shape := HeightMapShape3D.new()
		shape.map_width = n
		shape.map_depth = n
		shape.map_data = hh
		var col := CollisionShape3D.new()
		col.name = "K%d_%d" % [k.x, k.y]
		col.shape = shape
		col.scale = Vector3(cell, 1.0, cell)
		col.position = Vector3(o.x + span * 0.5, 0.0, o.z + span * 0.5)
		area.add_child(col)
		rec["col"] = col
		# ...and the chunk's tree trunks, solid over exactly the same ground.
		if forest != null and rec.has("trunks"):
			var tb: StaticBody3D = forest.trunk_body(rec["trunks"], rec["rocks"])
			if tb != null:
				tb.name = "T%d_%d" % [k.x, k.y]
				area.add_child(tb)
			rec["tcol"] = tb
	elif has and d > r_solid + span:
		var c: Node = rec["col"]
		if is_instance_valid(c):
			c.queue_free()
		rec["col"] = null
		_free_trunks(rec)

func _unload(k: Vector2i) -> void:
	## Retire a chunk into the cache rather than destroying it. The collider IS freed - a physics
	## shape is cheap to rebuild from the heights we keep, and shapes are not free to hold - but the
	## mesh is only hidden, so its GPU upload survives.
	var rec: Dictionary = _live[k]
	if sun_cache != null:
		sun_cache.remove(k)
	var col: Node = rec["col"]
	if col != null and is_instance_valid(col):
		col.queue_free()
	rec["col"] = null
	_free_trunks(rec)
	_live.erase(k)
	var mi: Node = rec["mi"]
	if not is_instance_valid(mi):
		return
	if int(rec.get("gen", _bake_gen)) != _bake_gen:
		mi.queue_free()           # baked for an old sun or mode: never worth restoring
		return
	mi.visible = false
	var ck := Vector3i(k.x, k.y, int(rec["lod"]))
	if _cache.has(ck):
		_evict(ck)
	_cache[ck] = rec
	_cache_order.append(ck)
	while _cache_order.size() > cache_max:
		_evict(_cache_order[0])

func _free_trunks(rec: Dictionary) -> void:
	var tb = rec.get("tcol")
	if tb != null and is_instance_valid(tb):
		tb.queue_free()
	rec["tcol"] = null

func _evict(ck: Vector3i) -> void:
	_cache_order.erase(ck)
	if not _cache.has(ck):
		return
	var rec: Dictionary = _cache[ck]
	var mi: Node = rec["mi"]
	if is_instance_valid(mi):
		mi.queue_free()
	_cache.erase(ck)

# ---------------------------------------------------------------- the resumable build

func _start_job(k: Vector2i, lod: int) -> void:
	var n: int = chunk_cells / lod + 1          # mesh vertices per side
	var ax: int = n + 2                         # + the one-vertex apron for seam-exact normals
	var h := PackedFloat32Array(); h.resize(ax * ax)
	var b := PackedFloat32Array(); b.resize(ax * ax)
	var e := PackedFloat32Array(); e.resize(ax * ax)
	var m := PackedFloat32Array(); m.resize(ax * ax)     # D6 surface mix, 0 gravel .. 1 sealed
	var q := PackedFloat32Array(); q.resize(ax * ax)     # metres from the driven line, signed
	var v := PackedFloat32Array()                        # hillside stages: 1 on the bank side of the road
	if area.hill != null:
		v.resize(ax * ax)
	_job = {"k": k, "lod": lod, "n": n, "ax": ax, "h": h, "b": b, "e": e, "m": m, "q": q, "v": v, "i": 0, "us": 0,
		"gen": _bake_gen}

func _build_chunk(k: Vector2i, lod: int) -> void:
	## Synchronous, used ONLY by prime(). Everything after startup goes through the budgeted path.
	_start_job(k, lod)
	_step_job(1 << 30)

func _step_job(budget_us: int = -1) -> void:
	if budget_us < 0:
		budget_us = int(build_budget_ms * 1000.0)
	if _job.has("bake"):
		_bake_step(budget_us)
		return
	var t0 := Time.get_ticks_usec()
	var k: Vector2i = _job["k"]
	var lod: int = _job["lod"]
	var ax: int = _job["ax"]
	var h: PackedFloat32Array = _job["h"]
	var b: PackedFloat32Array = _job["b"]
	var e: PackedFloat32Array = _job["e"]
	var m: PackedFloat32Array = _job["m"]
	var q: PackedFloat32Array = _job["q"]
	var v: PackedFloat32Array = _job["v"]
	var hilly: bool = not v.is_empty()
	var i: int = _job["i"]
	var total: int = ax * ax
	var base_x: int = k.x * chunk_cells
	var base_z: int = k.y * chunk_cells
	while i < total:
		var jj: int = i / ax
		var ii: int = i % ax
		# apron index -1 .. n, so the lattice offset is (ii - 1) * lod
		var x: float = float(base_x + (ii - 1) * lod) * cell
		var z: float = float(base_z + (jj - 1) * lod) * cell
		if hilly:
			var g: Vector3 = area.lattice_at(base_x + (ii - 1) * lod, base_z + (jj - 1) * lod)
			h[i] = g.x
			b[i] = g.y
			e[i] = g.z
			m[i] = 0.0 if g.z > 0.0 else area.road_mix_at(x, z)
			q[i] = area.lattice_line
			v[i] = area.lattice_bank
			i += 1
			if (i & 63) == 0 and Time.get_ticks_usec() - t0 >= budget_us:
				break
			continue
		var s: Vector3 = area.sample_at(x, z)
		h[i] = s.x
		b[i] = s.y
		e[i] = s.z
		# D6. FREE at this point and nowhere else: sample_at has just done this vertex's
		# nearest_point search and StageArea memoises it per position, so asking for the surface mix
		# here costs a float compare. Asking anywhere else would pay the 11.4 us search twice.
		m[i] = area.road_mix_at(x, z)
		q[i] = area.line_offset_at(x, z)         # free for the same reason
		i += 1
		if (i & 63) == 0 and Time.get_ticks_usec() - t0 >= budget_us:
			break
	_job["i"] = i
	_job["us"] = int(_job["us"]) + (Time.get_ticks_usec() - t0)
	if i >= total:
		if shadow_mode > 0 and forest != null:
			if lod == 1:
				_early_collider()
			_bake_begin()
			_bake_step(maxi(budget_us - (Time.get_ticks_usec() - t0), 0))
		else:
			_finalise()

# ---------------------------------------------------------------- the shadow + AO bake (resumable)

func _bake_begin() -> void:
	var k: Vector2i = _job["k"]
	var n: int = _job["n"]
	var o := chunk_origin(k)
	var L := sun_dir
	if L.y < 0.05:
		L = Vector3(L.x, 0.05, L.z).normalized()
	# Horizontal metres a shadow travels per metre of height: the shadow of a point h above the
	# ground lands h * u away from it, AWAY from the sun.
	var u := Vector2(L.x, L.z) / L.y
	var ul: float = u.length()
	var hmax: float = forest.max_h + 6.0
	if ul > 1e-4:
		hmax = minf(hmax, shadow_reach_max / ul)
	# The trees that can shade this chunk stand TOWARD the sun from it, up to hmax * u away, plus a
	# crown radius and the AO reach all round.
	var pad: float = forest.max_h * 1.2 * 0.17 + 4.0
	var x0: float = o.x - pad + minf(0.0, u.x * hmax)
	var x1: float = o.x + span + pad + maxf(0.0, u.x * hmax)
	var z0: float = o.z - pad + minf(0.0, u.y * hmax)
	var z1: float = o.z + span + pad + maxf(0.0, u.y * hmax)
	var keys: Array = []
	for kz in range(int(floor(z0 / span)), int(floor(z1 / span)) + 1):
		for kx in range(int(floor(x0 / span)), int(floor(x1 / span)) + 1):
			keys.append(Vector2i(kx, kz))
	var vis := PackedFloat32Array(); vis.resize(n * n); vis.fill(1.0)
	var ao := PackedFloat32Array(); ao.resize(n * n); ao.fill(1.0)
	_job["bake"] = {"phase": 0, "keys": keys, "ki": 0, "occ": PackedFloat32Array(), "ti": 0,
		"u": u, "hmax": hmax, "rect": Rect2(x0, z0, x1 - x0, z1 - z0), "vis": vis, "ao": ao,
		"tvis": PackedFloat32Array(), "us": 0}

func _bake_step(budget_us: int) -> void:
	var t0 := Time.get_ticks_usec()
	var bk: Dictionary = _job["bake"]
	var k: Vector2i = _job["k"]
	var n: int = _job["n"]
	var ax: int = _job["ax"]
	var lod: int = _job["lod"]
	var step: float = cell * float(lod)
	var o := chunk_origin(k)
	var h: PackedFloat32Array = _job["h"]
	var u: Vector2 = bk["u"]
	var uu: float = u.dot(u)
	var occ: PackedFloat32Array = bk["occ"]
	# --- phase 0: gather every tree that can shade this chunk (pure, cached per chunk) -------------
	if int(bk["phase"]) == 0:
		var keys: Array = bk["keys"]
		var rect: Rect2 = bk["rect"]
		var ki: int = bk["ki"]
		while ki < keys.size():
			var kk: Vector2i = keys[ki]
			var rec: Dictionary = forest.chunk_trees(kk, chunk_origin(kk), span)
			var oc: PackedFloat32Array = rec["occ"]
			var t := 0
			while t < oc.size():
				if rect.has_point(Vector2(oc[t], oc[t + 2])):
					occ.append_array(oc.slice(t, t + 5))
				t += 5
			ki += 1
			if Time.get_ticks_usec() - t0 >= budget_us:
				break
		bk["ki"] = ki
		bk["occ"] = occ
		if ki < keys.size():
			_bake_yield(bk, t0)
			return
		# NEAREST-TO-THE-CHUNK FIRST along the sun direction: the trees closest to the ground they
		# shade do most of the shading, and a vertex already in full shade skips every tree after.
		# Under a low sun most forest vertices are dark after the first few trees.
		var cxz := Vector2(o.x + span * 0.5, o.z + span * 0.5)
		var nt0: int = occ.size() / 5
		var order: Array = []
		for t in range(nt0):
			order.append(Vector2((Vector2(occ[t * 5], occ[t * 5 + 2]) - cxz).dot(u), float(t)))
		order.sort_custom(func(p, q): return p.x < q.x)
		var sorted := PackedFloat32Array(); sorted.resize(occ.size())
		for m in range(nt0):
			var t: int = int(order[m].y)
			for c in range(5):
				sorted[m * 5 + c] = occ[t * 5 + c]
		occ = sorted
		bk["occ"] = occ
		bk["phase"] = 1
		# The rest runs on a worker thread; see _bake_work().
		bk["oo"] = (forest.chunk_trees(k, o, span)["occ"] as PackedFloat32Array)
		bk["max_h"] = forest.max_h
		bk["n"] = n
		bk["ax"] = ax
		bk["step"] = step
		bk["o"] = o
		bk["h"] = h
		if budget_us >= (1 << 29):
			# prime(): the car is about to stand on this chunk, so it is built NOW, inline.
			_bake_work(bk)
			bk["us"] = int(bk["us"]) + int(bk.get("work_us", 0))
		else:
			bk["task"] = WorkerThreadPool.add_task(_bake_work.bind(bk), false, "bake chunk")
			_bake_yield(bk, t0)
			return
	if bk.has("task"):
		var tid: int = bk["task"]
		if not WorkerThreadPool.is_task_completed(tid):
			_bake_yield(bk, t0)
			return
		WorkerThreadPool.wait_for_task_completion(tid)
		bk.erase("task")
		bk["us"] = int(bk["us"]) + int(bk.get("work_us", 0))
	_bake_us += int(bk["us"]) + (Time.get_ticks_usec() - t0)
	_baked += 1
	# (Not added to the job's own time: that feeds the per-VERTEX sampling cost the lead distance
	# is derived from, and the bake is per tree, not per vertex. See stats()["bake_ms_avg"].)
	_finalise()

func _bake_work(bk: Dictionary) -> void:
	## Phases 1 and 2, on a WORKER THREAD (WorkerThreadPool). They read only `bk` - the gathered
	## trees, the chunk's heights and the sun - and write only `bk`, so they need nothing from the
	## scene and nothing on the main thread touches `bk` until the task is done. Under a low sun a
	## chunk's bake measured 33-100 ms in the cloud; on the main thread that was either a hitch or,
	## at the 1 ms/tick build budget, streaming that fell behind the car.
	var t0 := Time.get_ticks_usec()
	var budget_us: int = 1 << 60
	var n: int = bk["n"]
	var ax: int = bk["ax"]
	var step: float = bk["step"]
	var o: Vector3 = bk["o"]
	var h: PackedFloat32Array = bk["h"]
	var u: Vector2 = bk["u"]
	var uu: float = u.dot(u)
	var occ: PackedFloat32Array = bk["occ"]
	# --- phase 1: lay each tree's shadow and crown AO onto the chunk's vertices -------------------
	if int(bk["phase"]) == 1:
		var vis: PackedFloat32Array = bk["vis"]
		var ao: PackedFloat32Array = bk["ao"]
		var hmax_all: float = bk["hmax"]
		var ti: int = bk["ti"]
		var nt: int = occ.size() / 5
		var span_n: float = float(n - 1)
		while ti < nt:
			var b5: int = ti * 5
			var tx: float = occ[b5]
			var ty: float = occ[b5 + 1]
			var tz: float = occ[b5 + 2]
			var H: float = occ[b5 + 3]
			var rb: float = 0.17 * crown_fill * occ[b5 + 4]
			var y0: float = ty + 0.1 * H
			var top: float = ty + H
			ti += 1
			# AO: the crown hides part of the sky from the ground beneath and around it.
			var ra: float = rb * 1.6 + 1.0
			var ai0: int = clampi(int(floor((tx - ra - o.x) / step)), 0, n - 1)
			var ai1: int = clampi(int(ceil((tx + ra - o.x) / step)), 0, n - 1)
			var aj0: int = clampi(int(floor((tz - ra - o.z) / step)), 0, n - 1)
			var aj1: int = clampi(int(ceil((tz + ra - o.z) / step)), 0, n - 1)
			if tx + ra >= o.x and tx - ra <= o.x + span and tz + ra >= o.z and tz - ra <= o.z + span:
				for j in range(aj0, aj1 + 1):
					for i in range(ai0, ai1 + 1):
						var dx: float = o.x + float(i) * step - tx
						var dz: float = o.z + float(j) * step - tz
						var d: float = sqrt(dx * dx + dz * dz)
						if d < ra:
							ao[j * n + i] *= 1.0 - 0.45 * (1.0 - smoothstep(0.0, ra, d))
			# SHADOW: the vertex P is shaded if the ray from P toward the sun passes through the
			# crown - a cone from y0 (radius rb) to the tip. q(y) = P.xz + (y - P.y) u is where that
			# ray is at height y, so q(y) - T.xz = A + y u with A = P.xz - T.xz - P.y u, and the
			# closest approach to the trunk axis is at y* = -A.u / u.u, clamped to the crown.
			var hh: float = minf(H + 6.0, hmax_all)
			var e1 := Vector2(tx, tz) - u * (0.1 * H - 6.0)
			var e2 := Vector2(tx, tz) - u * hh
			var bx0: float = minf(e1.x, e2.x) - rb - step
			var bx1: float = maxf(e1.x, e2.x) + rb + step
			var bz0: float = minf(e1.y, e2.y) - rb - step
			var bz1: float = maxf(e1.y, e2.y) + rb + step
			if bx1 < o.x or bx0 > o.x + span or bz1 < o.z or bz0 > o.z + span:
				continue
			var i0: int = clampi(int(floor((bx0 - o.x) / step)), 0, n - 1)
			var i1: int = clampi(int(ceil((bx1 - o.x) / step)), 0, n - 1)
			var j0: int = clampi(int(floor((bz0 - o.z) / step)), 0, n - 1)
			var j1: int = clampi(int(ceil((bz1 - o.z) / step)), 0, n - 1)
			for j in range(j0, j1 + 1):
				for i in range(i0, i1 + 1):
					if vis[j * n + i] < 0.03:
						continue                   # already in full shade: nothing left to take
					var py: float = h[(j + 1) * ax + i + 1]
					var axx: float = o.x + float(i) * step - tx - py * u.x
					var azz: float = o.z + float(j) * step - tz - py * u.y
					# The crown is widest at the bottom, so the ray's closest approach to the AXIS is
					# not where it comes closest to the SURFACE: test that point and three heights in
					# the wide lower half, and keep the deepest.
					var ys: float = y0
					if uu > 1e-6:
						ys = clampf(-(axx * u.x + azz * u.y) / uu, y0, top)
					var oc := 0.0
					for f in [-1.0, 0.0, 0.3]:
						var yy: float = ys if f < 0.0 else y0 + f * (top - y0)
						var qx: float = axx + yy * u.x
						var qz: float = azz + yy * u.y
						var r: float = rb * (1.0 - (yy - y0) / (top - y0))
						var d2: float = qx * qx + qz * qz
						if d2 < (1.05 * r + 0.05) * (1.05 * r + 0.05):
							oc = maxf(oc, 1.0 - smoothstep(0.65 * r, 1.05 * r + 0.05, sqrt(d2)))
					if oc > 0.0:
						vis[j * n + i] *= 1.0 - tree_opacity * oc
			if (ti & 7) == 0 and Time.get_ticks_usec() - t0 >= budget_us:
				break
		bk["ti"] = ti
		if ti < nt:
			return
		bk["phase"] = 2
		bk["ti"] = 0
	# --- phase 2: how much sun each of this chunk's own trees gets from its neighbours ------------
	# Each tree's crown point walks TOWARD the sun through a bucket grid of the occluders, testing
	# only the trees it passes - testing every occluder made a low-sun chunk cost ~100 ms.
	if int(bk["phase"]) == 2:
		var oo: PackedFloat32Array = bk["oo"]
		var no: int = oo.size() / 5
		var tvis: PackedFloat32Array = bk["tvis"]
		if tvis.size() != no:
			tvis.resize(no)
			tvis.fill(1.0)
		var nt: int = occ.size() / 5
		const BK := 6.0
		if not bk.has("grid"):
			var grid := {}
			for t in range(nt):
				var key := Vector2i(int(floor(occ[t * 5] / BK)), int(floor(occ[t * 5 + 2] / BK)))
				if grid.has(key):
					(grid[key] as PackedInt32Array).append(t)
				else:
					grid[key] = PackedInt32Array([t])
			bk["grid"] = grid
		var grid2: Dictionary = bk["grid"]
		var ti: int = bk["ti"]
		var ud := u.normalized() if uu > 1e-8 else Vector2.ZERO
		var hmx: float = float(bk["max_h"])
		while ti < no:
			var c5: int = ti * 5
			var H0: float = oo[c5 + 3]
			# a point on the crown's sunny side at 45% of the height
			var cx: float = oo[c5] + ud.x * 0.17 * oo[c5 + 4] * 0.5
			var cz: float = oo[c5 + 2] + ud.y * 0.17 * oo[c5 + 4] * 0.5
			var cy: float = oo[c5 + 1] + 0.45 * H0
			var v: float = 1.0
			# how far toward the sun a crown above this point can stand: (tallest - our height) * |u|
			var reach: float = minf(maxf(hmx - 0.45 * H0, 0.0) * sqrt(uu), shadow_reach_max) + 4.0
			var seen := {}
			var dist := 0.0
			while dist <= reach and v > 0.02:
				var px: float = cx + ud.x * dist
				var pz: float = cz + ud.y * dist
				var gx: int = int(floor(px / BK))
				var gz: int = int(floor(pz / BK))
				for dz in range(-1, 2):
					for dx in range(-1, 2):
						var key := Vector2i(gx + dx, gz + dz)
						if seen.has(key) or not grid2.has(key):
							continue
						seen[key] = true
						for t in (grid2[key] as PackedInt32Array):
							var b5: int = t * 5
							var tx: float = occ[b5]
							var tz: float = occ[b5 + 2]
							if absf(tx - oo[c5]) < 0.01 and absf(tz - oo[c5 + 2]) < 0.01:
								continue                       # itself
							var H: float = occ[b5 + 3]
							var rb: float = 0.17 * crown_fill * occ[b5 + 4]
							var y0: float = occ[b5 + 1] + 0.1 * H
							var top: float = occ[b5 + 1] + H
							if top <= cy:
								continue
							var axx: float = cx - tx - cy * u.x
							var azz: float = cz - tz - cy * u.y
							var ys: float = maxf(y0, cy)
							if uu > 1e-6:
								ys = clampf(-(axx * u.x + azz * u.y) / uu, maxf(y0, cy), top)
							var qx: float = axx + ys * u.x
							var qz: float = azz + ys * u.y
							var r: float = rb * (1.0 - (ys - y0) / (top - y0))
							var d: float = sqrt(qx * qx + qz * qz)
							v *= 1.0 - tree_opacity * (1.0 - smoothstep(0.65 * r, 1.05 * r + 0.05, d))
				if uu <= 1e-8:
					break                              # sun overhead: only the buckets around us
				dist += BK
			tvis[ti] = v
			ti += 1
			if (ti & 3) == 0 and Time.get_ticks_usec() - t0 >= budget_us:
				break
		bk["ti"] = ti
		bk["tvis"] = tvis
		if ti < no:
			return
	bk["work_us"] = Time.get_ticks_usec() - t0

func _exit_tree() -> void:
	_drain_task()
	for tid in _orphans:
		WorkerThreadPool.wait_for_task_completion(int(tid))
	_orphans.clear()

## A BAKED JOB MUST NOT HOLD THE CAR'S GROUND HOSTAGE. A bake keeps one chunk's job open for many
## ticks (the tree gather on the main thread, then the worker), and no new job - and no re-scan -
## starts until it ends. In LIVE mode a job is a few ticks and that never mattered; with the bake,
## a far-field chunk's job could still be open while the car arrived on a chunk standing at coarse
## detail with no collider. Measured 2026-11-22 (headless, BAKED, 155 km/h): car on chunk (-19,-79)
## at lod 4, col = null, while the open job was (-9,-72), ~450 m away; the car fell through. So when
## the ground under or just ahead of the car is not solid and the open job is not that ground, the
## job is dropped (its worker, if any, finishes on its own and is reaped) and the streamer re-scans.
const SHELL_AHEAD_S := 2.0                ## seconds of travel ahead that must already be solid
var _orphans: Array = []                  ## worker tasks of dropped jobs, waited for once finished
var _preempts := 0
var _preempt_cool := 0                    ## ticks; one drop per quarter second at most, so a hole the
                                          ## scan cannot fill can never starve every bake job in turn

func _solid_at(x: float, z: float) -> bool:
	var k := key_at(x, z)
	if not _in_area(k):
		return true                       # no stage ground there to build
	if r_open < r_solid and not _win.has(k):
		return true                       # behind the tree wall: none is meant to be built
	return _live.has(k) and _live[k]["col"] != null

const URGENT_AHEAD_S := 1.0               ## ...and inside this, the shell job runs at urgent_budget_ms
var urgent_budget_ms := 8.0
var _urgent_steps := 0

func _solid_ahead(p: Vector3, step_v: Vector3, secs: float) -> bool:
	## Is the ground solid under the car and along its current motion for `secs` of travel?
	var ticks: float = secs / maxf(_tick, 1e-4)
	var ahead: Vector3 = Vector3(step_v.x, 0.0, step_v.z) * ticks
	for f in [0.0, 0.25, 0.5, 0.75, 1.0]:
		var q: Vector3 = p + ahead * f
		if not _solid_at(q.x, q.z):
			return false
	return true

func _solid_shell_short(p: Vector3, step_v: Vector3) -> bool:
	var jk: Vector2i = _job["k"]
	if int(_job["lod"]) == 1 and _dist_to_chunk(jk, p) <= r_solid:
		return false                      # the open job IS the car's shell: let it finish
	return not _solid_ahead(p, step_v, SHELL_AHEAD_S)

func _preempt_job() -> void:
	if _job.has("bake") and (_job["bake"] as Dictionary).has("task"):
		_orphans.append(int(_job["bake"]["task"]))
		(_job["bake"] as Dictionary).erase("task")
	_free_early_collider()
	_job = {}
	_scan_valid = false
	_preempts += 1
	_preempt_cool = int(0.25 / maxf(_tick, 1e-4))

func _reap_orphans() -> void:
	var i := 0
	while i < _orphans.size():
		var tid: int = _orphans[i]
		if WorkerThreadPool.is_task_completed(tid):
			WorkerThreadPool.wait_for_task_completion(tid)
			_orphans.remove_at(i)
		else:
			i += 1

func _drain_task() -> void:
	## A bake running on a worker must be waited for before its job is thrown away.
	if _job.has("bake") and (_job["bake"] as Dictionary).has("task"):
		WorkerThreadPool.wait_for_task_completion(int(_job["bake"]["task"]))
		(_job["bake"] as Dictionary).erase("task")
	_free_early_collider()

func _early_collider() -> void:
	## SOLID BEFORE BAKED. A baked chunk spends several ticks in its shadow bake after its heights
	## are known, and its collider used to wait for _finalise - so a fast car could drive onto a
	## chunk still standing at coarse detail, with no collider, while the full-detail rebuild sat in
	## its bake. Measured 2026-11-22 (headless, BAKED, 155 km/h): the car fell through at s = 788 on
	## unbroken road, onto chunk (-31,-86) at lod 2 with col = null and its lod-1 job in "bake".
	## sagi: "it was in the middle of the map on a random spot where the road was unbroken". The
	## heights are final the moment sampling ends, so the ground is made solid THEN; _finalise
	## swaps in the chunk's own collider (and its trunks) and drops this one.
	var k: Vector2i = _job["k"]
	if _dist_to_chunk(k, _pq) > r_solid + span:
		return
	var n: int = _job["n"]
	var ax: int = _job["ax"]
	var h: PackedFloat32Array = _job["h"]
	var hh := PackedFloat32Array(); hh.resize(n * n)
	for j in range(n):
		for i in range(n):
			hh[j * n + i] = h[(j + 1) * ax + i + 1]
	var o := chunk_origin(k)
	var shape := HeightMapShape3D.new()
	shape.map_width = n
	shape.map_depth = n
	shape.map_data = hh
	var col := CollisionShape3D.new()
	col.name = "E%d_%d" % [k.x, k.y]
	col.shape = shape
	col.scale = Vector3(cell, 1.0, cell)
	col.position = Vector3(o.x + span * 0.5, 0.0, o.z + span * 0.5)
	area.add_child(col)
	_job["early_col"] = col
	_job["early_h"] = hh

# ---------------------------------------------------------------- the ground the car's body touches

## ONE PIECE OF GROUND UNDER THE CAR. Every chunk is a shape of its own, and the physics engine only knows which
## edges lie inside a surface within one shape. The seam between two chunks is a free edge to it, so a car body
## pressed into the ground there (a dip at 90 km/h is enough) met that edge like a kerb: 94 km/h to 62 in one tick
## and thrown upwards, in the middle of a smooth road (sagi, 2027-01-02: "the tires sometimes clip road in a way
## that launches the car in the air or makes it stop completely"). So the body does not touch the chunks at all.
## It gets one shape copied from their heights, which moves along with the car; its own border is always at least
## 30 m away. The wheels are rays and go on reading the chunks: same heights, same road.
const CAR_GROUND_LAYER := 8
const CG_CELLS := 64                      ## cells along one side: 90 m
const CG_STEP := 16                       ## it moves in steps of this many cells

var _cg_body: StaticBody3D
var _cg_shape: CollisionShape3D
var _cg_at := Vector2i(1 << 30, 0)        ## its corner, in cells
var _cg_missing: Array = []               ## chunks that were not solid yet when it was last laid

func lay_car_ground(p: Vector3) -> void:
	var size: float = float(CG_STEP) * cell
	var o := chunk_origin(Vector2i.ZERO)
	var at := Vector2i(roundi((p.x - o.x) / size), roundi((p.z - o.z) / size)) * CG_STEP - Vector2i.ONE * (CG_CELLS / 2)
	if at == _cg_at and not _cg_missing.any(func(k): return not _solid_heights(k).is_empty()):
		return
	_cg_at = at
	_cg_missing.clear()
	var c: int = chunk_cells
	var nan_row := PackedFloat32Array(); nan_row.resize(c); nan_row.fill(NAN)
	var k0 := Vector2i(floori(float(at.x) / c), floori(float(at.y) / c))
	var k1 := Vector2i(floori(float(at.x + CG_CELLS) / c), floori(float(at.y + CG_CELLS) / c))
	var map := PackedFloat32Array()
	for kz in range(k0.y, k1.y + 1):
		var row: Array = []
		for kx in range(k0.x, k1.x + 1):
			var h := _solid_heights(Vector2i(kx, kz))
			if h.is_empty():
				_cg_missing.append(Vector2i(kx, kz))
			row.append(h)
		# a chunk's last row and column are the next one's first, so each gives the `c` it starts with
		for j in range(maxi(at.y - kz * c, 0), mini(at.y + CG_CELLS - kz * c, c - 1) + 1):
			for i in row.size():
				var from: int = maxi(at.x - (k0.x + i) * c, 0)
				var to: int = mini(at.x + CG_CELLS - (k0.x + i) * c, c - 1) + 1
				if (row[i] as PackedFloat32Array).is_empty():
					map.append_array(nan_row.slice(from, to))          # a hole, as the missing chunk is one
				else:
					map.append_array((row[i] as PackedFloat32Array).slice(j * (c + 1) + from, j * (c + 1) + to))
	if _cg_body == null:
		_cg_body = StaticBody3D.new()
		_cg_body.name = "CarGround"
		_cg_body.collision_layer = CAR_GROUND_LAYER
		_cg_body.collision_mask = 0
		_cg_shape = CollisionShape3D.new()
		_cg_body.add_child(_cg_shape)
		add_child(_cg_body)
	var shape := HeightMapShape3D.new()
	shape.map_width = CG_CELLS + 1
	shape.map_depth = CG_CELLS + 1
	shape.map_data = map
	_cg_shape.shape = shape
	_cg_shape.scale = Vector3(cell, 1.0, cell)
	_cg_shape.position = o + Vector3(float(at.x + CG_CELLS / 2) * cell, -o.y, float(at.y + CG_CELLS / 2) * cell)

func _solid_heights(k: Vector2i) -> PackedFloat32Array:
	## The heights of a chunk that is solid now; empty if it is not.
	if _live.has(k) and _live[k]["col"] != null:
		return _live[k]["h"]
	if _job.has("early_col") and _job["k"] == k:
		return _job["early_h"]
	return PackedFloat32Array()

func _free_early_collider() -> void:
	if _job.has("early_col"):
		var c: Node = _job["early_col"]
		if is_instance_valid(c):
			c.queue_free()
		_job.erase("early_col")

func _bake_yield(bk: Dictionary, t0: int) -> void:
	bk["us"] = int(bk["us"]) + (Time.get_ticks_usec() - t0)

func set_shadow_bake(mode: int, dir: Vector3) -> void:
	## world.gd calls this on a mode change and on every time-of-day change. A change re-bakes the
	## whole stage ground (a short rebuild: the car's shell first, then the window streams back).
	var d := dir.normalized()
	var changed: bool = mode != shadow_mode or (mode > 0 and d.distance_to(sun_dir) > 1e-3)
	sun_dir = d
	shadow_mode = mode
	if sun_cache != null:
		sun_cache.set_sun(d)
		sun_cache.set_enabled(mode == 2)
	if _mat_baked != null:
		_mat_baked.set_shader_parameter("sun_toward", d)
	if changed:
		rebake()

func set_bake_strength(f: float) -> void:
	if _mat_baked != null:
		_mat_baked.set_shader_parameter("bake_strength", f)
	if forest != null and forest.mat_baked != null:
		forest.mat_baked.set_shader_parameter("bake_strength", f)

## RE-BAKE IN PLACE (2026-11-23). A time-of-day or shadow-mode change used to unload EVERY chunk
## and prime from nothing: a 1.2-1.8 s freeze each time, then seconds of thin ground - measured on
## the Mac, [L] at 140-214 km/h dropped live chunks to 7-57, and a VOID RESCUE followed. Now the
## ground stays where it is, colliders and all; every chunk is only marked STALE (an older
## `_bake_gen`), and a stale chunk is queued as if it were missing - nearest first, no coarse
## penalty - so the new light sweeps outward from the car and each chunk is swapped for its
## re-baked self in one frame. The cache is emptied: everything in it was baked for the old light.
var _bake_gen := 0
const SunCache := preload("res://scripts/sun_cache.gd")
var sun_cache                             ## SunCache: the cached sun shadow map near the car (BAKED)
const GROUND_LAYER := 2                   ## render layer bit for "stage ground" (decal targets)

func _have(k: Vector2i) -> int:
	## The detail a chunk has, for the work list: 0 when absent OR stale (baked for an old light).
	if not _live.has(k):
		return 0
	var rec: Dictionary = _live[k]
	if int(rec.get("gen", _bake_gen)) != _bake_gen:
		return 0
	return int(rec["lod"])

func rebake() -> void:
	_drain_task()
	_job = {}
	_bake_gen += 1
	for ck in _cache.keys():
		_evict(ck)
	_cache_order.clear()
	_scan_valid = false
	_win_q = -(1 << 40)

func _finalise() -> void:
	var t0 := Time.get_ticks_usec()
	var k: Vector2i = _job["k"]
	var lod: int = _job["lod"]
	var n: int = _job["n"]
	var ax: int = _job["ax"]
	var h: PackedFloat32Array = _job["h"]
	var b: PackedFloat32Array = _job["b"]
	var e: PackedFloat32Array = _job["e"]
	var m: PackedFloat32Array = _job["m"]
	var q: PackedFloat32Array = _job["q"]
	var v: PackedFloat32Array = _job["v"]
	var hilly: bool = not v.is_empty()
	var step: float = cell * float(lod)
	var o := chunk_origin(k)
	# Vertex positions come from the INTEGER lattice index, exactly as _step_job sampled them, not
	# from origin + i*step. `a*c + b*c` and `(a+b)*c` are not the same float: when the area grew to
	# 4 km the cell size stopped being exactly representable (720/512 = 1.40625 is, 4000/2844 is
	# not) and the two forms drifted apart by an ulp - a 0.000488 m seam step where there had been
	# exactly zero. Integer index first, one multiply, so neighbours compute a shared edge from an
	# identical expression again.
	var bx: int = k.x * chunk_cells
	var bz: int = k.y * chunk_cells

	var baked: bool = _job.has("bake")
	var bvis: PackedFloat32Array = _job["bake"]["vis"] if baked else PackedFloat32Array()
	var bao: PackedFloat32Array = _job["bake"]["ao"] if baked else PackedFloat32Array()
	var verts := PackedVector3Array(); verts.resize(n * n)
	var norms := PackedVector3Array(); norms.resize(n * n)
	var cols := PackedColorArray(); cols.resize(n * n)
	var uvs := PackedVector2Array(); uvs.resize(n * n)
	var uv2s := PackedVector2Array(); uv2s.resize(n * n)
	var heights := PackedFloat32Array(); heights.resize(n * n)
	for j in range(n):
		for i in range(n):
			var aj: int = j + 1
			var ai: int = i + 1
			var idx: int = j * n + i
			var hh: float = h[aj * ax + ai]
			verts[idx] = Vector3(float(bx + i * lod) * cell, hh, float(bz + j * lod) * cell)
			heights[idx] = hh
			cols[idx] = area.grass_color.lerp(area.road_color, b[aj * ax + ai])
			if baked:
				# the baked material reads AO from red and sun visibility from alpha
				cols[idx] = Color(clampf(bao[idx], 0.3, 1.0), 0.0, 0.0, bvis[idx])
			# the edge distance field and the D6 surface mix, both thresholded per pixel
			uvs[idx] = Vector2(e[aj * ax + ai], m[aj * ax + ai])
			uv2s[idx] = Vector2(q[aj * ax + ai], v[aj * ax + ai] if hilly else 0.0)
			# TRUE central difference at every vertex INCLUDING the border, because the apron
			# supplies the neighbour that lives in the next chunk. Without it the edge row falls
			# back to a one-sided difference and every seam reads as a crease under a low sun -
			# the exact "stencil breaks at a spacing discontinuity" trap D3 hit three times.
			var hx: float = h[aj * ax + ai + 1] - h[aj * ax + ai - 1]
			var hz: float = h[(aj + 1) * ax + ai] - h[(aj - 1) * ax + ai]
			norms[idx] = Vector3(-hx, 2.0 * step, -hz).normalized()

	var idxs := PackedInt32Array()
	for j in range(n - 1):
		for i in range(n - 1):
			var a: int = j * n + i
			var bb: int = j * n + i + 1
			var c: int = (j + 1) * n + i
			var d: int = (j + 1) * n + i + 1
			# WOUND SO THE TOP IS THE FRONT FACE - copied from stage.gd / stage_area.gd, not
			# re-derived. Reversing these makes the terrain invisible from above and solid from
			# below, which this project has now hit three times and which looks like a shader bug.
			idxs.append_array([a, bb, c, bb, d, c])

	if lod > 1:
		_add_skirt(verts, norms, cols, uvs, uv2s, idxs, n)

	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_TEX_UV2] = uv2s
	arr[Mesh.ARRAY_INDEX] = idxs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(0, _mat_baked if baked else _mat)
	var mi := MeshInstance3D.new()
	mi.name = "C%d_%d" % [k.x, k.y]
	mi.mesh = mesh
	mi.layers = 1 | GROUND_LAYER      # layer 2: what the car's BAKED-mode shadow decal may land on
	add_child(mi)
	# Arc E: the chunk's trees, read off the same sample arrays - no extra road search.
	var trunks := PackedVector4Array()
	if forest != null:
		var g: Dictionary = forest.grow(k, lod, h, e, ax, step, o, span)
		if baked:
			g = g.duplicate()          # the cached tree list is sun-independent; vis is not
			g["vis"] = _job["bake"]["tvis"]
			for kind in ["birch", "bush"]:       # no crown walk for these: the sun on the ground they stand on
				var kv := PackedFloat32Array()
				for t in g[kind][0]:
					kv.append(StageScenery._sun_at(bvis, n, step, (t as Transform3D).origin.x - o.x, (t as Transform3D).origin.z - o.z))
				g[kind + "_vis"] = kv
		forest.attach(mi, g, lod)
		trunks = g["trunks"]
	var rocks := PackedVector4Array()
	if lod == 1:
		rocks = area.scenery.dress(mi, h, e, ax, step, o, span, bvis, v)

	# Collider only where a wheel can REACH, which is r_solid - not everywhere the ground is drawn at
	# full detail. Cooking one for every full-detail chunk put 79 heightfields in the physics world
	# when ~12 can ever be touched; the cook is cheap (0.11 ms) but the shapes are not free to keep.
	if _live.has(k):
		_unload(k)
	# Heights are KEPT for full-detail chunks so a collider can be attached or dropped later without
	# rebuilding the chunk. 33x33 floats is 4.4 kB; rebuilding to gain a collider would be 15 ms.
	_live[k] = {"mi": mi, "col": null, "lod": lod, "h": heights if lod == 1 else PackedFloat32Array(),
		"trunks": trunks if lod == 1 else PackedVector4Array(), "rocks": rocks, "tcol": null,
		"gen": int(_job.get("gen", _bake_gen))}
	if sun_cache != null:
		sun_cache.add(k, mi)
	if lod == 1:
		_sync_collider(k)
	# The chunk's own collider (if it is in reach) was added just above, in the same frame, so the
	# ground is never without one between the two.
	_free_early_collider()
	_peak_chunks = maxi(_peak_chunks, _live.size())

	# Feed the MEASURED cost straight back into the lead distance, so r_solid tracks what a chunk
	# actually costs on this machine rather than what it cost when this was written.
	# The lead must cover the WORST kind of chunk, not the average one: chunks away from the road
	# cost ~1 us/vertex and corridor chunks 11.4. So only a chunk of that worst kind - full detail,
	# every vertex searched - is allowed to move the figure, and it takes the worst cost seen TWICE
	# among the last few of them. See _cost_window for what the per-chunk max-with-decay that used
	# to live here actually did (it tracked the mix, and the radii swung with it).
	var total_us: float = float(int(_job["us"]) + (Time.get_ticks_usec() - t0))
	if lod == 1 and e.count(StageArea.OFF_CORRIDOR) == 0:
		# A comparable chunk: full detail, every vertex searched. See _cost_window.
		_cost_window.append(total_us / float(ax * ax))
		if _cost_window.size() > COST_WINDOW:
			_cost_window.remove_at(0)
		if _cost_window.size() >= 2:
			var sorted := _cost_window.duplicate()
			sorted.sort()
			_us_per_vertex = sorted[sorted.size() - 2]
	_worst_build_ms = maxf(_worst_build_ms, float(Time.get_ticks_usec() - t0) / 1000.0)
	_finalise_us += Time.get_ticks_usec() - t0
	_built += 1
	_job = {}
	# Re-derive only when the measured cost has actually MOVED. Re-deriving on a fixed build count
	# shifted the LOD radii several times a second, which by itself put chunks back across band
	# edges and fed the rebuild churn the hysteresis above exists to stop.
	if _us_per_vertex > _derived_at_us * 1.2 or _us_per_vertex < _derived_at_us * 0.8:
		_derive()

# ---------------------------------------------------------------- introspection (probes + HUD)

func _add_skirt(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray,
		uvs: PackedVector2Array, uv2s: PackedVector2Array, idxs: PackedInt32Array, n: int) -> void:
	## A COARSE chunk's edge is a chord between every lod-th lattice point, while its full-detail
	## neighbour keeps the points in between - so the two surfaces meet only at the shared vertices
	## and can part company between them. That is a crack you can see through to the sky.
	##
	## Rather than stitch (which needs to know the neighbour's level, and so re-cracks whenever that
	## changes), hang a vertical curtain from the coarse chunk's border. The DEPTH is derived from
	## this chunk's own geometry, not picked: a chord across one coarse cell cannot depart from the
	## surface by more than the height change across that cell, so the largest step between adjacent
	## border vertices bounds the worst gap. x2 for the two sides it could open on.
	var edge: Array = []
	for i in range(n):
		edge.append(i)                            # top row    j = 0
	for j in range(1, n):
		edge.append(j * n + (n - 1))              # right column
	for i in range(n - 2, -1, -1):
		edge.append((n - 1) * n + i)              # bottom row
	for j in range(n - 2, 0, -1):
		edge.append(j * n)                        # left column
	var drop := 0.0
	for e in range(edge.size()):
		var a: int = edge[e]
		var b: int = edge[(e + 1) % edge.size()]
		drop = maxf(drop, absf(verts[a].y - verts[b].y))
	drop = maxf(drop * 2.0, 0.05)
	var base := verts.size()
	for e in range(edge.size()):
		var src: int = edge[e]
		var v: Vector3 = verts[src]
		verts.append(Vector3(v.x, v.y - drop, v.z))
		norms.append(Vector3(0.0, 1.0, 0.0))
		cols.append(cols[src])
		uvs.append(uvs[src])
		uv2s.append(uv2s[src])
	for e in range(edge.size()):
		var e2: int = (e + 1) % edge.size()
		var a: int = edge[e]
		var b: int = edge[e2]
		var al: int = base + e
		var bl: int = base + e2
		# The border was walked clockwise seen from above, so this winding puts the curtain's front
		# face OUTWARD. Getting it backwards makes the skirt invisible from outside and visible from
		# inside - the same class of mistake as the terrain winding bug, just on a vertical surface.
		idxs.append_array([a, al, b, b, al, bl])

func stats() -> Dictionary:
	return {"live": _live.size(), "peak": _peak_chunks, "built": _built, "budget": chunk_budget,
		"us_per_vertex": _us_per_vertex, "worst_finalise_ms": _worst_build_ms,
		"r_solid": r_solid, "r_detail": r_detail, "r_view": r_view, "span": span, "preempts": _preempts, "urgent": _urgent_steps,
		"colliders": _collider_count(), "cached": _cache.size(), "cache_hits": _cache_hits,
		"scans": _scans, "queued": _q_keys.size() - _q_at, "scan_us": _scan_us,
		"band_marks": _band_marks, "finalise_us": _finalise_us, "window": _win.size(),
		"road_ahead": road_ahead, "road_behind": road_behind, "band_chunks": band_chunks,
		"shadow_mode": shadow_mode, "baked": _baked,
		"bake_ms_avg": float(_bake_us) / 1000.0 / float(maxi(_baked, 1))}

func _collider_count() -> int:
	var c := 0
	for k in _live:
		if _live[k]["col"] != null:
			c += 1
	return c
