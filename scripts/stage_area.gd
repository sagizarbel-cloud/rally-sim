extends StaticBody3D
class_name StageArea
## D3 — a generated stage, built as its OWN AREA (docs/PLAN-stages-ground-map.md §5 Phase D3, §1.1).
##
## §1.1 is settled: new maps go in a NEW area and the legacy map is preserved untouched as the
## calibration bed, because every baseline this project owns - drag-strip top speed, rally-loop lap
## feel, B3's bottoming statistics, A2's coast-down figures - is expressed in its terms. So this is
## additive: a separate body, a separate mesh, a separate collider, sharing nothing with stage.gd
## but the ground map it registers a layer with.
##
## Being a self-contained node is also the shape D5 wants, since the area manager loads and unloads
## whole areas. §5 D3's file list says stage.gd "becomes able to build a generated stage"; building
## it as its own node instead is a deliberate deviation, made because an area that can be unloaded
## in one piece is what D5 actually needs, and folding it into stage.gd would have to be undone.
##
## Static and short by design (§5): one heightmap, no streaming. D4 replaces the BUILD step, not
## the generator.

const SnowField := preload("res://scripts/snow_field.gd")
var snow: SnowField
var snowfall: MultiMeshInstance3D
var gen: StageGen                        ## owns the centreline and the elevation field
var def: StageDef

@export var shoulder := 6.0              ## metres of blend from road edge out to open terrain
@export var bank_gain := 3.0             ## superelevation: camber follows local curvature, as the
                                         ## legacy road does, so corners lean INTO the turn
@export var bank_max := 0.08
# --- berms and ruts: what a gravel road looks like after cars have used it -----------------------
# Traffic pushes material OUT of the corners, so it piles into a berm just past the road edge, and
# wears grooves along the edges of the used width. Both are lateral-profile features, so they live
# in height_at() alongside the corridor blend rather than being separate geometry.
@export var berm_height := 0.28          ## ridge height just outside the road edge (m).
                                         ## 0.55 drove as too aggressive; halved on the drive verdict.
@export var berm_pos := 1.1              ## how far past the edge the ridge peaks (m)
@export var berm_width := 1.6            ## ridge falloff width (m) - the "1-2 m" asked for
@export var berm_corner_gain := 0.7      ## extra berm on the OUTSIDE of a corner, where material goes
@export var rut_depth := 0.11            ## groove worn along each edge of the used width (m)
@export var rut_pos := 1.3               ## how far inside the road edge the groove sits (m)
@export var rut_width := 1.2             ## groove width (m)
# --- the two wheel tracks of the driven line (sagi, 2026-12-28) ------------------------------------
# Colour, light and grip only: a tyre-wide groove is far below the 1.4 m ground grid, so the height the
# car drives on does not change.
@export var track_width := 0.42          ## how wide a track fades out, metres (a tyre plus its wander)
@export var track_grip := 0.25           ## extra grip in the middle of a track, as a share: loose stones are
                                         ## swept off and the base is packed. Same number as wear.gd's rally loop line
@export var grass_color := Color(0.40, 0.42, 0.25)
@export var road_color := Color(0.58, 0.51, 0.39)
@export var seal_color := Color(0.26, 0.26, 0.28)   ## D6: the sealed stretches through settlements

# Coarse occupancy of the road corridor, built by walking the centreline once. Without it, building
# the mesh asks nearest_point() about all 103k terrain vertices, and for a vertex 500 m from the road
# the provably-correct ring search expands ~38 rings before it can stop - which took the build from
# instant to minutes. Most of the area is nowhere near the road, and this says so in one hash lookup.
var _corridor: Dictionary = {}
var _corridor_cell := 24.0
# Corridor cells in which the road MIGHT be sealed; every other cell of this area is certainly the
# stage's own gravel (or off the road). Built by _mark_sealed(), which carries the proof.
var _maybe_sealed: Dictionary = {}
var _cs := 0.0
var _n := 0
var _size := 0.0
var _origin := Vector3.ZERO
var _gb := Rect2()                       # where the BUILT ground ends; see in_area()
var _np_x := INF                         # one-entry nearest_point memo; see _nearest()
var _np_z := INF
var _np: Dictionary = {}

