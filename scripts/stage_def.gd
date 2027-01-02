extends RefCounted
class_name StageDef
## D3 — what a stage IS, as data (docs/PLAN-stages-ground-map.md §5 Phase D3).
##
## The generator takes one of these and solves geometry from it. Everything here is a STAGE
## PARAMETER with physical meaning, not a knob discovered by tuning: length in metres, design speed
## in km/h, sinuosity as a turn budget. That is the functions-over-constants answer to "what does a
## principled stage generator look like" - you describe the road you want and the constraints solve
## it, rather than placing corners by hand.
##
## A StageDef plus the code is a complete description of a stage: same def, same road, every time.
## That is §1.3's "the same stage twice is the same stage", and D3's probe 1 asserts it.

var seed: int = 20260828                  ## the whole stage derives from this; change it, change everything
var name: String = "SHAKEDOWN"
var snow := false
var hillside: bool = false                ## the road is cut into a slope, bank one side and valley the other, with a wall
                                          ## of trees along it: scripts/stage_hillside.gd
var paced: bool = false                   ## the road is planned bend by bend (StageGen._plan_road) instead of weaving along a line
var grass_color := Color(0.40, 0.42, 0.25)
var road_color := Color(0.58, 0.51, 0.39)

static func named(stage: String) -> StageDef:
	## The stages of the [B] list, by the names time_trial.gd shows.
	var d := StageDef.new()
	if stage == "SNOW SHAKEDOWN":
		d.name = stage
		d.snow = true
		d.grass_color = Color(0.84,0.88,0.94)
		d.road_color = Color(0.87,0.9,0.94)
	if stage == "GREECE SHAKEDOWN":
		# sagi, 2027-01-01: "the road is thinner and goes a little wider at corners", "about half as the current one",
		# "a valley on one side and steep bank on the other", trees "much closer to the gravel".
		d.name = stage
		d.seed = 20270101
		d.hillside = true
		d.paced = true                    # "every turn feels like a 3-4 ... i would like more dynamic pace"
		d.width_m = 3.9
		d.width_var = 0.10
		d.design_vehicle_wheelbase = 11.0 # the same widening law for a longer truck: +1.7 m at R 36, +4.4 m at the hairpin
		d.widening_max_m = 3.4            # "the hairpin feels more like a 1 or a 2": a wide one is cut straight
		d.elevation_character = 1.0
		d.sealed_spacing_m = 1.0e9        # gravel from end to end
		d.cell_size_m = 0.9375            # a 4 m road and its ditch need finer ground than a 7.5 m one...
		d.grass_color = Color(0.43, 0.43, 0.24)
		d.road_color = Color(0.66, 0.60, 0.49)
	return d                              # ...and the chunks stay 32 cells, so they are 30 m instead of 45

# --- shape -------------------------------------------------------------------------------------
# Target TIMED length (start gate to finish gate; the run-up and runoff are extra). Defaulted to
# what the constraint set can actually deliver in the default box, so the number means something:
# at 1200 m the generator missed by 20% with no signal, because the usable spine shrinks once the
# run-up, runoff and the road's own corridor width are cleared from the area edge. Raising it does
# not lengthen the stage on its own - the box or the design speed has to give first.
# D3 stays short and static on purpose (§5: "cap it at ~1-1.5 km"); D4 replaces the BUILD step, not
# the generator, so this becomes a parameter change rather than a rewrite.
var length_m: float = 4800.0
# Note what this actually controls: with the amplitude bounded by the curvature limit, the weave's
# curvature works out at exactly sinuosity * max_curvature - so sinuosity IS "what fraction of the
# tightest legal corner does this road habitually turn at". 0.55 gives 56 m corners, which measured
# at 2 corners/km and read as a long road with nothing on it. 0.85 gives 36 m corners.
var sinuosity: float = 0.85               ## 0 = nearly straight, 1 = as twisty as the design speed allows.
                                          ## Spends a TURN BUDGET; the min-radius constraint still binds.
var elevation_character: float = 0.6      ## 0 = flat valley floor, 1 = climbs and drops over ridges
var width_m: float = 7.5                  ## nominal road width; width_profile varies it along s
# A stage does not begin at its start line: you get a short run-up to it, and road to slow down on
# past the finish. Both are ROAD, but neither is TIMED - the timed window is the stretch between the
# two gates. The legacy circuits already work this way (`stage.start_runup`), which is why crossing
# the line is what starts the clock rather than the spawn doing it.
var start_runup_m: float = 45.0           ## road before the start line, to launch from
var finish_runoff_m: float = 80.0         ## road past the finish line, to stop on