var car                                  # set by world.gd: watched for live stage-parameter edits
var chunks: StageChunks                  # D4: the streamed ground
var scenery: StageScenery                # plants, rocks, braking boards and spectators
const Hillside := preload("res://scripts/stage_hillside.gd")
var hill: Hillside                       # the bank, the valley and the tree wall; null on SHAKEDOWN
var _kept: Dictionary = {}               # stage name -> the Tab panel's stage sliders as they were left on it
var _pending := 0.0
var _last_params: Array = []

func _process(delta: float) -> void:
	## Live regeneration. The drive checklist asks the user to change `seed` and see a genuinely
	## different stage, and to change `sinuosity` and feel the character move - neither is testable
	## if the parameters only exist in code. Rebuilding terrain is not a per-slider-tick operation,
	## so edits are DEBOUNCED: move the slider freely, and the stage rebuilds once you stop.
	if car == null:
		return
	# The parameters travel as an ARRAY, never a Vector4. Vector4 stores 32-bit floats, and that
	# quietly broke the one promise this panel makes - "same seed = same stage, exactly":
	#   * the seed is a ~2e7 integer, where float32 spacing is 2, so every ODD seed was rounded to
	#     an even neighbour. Half of all seeds were unreachable and seed N vs N+1 gave the SAME road.
	#   * sinuosity 0.85 round-trips through float32 as 0.850000023841858, so the FIRST rebuild
	#     silently built a different road from the one the identical-looking parameters had built at
	#     startup - measured: the startup road and a rebuild with untouched sliders had different
	#     centrelines. That also made returning to a seed unable to reproduce its own stage.
	# GDScript int and float are both 64-bit, so an Array carries all four exactly.
	if snow != null and in_area(car.global_position.x,car.global_position.z):
		snow.upload(car.global_position)
		if snowfall == null and (car._stage_night or car.snow_fall > 0) and DisplayServer.get_name() != "headless":
			snowfall = preload("res://scripts/snowfall.gd").new()
			snowfall.car = car
			add_child(snowfall)
	var now: Array = _params()
	if _last_params.is_empty():
		# First tick: the area is ALREADY built from these values by _ready(). Recording them without
		# arming the debounce is what stops a spurious rebuild ~0.55 s into every session, which used
		# to throw away the road _ready() had just built and (see above) replace it with a different one.
		_last_params = now
		return
	if now != _last_params:
		_last_params = now
		_pending = 0.55
		return
	if _pending <= 0.0:
		return
	_pending -= delta
	if _pending <= 0.0:
		_regenerate(now)

func _regenerate(p: Array) -> void:
	def.seed = int(p[0])
	def.sinuosity = float(p[1])
	def.elevation_character = float(p[2])
	def.design_speed_kmh = float(p[3])
	_rebuild()

func load_stage(stage_name: String) -> void:
	## Put another stage of the [B] list in this area. One stage is in memory at a time, and everything that holds
	## this area (road reset, tunnels, pace notes, the streamer) goes on holding it; `regenerated` tells them.
	if def.name == stage_name:
		return
	if car != null:
		_kept[def.name] = _params()
	def = StageDef.named(stage_name)
	if _kept.has(stage_name):
		var p: Array = _kept[stage_name]
		def.seed = int(p[0])
		def.sinuosity = float(p[1])
		def.elevation_character = float(p[2])
		def.design_speed_kmh = float(p[3])
	_show_params()
	_rebuild()

func _params() -> Array:
	return [int(car.stage_seed), float(car.stage_sinuosity), float(car.stage_elevation), float(car.stage_design_speed)]

func _show_params() -> void:
	## The Tab panel's stage sliders are the car's variables: set them to the stage that is now loaded.
	if car == null:
		return
	car.stage_seed = float(def.seed)
	car.stage_sinuosity = def.sinuosity
	car.stage_elevation = def.elevation_character
	car.stage_design_speed = def.design_speed_kmh
	_last_params = _params()
	_pending = 0.0

func _rebuild() -> void:
	gen = StageGen.new(def)
	gen.generate()
	_np_x = INF                          # the memo answers for the OLD road until this is cleared
	_np_z = INF
	_corridor.clear()
	for c in get_children():
		c.queue_free()
	_adopt()
	_mark_corridor()
	_mark_sealed()
	_build()
	_build_markers()
	emit_signal("regenerated")

signal regenerated

func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_adopt()
	_mark_corridor()
	_mark_sealed()
	_build()
	_build_markers()

func _adopt() -> void:
	## What this area copies out of its StageDef.
	_size = def.area_size
	_n = def.area_cells + 1
	_cs = _size / float(def.area_cells)
	_origin = def.origin
	_gb = def.ground_bounds()
	grass_color = def.grass_color
	road_color = def.road_color
	snowfall = null
	snow = SnowField.new(self) if def.snow else null
	hill = Hillside.new(def, gen) if def.hillside else null
	_coarse.clear()
	_quad_key = Vector2i(1 << 30, 0)

# ---------------------------------------------------------------- the ground

func _mark_corridor() -> void:
	var cl := gen.centreline
	if cl == null:
		return
	_corridor_cell = Hillside.REACH if hill != null else def.width_m * 0.5 + shoulder + 8.0
	var s := 0.0
	var stepm := _corridor_cell * 0.4
	while s <= cl.length():
		var p: Dictionary = cl.point_at(s)
		var pos: Vector3 = p["pos"]
		var k := _ckey(pos.x, pos.z)
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				_corridor[Vector2i(k.x + dx, k.y + dz)] = true
		s += stepm

func _mark_sealed() -> void:
	## WHERE THE ROAD COULD POSSIBLY BE SEALED, as a set of corridor cells - so that everywhere else
	## "is this sealed?" is one hash lookup instead of a nearest-road search.
	##
	## Why it is worth having: 87% of a stage is plain gravel, yet every ground question on it paid
	## for nearest_point() just to learn that the mix is zero. The roughness field asks 36 times a
	## tick (nine samples under each wheel); measured, that was 670 us a tick on gravel - half of
	## everything the car's physics costs on SHAKEDOWN, against 300 us on the legacy map.
	##
	## WHY A CELL OUTSIDE THIS SET IS EXACTLY ZERO, not approximately. surface_mix() returns 0.0
	## whenever `s` lies in no sealed section's open interval (a0, a1), so it is enough to show that
	## a point whose nearest_point() `s` IS in such an interval always lands in a marked cell:
	##   1. A point p that passes near_road() sits in a cell touching the cell of some corridor walk
	##      point w, which is ON the centreline, so |p - w| < 2*sqrt(2) cells.
	##   2. nearest_point() starts from the nearest SAMPLE b, and w lies on a segment whose nearer
	##      end is at most half a segment away, so |p - b| <= |p - w| + seg/2.
	##   3. The `s` it returns is on one of the two segments touching b, so if that `s` is inside
	##      (a0, a1) then b's own arc length is inside (a0 - seg, a1 + seg).
	##   4. This walk covers exactly that range in steps of `stepm`, so some walk point u is within
	##      stepm/2 of b along the road, and therefore |p - u| < 2*sqrt(2) cells + seg/2 + stepm/2.
	## Marking every cell within that distance of each u therefore covers p. `reach` is that distance
	## in cells, DERIVED from the three lengths - `seg` is read off the centreline, not assumed.
	## Conservative by construction: it over-marks a ring of plain gravel around each sealed stretch
	## (which then takes the old, slower path and gets the same answer) and can never under-mark.
	_maybe_sealed.clear()
	if gen == null or gen.centreline == null:
		return
	var cl := gen.centreline
	var seg: float = cl.max_segment_length()
	var stepm: float = _corridor_cell * 0.1
	var reach_m: float = 2.0 * sqrt(2.0) * _corridor_cell + seg * 0.5 + stepm * 0.5
	var reach: int = int(ceil(reach_m / _corridor_cell))
	for sec in gen.sealed_sections():
		var s: float = maxf(float(sec["s0"]) - seg, 0.0)
		var s_end: float = minf(float(sec["s1"]) + seg, cl.length())
		while true:
			var p: Dictionary = cl.point_at(minf(s, s_end))
			var pos: Vector3 = p["pos"]
			var k := _ckey(pos.x, pos.z)
			for dx in range(-reach, reach + 1):
				for dz in range(-reach, reach + 1):
					_maybe_sealed[Vector2i(k.x + dx, k.y + dz)] = true
			if s >= s_end:
				break
			s += stepm