var approach_flare_m: float = 9.0         ## how much wider than the road the run-up/runoff get by
                                          ## the time they reach the map edge. The approach is a
                                          ## funnel to the tunnel portal, not a slot.
var width_var: float = 0.30               ## 0..1, how much the road pinches and opens along its length

# --- the constraint set (§3.2) -----------------------------------------------------------------
# R = V^2 / (127 * (e + f)) is the governing relation for a horizontal curve. These produce a road
# that LOOKS and FLOWS like a real one. Design speed is deliberately set BELOW the car's capability:
# a rally stage is a public road driven far beyond its design speed, and that mismatch IS the sport.
# Do not raise this to "make the stage faster" - raising it makes the road STRAIGHTER.
# 30 km/h -> R = 30.8 m, a normal narrow forest road. NOT arbitrary and NOT "slow": it is what the
# geometry admits, and it was measured. A lateral wiggle of amplitude A and wavelength L peaks at
# curvature A(2*PI/L)^2, so the minimum radius caps how much extra road length a given box can hold
# AND how many corners fit in it. Over this stage's 877 m spine, aiming at 1200 m of road:
#     60 km/h -> R 123.2 m -> infeasible (one U-turn alone costs 387 m)
#     40 km/h -> R  54.8 m -> ~4 corners, and the length target is unreachable
#     30 km/h -> R  30.8 m -> ~7 corners at the full 1200 m, in the same 720 m box
# A tighter design speed buys BOTH length and corner count, which is why real rally roads are
# low-design-speed roads. Raising this makes the stage STRAIGHTER and SHORTER, not faster.
var design_speed_kmh: float = 30.0
var max_grade: float = 0.12               ## the VERTICAL half of the constraint set: steepest
                                          ## longitudinal slope the road is built with. Mountain
                                          ## roads sit around 8-12%; raw terrain here reaches 33%,
                                          ## and a road that simply follows it reads as painted on
                                          ## rather than built. Enforcing it is what creates cut
                                          ## and fill, which is what makes a road look engineered.
# AASHTO's comfort criterion for vertical curves: the vertical acceleration a vehicle feels over a
# crest or through a sag should stay under ~0.3 m/s^2 at the design speed. That fixes the maximum
# vertical curvature at 0.3 / v^2, which is what stops a road from having KINKS in it. Without this
# the grade limiter produced a profile that respected 12% slope everywhere and still fed the
# suspension 9x the rally loop's peak d2y/ds2, because clamping a slope leaves a corner behind.
var vertical_comfort_accel: float = 0.3   ## m/s^2

# THE HAIRPIN HAS ITS OWN DESIGN SPEED, and that is how real roads work: a mountain road signed
# for 30 km/h still posts 15-20 on its hairpins, because one tight turn does not set the standard
# for the whole road. Using the single global design speed for everything gave a 34.5 m hairpin,
# which pace_notes correctly read as a mere "2" - not a hairpin at all. 20 km/h puts it at 13.7 m,
# which reads as a 1 and sits just above the 12 m threshold where the note becomes "hairpin".
var hairpin_design_speed_kmh: float = 20.0

# CURVE WIDENING, from vehicle off-tracking. A long vehicle's rear wheels cut inside its front ones
# through a bend, so its swept path is wider than the vehicle: W = L^2 / (2R) for R >> L. Roads are
# therefore built wider on tight curves, which is exactly the runoff room a hairpin needs. The
# design vehicle is a rigid truck, not the rally car - mountain roads are built for what has to get
# up them. At 8 m and the hairpin's 13.7 m radius that is +2.34 m of road; through the ordinary
# 36 m weave it is +0.89 m. Derived, not decorative.
var design_vehicle_wheelbase: float = 8.0

var widening_max_m: float = 1.0e9         ## ...and no more than this, so that a hairpin stays a hairpin

var superelevation: float = 0.07          ## e, the banking the road is built with (7% is a normal max)
var side_friction: float = 0.16           ## f, the side-friction factor a road is designed against

# --- surface -----------------------------------------------------------------------------------
# D6 (§1.2 answer 5): the road is NOT one class. D3 left this as a single name with a note that a
# PROFILE ALONG S would replace it, and that is what these are - the road's surface is now a
# function of arc length, curvature and lateral position, so it is a pure function of the seed like
# every other property of the stage.
#
# THREE MECHANISMS, EACH FOR A PHYSICAL REASON rather than for variety:
#   * a gravel stage runs through SETTLEMENTS, and those stretches are sealed. Villages sit along a
#     valley route at a spacing, so the count comes from the stage's own timed length;
#   * cars DRAG GRAVEL out of the loose section onto the seal for tens of metres past the entry.
#     That makes the two ends of a sealed section different, which is why this is not one blend
#     width: the entry is a long dirty smear in the direction of travel, the exit is a clean edge;
#   * they THROW IT TO THE OUTSIDE of every sealed bend, where the loose-over-hard patch is the
#     classic way to lose a rally car - grip that changes under you mid-corner, on the line you are
#     already committed to.
var surface: StringName = &"dirt"         ## the surface the stage is cut in; sealed stretches are
                                          ## the exception placed on top of it