func road_is_gravel_at(x: float, z: float) -> bool:
	## TRUE only where this area's ground is CERTAINLY not sealed: road_mix_at() would return
	## exactly 0.0 here, on the road or off it. FALSE means "might be sealed - ask properly", never
	## "is sealed". The ground map uses it to answer road class and tarmac-or-not without the
	## nearest-road search (see _mark_sealed for the proof that makes that exact).
	return not _maybe_sealed.has(_ckey(x, z))

func _ckey(x: float, z: float) -> Vector2i:
	return Vector2i(int(floor(x / _corridor_cell)), int(floor(z / _corridor_cell)))

func near_road(x: float, z: float) -> bool:
	return _corridor.has(_ckey(x, z))

func height_at(x: float, z: float) -> float:
	return sample_at(x, z).x

func _road_blend(x: float, z: float) -> float:
	return sample_at(x, z).y

## The edge distance sample_at() reports for a point that is nowhere near the road and therefore
## never paid the nearest_point search. StageChunks reads it to tell which vertices a chunk had to
## search for - see its cost measurement. One constant so the two files cannot disagree.
const OFF_CORRIDOR := 999.0

func sample_at(x: float, z: float) -> Vector3:
	## (height, road blend, EDGE DISTANCE) from ONE nearest_point call.
	##
	## The third component is metres OUTSIDE the carriageway edge (negative = on the road). It exists
	## so the chunk mesh can carry a DISTANCE FIELD per vertex and threshold it per PIXEL, instead of
	## carrying an already-thresholded colour and letting the rasteriser interpolate that. Those are
	## not the same picture: a thresholded colour interpolated across a triangle puts the road edge on
	## the triangulation, which is the sawtooth the driver sees. `d` is near-linear across a quad, so
	## thresholding it in the fragment shader gives a smooth curve at the SAME vertex count.
	##
	## D4 measured why this is one function and not two: nearest_point costs 11.4 us on the corridor
	## - 96% of everything a chunk vertex costs, against 0.08 us for the collider cook the plan
	## warned about - and building a chunk needs BOTH the height and the colour blend at every
	## vertex. Asking separately paid that 11.4 us twice. Returns a Vector2 rather than a Dictionary
	## deliberately: D1 measured a Dictionary on a per-vertex path at 0.487 ms/tick against 0.153 for
	## the same work returned by value.
	## Base terrain, with the road corridor cut into it. The road holds the elevation the generator
	## solved for (grade-limited, so it is NOT simply the terrain height) and the ground blends up or
	## down to meet it over `shoulder` metres - which is where the cut and fill becomes visible.
	var base: float = def.elevation_at(x, z)
	if gen == null or gen.centreline == null or not near_road(x, z):
		return Vector3(base, 0.0, OFF_CORRIDOR)
	var np := _nearest(x, z)
	var lat: float = absf(float(np["lateral"]))
	var half: float = _half_at(np)
	var blend: float = 1.0 - smoothstep(half, half + 2.0, lat)
	if hill == null and lat >= half + (14.0 if snow != null else shoulder):
		return Vector3(base, blend, lat - half)
	var s: float = float(np["s"])
	var road: Dictionary = gen.centreline.point_at(s)
	var road_y: float = (road["pos"] as Vector3).y
	var signed: float = float(np["lateral"])

	# SUPERELEVATION. Two things here were the "jagged edges" bug, both measured:
	#   - the curvature came straight from the nearest SAMPLE, a numerical second difference that
	#     swings 70% of its range over 2 m of road, so neighbouring terrain vertices banked
	#     differently. It now comes from gen.bank_curvature_at(), smoothed over the superelevation
	#     runoff length.
	#   - the lever arm was the full lateral distance, out to the far edge of the shoulder, which
	#     amplified that noise the further you got from the road. Superelevation is a property of
	#     the CARRIAGEWAY, so the arm is clamped to the road half-width.
	# Together these took the worst transverse height step from 0.56 m to well under the legacy
	# road's own figure.
	var k: float = gen.bank_curvature_at(s)
	var bank := clampf(k * bank_gain, -bank_max, bank_max) * clampf(signed, -half, half)
	if hill != null:
		return Vector3(hill.height(x, z, signed, half, s, road_y + bank, base), blend, lat - half)
	var t := 1.0 - smoothstep(half, half + shoulder, lat)
	var h := lerpf(base, road_y + bank, t)

	# BERM: material pushed out of the corners piles just past the road edge, and piles MORE on the
	# outside of a corner than the inside - which is the side that gets pushed.
	#
	# THIS TEST WAS INVERTED, and had been since D3. `signed * k < 0` is the INSIDE, measured by D6's
	# sign probe: step a point the way the heading turns - that is the centre of curvature - and ask
	# nearest_point which sign of `lateral` it lands on. 98-100% of ~4000 samples across six seeds
	# say the inside is `lateral * curvature < 0`, and bank_curvature_at agrees in sign with
	# nearest_point's curvature on the same samples. So the extra corner berm has been piling on the
	# INSIDE of every corner, against what this comment says it is for. Nothing else could see it:
	# the berm was there, it was the right height, and it was on the wrong side.
	if snow != null:
		# Extend the cut beneath the bank. The old 6 m tie-in to the hillside
		# could put a 30% hard ramp right under a soft shoulder.
		return Vector3(lerpf(road_y+bank,base,smoothstep(7,14,lat-half)),blend,lat-half)
	var outside: float = 1.0 if signed * k > 0.0 else 0.0
	var bh: float = berm_height * (1.0 + berm_corner_gain * outside * clampf(absf(k) / maxf(def.max_curvature(), 1e-5), 0.0, 1.0))
	var bd: float = lat - half - berm_pos
	h += bh * exp(-(bd * bd) / maxf(berm_width * berm_width, 0.01))

	# RUT: a groove worn along each edge of the used width. Shallow, and INSIDE the road, so it is
	# something the car runs a wheel into rather than a wall.
	# Ruts sit a FIXED distance from the centreline, not from the edge: they are where wheels run,
	# and the road's width profile varies along its length, so pinning them to the edge made them
	# snake in and out - which showed up as along-road wobble at a fixed offset.
	var rd: float = lat - maxf(def.width_m * 0.5 - rut_pos, 0.0)
	h -= rut_depth * exp(-(rd * rd) / maxf(rut_width * rut_width, 0.01)) * t
	return Vector3(h, blend, lat - half)

func _half_at(np: Dictionary) -> float:
	## Middle of the road to its edge, on the side asked about.
	var half: float = float(np["width"]) * 0.5
	if hill != null:
		half += hill.apron_at(float(np["s"]), signf(float(np["lateral"])))
	return half

func colour_at(x: float, z: float) -> Color:
	if snow != null:
		return road_color
	## D6: what the ground LOOKS like here, from the SAME blend factor that set its grip. effects.gd
	## lifts dust colour from this, so a car on a sealed stretch must not throw gravel-coloured dust.
	## The chunk shader draws the same three colours from the same two fields (see EDGE_SHADER); this
	## is the value-level answer for consumers that cannot read a mesh.
	if gen == null or gen.centreline == null or not near_road(x, z):
		return grass_color
	var np := _nearest(x, z)
	var lat: float = absf(float(np["lateral"]))
	var half: float = _half_at(np)
	var t: float = 1.0 - smoothstep(half, half + 2.0, lat)
	var surf: Color = Color(road_color).lerp(Color(seal_color), road_mix_at(x, z))
	return Color(grass_color).lerp(surf, t)

func on_road(x: float, z: float) -> bool:
	if gen == null or gen.centreline == null or not near_road(x, z):
		return false
	var np := _nearest(x, z)
	return absf(float(np["lateral"])) < _half_at(np) + 1.0

func _nearest(x: float, z: float) -> Dictionary:
	## ONE nearest_point per position, however many consumers ask for it. The ground map calls
	## on_road() and then road_mix_at() for the same point, and grip, surface, road class and audio
	## may each ask again for the same wheel in the same tick - every one of them otherwise paying
	## the 11.4 us search D4 measured as 96% of what a chunk vertex costs. A one-entry memo is enough
	## because the repeats are always immediate; a bigger cache would only add bookkeeping.
	## INVALIDATED IN _regenerate(), because `gen` is replaced there and a stale entry would answer
	## with the previous seed's road.
	if x == _np_x and z == _np_z:
		return _np
	_np = gen.centreline.nearest_point(x, z)
	_np_x = x
	_np_z = z
	return _np