var sealed_spacing_m: float = 1600.0      ## timed road per settlement. 4.8 km of stage therefore
                                          ## gets 2-3 sealed stretches, which is what a real stage
                                          ## through a valley does - not one per corner.
var sealed_len_min_m: float = 120.0       ## a village is a few hundred metres of road, not a sector
var sealed_len_max_m: float = 340.0
var sealed_blend_m: float = 12.0          ## the CLEAN edge, where the seal simply ends
var gravel_drag_m: float = 45.0           ## how far cars carry gravel onto the seal past the entry
var loose_outside_gain: float = 0.6       ## how much loose material collects on the outside of a
                                          ## sealed bend, at the tightest curvature the road allows

# --- authored control points (§1.2 answer 3) ---------------------------------------------------
# HARD constraints the generated centreline must pass through: an override layer on top of the
# generator, not a parallel system. Empty by default - the shipped stage is pure generation, and
# D3's probe 2 proves the mechanism works by pinning points and checking they are hit.
var control_points: PackedVector2Array = PackedVector2Array()
var control_tolerance_m: float = 2.0

# --- where the area sits ------------------------------------------------------------------------
# §1.1 is settled and not reopened: new maps go in a NEW area; the three circuits, the centre patch
# and the drag strip stay exactly as they are because every calibration baseline is expressed in
# their terms. This origin keeps the stage clear of the legacy map (which spans +-360 m plus the
# drag strip out to x = 4285).
var origin: Vector3 = Vector3(0.0, 0.0, -3000.0)
var area_size: float = 4000.0             ## square side. The road WINDS inside this box rather than
                                          ## running across it. D3 held this at 720 m because the
                                          ## whole box was ONE mesh and one collider; D4 streams the
                                          ## ground in chunks, so the box is now just the bound the
                                          ## road is routed inside and costs nothing where the road
                                          ## does not go. Centre (0, 0, -3000) with a 4 km side spans
                                          ## z -5000..-1000, still clear of the legacy map (+-360 m)
                                          ## and of the drag strip out at x 4285, z ~ 0.
var cell_size_m: float = 1.40625          ## THE invariant, and the reason area_cells is derived from
                                          ## it rather than the other way round. D3 measured that a
                                          ## 7.5 m road on the legacy map's 2.25 m/cell is only ~3
                                          ## vertices across, so its edges stair-step no matter how
                                          ## smooth the height function underneath is - and no
                                          ## height-field probe can see that, because it samples the
                                          ## function rather than the mesh. It took a screenshot to
                                          ## find and area_cells 320 -> 512 to fix. Growing the area
                                          ## must therefore add CELLS, never enlarge them.

var area_cells: int:                      ## derived: how many cells the box is wide at that pitch
	get:
		return maxi(int(round(area_size / maxf(cell_size_m, 0.01))), 1)

var chunk_cells: int = 32                 ## cells per streamed chunk. It lives HERE, not in
                                          ## stage_chunks.gd, because it is not only a streaming
                                          ## detail: chunks sit on a GLOBAL lattice and are built
                                          ## whole whenever they overlap the area, so this is what
                                          ## decides where the built ground actually ends - see
                                          ## ground_bounds(). Two places owning that number is how
                                          ## the road and the ground came to disagree by 25 m.

func ground_bounds() -> Rect2:
	## WHERE THE GROUND REALLY ENDS, which is NOT `origin +- area_size/2`. Chunks are `span` metres
	## square on a lattice anchored at the world origin, and stage_chunks._in_area() builds any chunk
	## that OVERLAPS the area - so the built ground runs out to the enclosing chunk lines, up to a
	## full chunk beyond the nominal box, by a different amount on each side and on each axis.
	##
	## Measured 2026-09-05, 12 seeds: the road stopped 1.0-1.6 m past the nominal box exactly as
	## intended, and the ground carried on for another **25 m** past that - uncarved hillside, since
	## the road corridor had ended. The tunnel's transition pad was told the map ended at the nominal
	## box, went flat there, and that 25 m of hillside stood over it and walled off the road. The
	## driver: "the terrain takes over after the driving path ends and envelops the transition pad -
	## causing a blockage of the path". Everything that needs to know where the map ends asks HERE.
	var span: float = float(chunk_cells) * (area_size / float(area_cells))
	var h: float = area_size * 0.5
	var x0: float = floorf((origin.x - h) / span) * span
	var x1: float = ceilf((origin.x + h) / span) * span
	var z0: float = floorf((origin.z - h) / span) * span
	var z1: float = ceilf((origin.z + h) / span) * span
	return Rect2(x0, z0, x1 - x0, z1 - z0)