# --- a hillside stage's ground, vertex by vertex -----------------------------------------------------
# The road search costs 7 us on the road and 38 us 50 m from it, and half of what stands between and behind the tree
# walls is out there, where nobody sees it. So past FAR_M only every fourth grid point is asked for, and the ones
# between are blended from those. The rule depends on the grid alone, so neighbouring chunks agree at their seams.
const FAR_M := 20.0                      ## m outside the gravel; the last row of trees ends at about 11
var lattice_line := 0.0                  ## second and third answer of lattice_at(): line_offset_at(), and 1 on the hill side of the road, 0 on the valley side
                                         ## (the ditch is drawn on that side only)
var lattice_bank := 0.0
var _coarse: Dictionary = {}             ## Vector2i(every fourth grid point) -> [height, blend, edge, line, bank]
var _quad_key := Vector2i(1 << 30, 0)    ## the last square of four asked for, and its corners ([] = too near the road)
var _quad: Array = []

func lattice_at(gx: int, gz: int) -> Vector3:
	## sample_at() for the ground grid's point (gx, gz), plus lattice_line and lattice_bank.
	var key := Vector2i(gx >> 2, gz >> 2)
	if key != _quad_key:
		_quad_key = key
		_quad = [_coarse_at(key), _coarse_at(key + Vector2i(1, 0)), _coarse_at(key + Vector2i(0, 1)), _coarse_at(key + Vector2i(1, 1))]
		for c in _quad:
			if float(c[2]) < FAR_M:
				_quad = []
				break
	if _quad.is_empty():
		return _lattice_exact(gx, gz)
	var fx: float = float(gx & 3) * 0.25
	var fz: float = float(gz & 3) * 0.25
	var out := [0.0, 0.0, 0.0, 0.0, 0.0]
	for n in range(5):
		out[n] = lerpf(lerpf(_quad[0][n], _quad[1][n], fx), lerpf(_quad[2][n], _quad[3][n], fx), fz)
	lattice_line = out[3]
	lattice_bank = out[4]
	return Vector3(out[0], out[1], out[2])

func _lattice_exact(gx: int, gz: int) -> Vector3:
	var x: float = float(gx) * _cs
	var z: float = float(gz) * _cs
	var smp := sample_at(x, z)
	lattice_line = OFF_CORRIDOR
	lattice_bank = 0.0
	if smp.z != OFF_CORRIDOR:
		var np := _nearest(x, z)                      # the memo: sample_at just asked
		var s: float = np["s"]
		lattice_line = float(np["lateral"]) - gen.driven_line_at(s)
		lattice_bank = maxf(hill.up_at(s) * signf(float(np["lateral"])), 0.0)
	return smp

func _coarse_at(k: Vector2i) -> Array:
	var c = _coarse.get(k)
	if c == null:
		var s := _lattice_exact(k.x * 4, k.y * 4)
		c = [s.x, s.y, s.z, lattice_line, lattice_bank]
		if _coarse.size() > 20000:
			_coarse.clear()
		_coarse[k] = c
	return c

func road_mix_at(x: float, z: float) -> float:
	## D6: 0 = the stage's own gravel, 1 = sealed. The ground map interpolates grip, road class,
	## colour and audio from this ONE number, which is what makes it impossible for the tyre to grip
	## one surface while the audio plays another. Off the road there is nothing to mix.
	if gen == null or gen.centreline == null:
		return 0.0
	# Off the corridor there is nothing to mix; and in a cell that cannot hold sealed road the
	# answer is exactly 0.0 without asking where the road is (see _mark_sealed).
	var k := _ckey(x, z)
	if not _maybe_sealed.has(k) or not _corridor.has(k):
		return 0.0
	var np := _nearest(x, z)
	return gen.surface_mix(float(np["s"]), float(np["lateral"]), float(np["curvature"]),
			float(np["width"]))

func line_offset_at(x: float, z: float) -> float:
	## Metres from the DRIVEN LINE, signed. The chunk mesh carries it per vertex and the shader draws the two
	## tracks from it, so the tracks you see are the tracks you grip on (see track_at).
	if gen == null or gen.centreline == null or not gen.has_driven_line() or not near_road(x, z):
		return OFF_CORRIDOR
	var np := _nearest(x, z)
	return float(np["lateral"]) - gen.driven_line_at(float(np["s"]))

func track_at(x: float, z: float) -> float:
	## 1 in the middle of a wheel track, fading to 0 beside it. The same formula is in EDGE_SHADER.
	var d: float = (absf(line_offset_at(x, z)) - gen.line_half_car_m) / track_width
	return exp(-d * d) if absf(d) < 4.0 else 0.0

func line_gain_at(x: float, z: float) -> float:
	## What the driven line multiplies the ground's grip by. 1 beside it, off the road and on sealed road.
	if car != null:
		track_grip = float(car.stage_track_grip)
	if track_grip == 0.0:
		return 1.0
	var t: float = track_at(x, z)                # 0 off the road too: the line keeps clear of the edges
	return 1.0 + track_grip * t * (1.0 - road_mix_at(x, z)) if t > 0.0 else 1.0

func in_area(x: float, z: float) -> bool:
	## Cheap bounding test. The ground map calls this FIRST on every classification query, so that
	## driving on the legacy map costs one box test rather than a centreline lookup - which is why
	## the bounds are cached rather than re-derived here.
	##
	## THE BOUNDS ARE THE GROUND'S, NOT THE NOMINAL BOX'S (see StageDef.ground_bounds). The streamer
	## builds whole chunks off a global lattice, so there is real, drivable stage ground for up to a
	## chunk past `area_size` - measured at 25 m. Testing the nominal box left that ring of ground
	## unclaimed by this layer, so the ground map fell through to the legacy map's answers for it.
	return StageDef.depth_in(_gb, x, z) >= 0.0

func spawn_transform() -> Transform3D:
	## At the BEGINNING of the run-up, facing down the road - so you launch, cross the start line,
	## and the clock starts on the line rather than under the car. Same idea as the legacy circuits'
	## `start_runup`.
	##
	## Orientation uses looking_at, NOT a hand-rolled atan2. The first version computed
	## `atan2(h.x, h.y)`, which spawned the car facing exactly BACKWARDS: a Y-rotation by theta puts
	## forward at (-sin, 0, -cos), so matching a heading (h.x, h.y) needs atan2(-h.x, -h.y). Godot's
	## forward is -Z and looking_at already knows that, so it cannot get the sign wrong.
	## SPAWN 45 m BEFORE THE START LINE, not at s = 0. D5 extended the run-up to reach the map edge,
	## so s = 0 is now the boundary - and the tunnel's transition pad sits on it. Spawning there put
	## the car INSIDE the pad with no way out ("when spawning i spawned inside the transition pad and
	## couldnt get out"). Measuring back from the START GATE instead keeps the launch exactly as it
	## always was, however long the approach becomes.
	var cl := gen.centreline
	var s_spawn: float = clampf(gen.timed_start_s - 45.0, 0.0, cl.length())
	var p0: Dictionary = cl.point_at(s_spawn)
	var pos: Vector3 = p0["pos"]
	var h: Vector2 = p0["heading"]
	var origin := Vector3(pos.x, height_at(pos.x, pos.z) + 1.8, pos.z)
	var fwd := Vector3(h.x, 0.0, h.y).normalized()
	return Transform3D(Basis(), origin).looking_at(origin + fwd, Vector3.UP)

# ---------------------------------------------------------------- build

func _build() -> void:
	## D4: the ground is STREAMED now. This used to build one 513x513 mesh and one HeightMapShape3D
	## over the whole 720 m box, which is why the stage could only ever be ~900 m long - a 5 km
	## stage in one slab is 18 billion cells at the 1.41 m the road edges need. The chunk manager
	## owns the same height function; see scripts/stage_chunks.gd for why the cost that forced this
	## design is sample_at() and not the collider cook the plan expected.
	# First, because it settles where people stand, and the forest must leave those places open.
	scenery = StageScenery.new()
	scenery.name = "Scenery"
	scenery.setup(self)
	scenery.car = car
	add_child(scenery)
	scenery.build_crowd()
	chunks = StageChunks.new()
	chunks.name = "Chunks"
	chunks.area = self
	chunks.car = car
	add_child(chunks)
	chunks.configure()
	chunks.prime(_prime_point())