static func depth_in(b: Rect2, x: float, z: float) -> float:
	## Signed distance INSIDE a bounds rect: positive on the ground, negative off it, zero on the
	## edge. Static and taking the rect, so a caller that queries it per ground lookup can hoist
	## ground_bounds() out of its hot path.
	return minf(minf(x - b.position.x, b.end.x - x), minf(z - b.position.y, b.end.y - z))

# --- THE HEIGHTMAP-IMPORT SEAM (§5 D3: "Design it; do not build it") ---------------------------
# Elevation must be reachable through ONE function so that swapping the procedural source for an
# imported DEM is a one-place change. stage_gen.gd calls elevation_at() and nothing else, so an
# importer only has to set `elevation_source` to a Callable(x, z) -> float and everything
# downstream - routing, the corridor flatten, the mesh, the collider - follows automatically.
# NOT BUILT: there is no importer, no file format and no resampling here, by design.
var elevation_source: Callable = Callable()

func elevation_at(x: float, z: float) -> float:
	## The single elevation entry point. Returns metres. If an external source is set it wins;
	## otherwise the caller's procedural field is used (stage_gen passes one in via set_fallback).
	if elevation_source.is_valid():
		return float(elevation_source.call(x, z))
	if _fallback.is_valid():
		return float(_fallback.call(x, z))
	return 0.0

var _fallback: Callable = Callable()

func set_fallback(fn: Callable) -> void:
	_fallback = fn

# --- derived ------------------------------------------------------------------------------------

func min_radius_m() -> float:
	## R = V^2 / (127 * (e + f)), the AASHTO/FHWA horizontal-curve relation, V in km/h and R in m.
	## This is the generator's hard constraint: no corner tighter than a road of this design speed
	## would be built with.
	var v := maxf(design_speed_kmh, 5.0)
	return (v * v) / (127.0 * maxf(superelevation + side_friction, 0.01))

func hairpin_radius_m() -> float:
	## Same AASHTO relation, the hairpin's own (much lower) design speed.
	var v := maxf(hairpin_design_speed_kmh, 5.0)
	return (v * v) / (127.0 * maxf(superelevation + side_friction, 0.01))

func curve_widening_m(curvature: float) -> float:
	## Off-tracking widening W = L^2/(2R) = L^2*k/2, total across the carriageway.
	var l := maxf(design_vehicle_wheelbase, 0.0)
	return minf(l * l * absf(curvature) * 0.5, widening_max_m)

func max_vertical_curvature() -> float:
	var v := maxf(design_speed_kmh, 5.0) / 3.6      # m/s
	return vertical_comfort_accel / maxf(v * v, 1.0)

func max_curvature() -> float:
	return 1.0 / maxf(min_radius_m(), 1.0)

func duplicate_def() -> StageDef:
	var d := StageDef.new()
	d.seed = seed; d.name = name
	d.snow = snow
	d.hillside = hillside; d.paced = paced; d.grass_color = grass_color; d.road_color = road_color
	d.length_m = length_m; d.sinuosity = sinuosity
	d.elevation_character = elevation_character
	d.width_m = width_m; d.width_var = width_var
	d.approach_flare_m = approach_flare_m
	d.start_runup_m = start_runup_m; d.finish_runoff_m = finish_runoff_m
	d.design_speed_kmh = design_speed_kmh
	d.superelevation = superelevation; d.side_friction = side_friction
	d.hairpin_design_speed_kmh = hairpin_design_speed_kmh
	d.design_vehicle_wheelbase = design_vehicle_wheelbase
	d.widening_max_m = widening_max_m
	d.max_grade = max_grade
	d.vertical_comfort_accel = vertical_comfort_accel
	d.surface = surface
	d.sealed_spacing_m = sealed_spacing_m
	d.sealed_len_min_m = sealed_len_min_m
	d.sealed_len_max_m = sealed_len_max_m
	d.sealed_blend_m = sealed_blend_m
	d.gravel_drag_m = gravel_drag_m
	d.loose_outside_gain = loose_outside_gain
	d.control_points = control_points.duplicate()
	d.control_tolerance_m = control_tolerance_m
	d.origin = origin; d.area_size = area_size; d.cell_size_m = cell_size_m
	d.chunk_cells = chunk_cells
	d.elevation_source = elevation_source
	return d