func attach_car(c) -> void:
	## world.gd wires the car AFTER the area is in the tree, so _ready() has already primed the
	## ground from the spawn point. Re-derive once the car exists, because the lead distance comes
	## from the car's own top speed - re-gear the car and the streamer follows.
	car = c
	scenery.car = c
	# its wheels feel the streamed chunks, its body only the seamless piece StageChunks keeps under it
	c.add_collision_exception_with(self)
	c.collision_mask |= StageChunks.CAR_GROUND_LAYER
	if def.hillside:                       # started on it: the sliders still show SHAKEDOWN's numbers
		_show_params()
	if chunks != null:
		chunks.car = c
		chunks.configure()

func _prime_point() -> Vector3:
	## WHAT A LIVE SEED CHANGE MEANS UNDER STREAMING - decided here rather than left implicit.
	## D3 rebuilt the whole 720 m box on every parameter edit, which was affordable for one slab and
	## is impossible for a 4 km corridor. The rule is: DROP EVERY CHUNK AND RE-STREAM FROM WHERE THE
	## CAR IS. `_regenerate` already frees the chunk manager with the rest of the area's children, so
	## the drop is free; the only real question is where the new ground must be solid FIRST, and the
	## answer is under the car - not at the start line. Priming at the start line was right at
	## startup, when that is where the car is, and wrong for a seed change made from half way down
	## the stage, which would leave the car over ground that had not been built yet.
	## (When the car is on SHAKEDOWN, world.gd also respawns it, because the road it was driving no
	## longer exists - a new seed is a new road, not a repaint of the old one.)
	if car != null and in_area(car.global_position.x, car.global_position.z):
		return car.global_position
	if gen != null and gen.centreline != null:
		var p0: Dictionary = gen.centreline.point_at(0.0)
		return p0["pos"]
	return _origin

func _physics_process(_d: float) -> void:
	if chunks == null or car == null:
		return
	# The Tab panel binds VEHICLE properties, so the streaming budget is mirrored on the car and
	# pushed here - the same pattern stage_seed / stage_sinuosity use.
	if snow != null:
		snow.sync(car)
	var b: float = float(car.stage_chunk_budget_ms)
	if not is_equal_approx(b, chunks.build_budget_ms):
		chunks.build_budget_ms = b
		chunks._derive()                     # the lead distance is derived FROM the budget
	# ...and the same for the RESIDENT chunk budget, which sizes the far field. Both are pushed
	# every tick rather than debounced: unlike the seed they change no geometry, so re-deriving is
	# cheap and the readout tracks the slider while you are still moving it.
	var n: float = float(car.stage_max_chunks)
	if not is_equal_approx(n, chunks.chunk_budget):
		chunks.chunk_budget = n
		chunks._derive()                     # the road window's length derives from it
	var bc: int = 1 if hill != null else int(car.stage_band_chunks)      # the tree wall hides the rest
	if bc != chunks.band_chunks:
		chunks.band_chunks = bc
		chunks._derive()                     # ...and its price per metre from this
	chunks.update(car.global_position)
	chunks.lay_car_ground(car.global_position)


func _build_markers() -> void:
	# The gates mark the TIMED window: run-up before START, runoff after FINISH.
	_gate(gen.timed_start_s, "START")
	_gate(gen.timed_end_s, "FINISH")

func _gate(s: float, label: String) -> void:
	var p: Dictionary = gen.centreline.point_at(s)
	var pos: Vector3 = p["pos"]
	var h: Vector2 = p["heading"]
	var side := Vector3(-h.y, 0.0, h.x)
	var w: float = float(p["width"]) * 0.5 + 1.5
	for sgn in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.12; cyl.bottom_radius = 0.12; cyl.height = 3.0
		post.mesh = cyl
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.95, 0.95, 0.95) if label == "START" else Color(0.9, 0.2, 0.2)
		post.material_override = m
		var base := pos + side * (w * float(sgn))
		post.position = Vector3(base.x, height_at(base.x, base.z) + 1.5, base.z)
		add_child(post)
	var lbl := Label3D.new()
	lbl.text = label
	lbl.font_size = 96
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(pos.x, height_at(pos.x, pos.z) + 4.0, pos.z)
	add_child(lbl)
