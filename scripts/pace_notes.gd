extends CanvasLayer
## Co-driver pace notes for the dirt rally LOOP *and* the asphalt RING.
##
## Corners are detected per circuit from the road geometry (signed curvature + crests) and turned into
## rally notes (direction, severity 1=hairpin..6=flat, modifiers long/tightens/opens/crest/into). Each
## frame we pick whichever circuit you're actually driving (nearest centreline) and call ITS corners
## ahead of time -- spoken via OS text-to-speech + shown on-screen. Quiet when off both circuits.

var car          # RigidBody3D
var stage        # RallyStage (uses _road / _asphalt_r / _height / road_center)
var stage_area   # D3: StageArea for the generated stage - read for its timed FINISH gate

@export var samples := 1440           # samples per circuit centreline
var centrelines: Array = []           # D2: one Centreline per circuit, set by world.gd (stage order)
# D3: a route no longer has to be `samples` points long, nor closed. The generated stage is an OPEN
# road with its own sample count, so detection reads these instead of the export and never wraps
# past an end that does not exist.
var _rn := 0
var _rloop := true
@export var curv_min_dirt := 0.011    # rally loop corner threshold (1/m ~ 90 m radius)
@export var curv_min_asph := 0.003    # asphalt ring threshold (big-radius street circuit -> gentler)
@export var asph_sev_scale := 0.30    # asphalt corners are big-radius but FAST -> scale radius down for severity
@export var merge_gap := 14.0         # merge same-direction corner fragments closer than this (m)
@export var link_gap := 26.0          # straight shorter than this -> corners are "into" each other
@export var lead_base := 24.0         # call a corner this many metres before it...
@export var lead_time := 1.35         # ...plus this many seconds of travel (faster = earlier call).
                                      # 30 m + 1.7 s called ~67 m ahead at 80 km/h, which drove as
                                      # too early; 24 + 1.35 is ~2.3 s of warning at that speed.
@export var on_route_dist := 45.0     # only call notes within this distance of a circuit centreline
@export var crest_prom := 0.7         # elevation bump (m) that counts as a crest
@export var speech_rate := 1.18       # co-drivers talk briskly
@export var curve_window_m := 12.0    # stages: curvature is heading change over this much road (~3 car lengths)
@export var hairpin_sweep := 2.09     # stages: only a corner turning at least this far (120 deg) is a hairpin
@export var hairpin_line_r := 18.0    # stages: ...and only when the line through it is tighter than this
@export var line_use := 0.5           # stages: share of the spare road width a grade assumes you use. Notes are
                                      # written to be safe, so not 1.0: that graded SHAKEDOWN two steps faster
const CAR_HALF_W := 0.9
@export var curv_min_stage := 0.005   # roads with a driven line: a bend starts counting at R 200 m...
@export var turn_min_stage := 0.17    # ...and is called when ALL of it turns at least this far (rad, ~10 deg)
@export var show_ahead := 250.0       # the screen names the next corner only within this many metres
# THE ROAD BOOK (stages only): what joins one note to the next. Everything here is asked of a speed profile of
# the road - how fast the car can be going at each metre - and not of fixed distances; see _speed_profile.
@export var g_per_grip := 0.75        # g of tyre force per unit of ground grip. Measured: 69 km/h to 0 in 22.5 m at grip 1.10
@export var brake_use := 0.8          # share of that grip a driver really brakes with
@export var power_use := 0.7          # share of the engine's peak power that reaches the road on average
@export var brake_call_kmh := 25.0    # a corner that takes at least this much speed off gets a braking word
@export var brake_room := 50.0        # closer to the corner before than this, the braking corner is "immediate"
@export var brake_step_kmh := 10.0    # ...and only if it is this much slower than the bend before: 3 after 3 is rhythm, not braking
@export var link_time := 1.2          # s from leaving one note to the next bend: closer than this is "into"
@export var say_dist_min := 40.0      # m of road between two notes before the distance is worth saying
@export var react_time := 0.7         # s between hearing a word and acting on it
@export var eye_height := 1.15        # m, driver's eyes above the road: what a crest hides is worked out from here
@export var crest_hides := 1.0        # m: a crest is called when it hides something this tall inside stopping distance
@export var crest_light := 0.35       # a crest that takes at least this share of the car's weight is called even if you see over it
@export var shape_min_m := 14.0       # the gentle end of a bend must last this long to be worth "tightens" / "opens"
@export var debug_print := false      # print detected notes per circuit on startup (headless validation)

const _NUMW := ["", "one", "two", "three", "four", "five", "six"]

var _routes: Array = []                # each: {name, pts, arc, elev, total, corners}
var _active := -1

var _voice := ""
var _tts := false
var _cur_label: Label
var _next_label: Label
var _hold := 0.0
var _cur_col := Color(-1, -1, -1)       # the note colour currently applied; see _update_ui

func _ready() -> void:
	layer = 6
	_build_ui()
	_init_tts()
	rebuild_routes()

func rebuild_routes() -> void:
	## D3: also called when the SHAKEDOWN stage is regenerated from the Tab panel, so the co-driver
	## is never reading notes for a road that no longer exists.
	# D2: routes come from the shared Centreline per circuit, not from sampling theta here.
	# NOTE the index convention differs from stage/time_trial: this file used 0=RALLY LOOP /
	# 1=ASPHALT RING while stage._circuit_r uses 0=DIRT CIRCLE / 1=RALLY LOOP / 2=ASPHALT RING.
	# Taking centrelines by stage index removes that second convention.
	_routes.clear()
	if centrelines.size() >= 3:
		_routes.append(_build_route(centrelines[1], "RALLY LOOP", curv_min_dirt, 1.0))
		_routes.append(_build_route(centrelines[2], "ASPHALT RING", curv_min_asph, asph_sev_scale))
	# D3: the generated stage. It reaches corner detection through exactly the same door as the two
	# polar circuits, because D2 made _build_route take a Centreline - which is the whole reason
	# that phase existed. Its note list is the generator's real acceptance test (§3.6).
	var stage_cl: Centreline = null
	for i in range(3, centrelines.size()):           # one stage is loaded at a time; the other entries are null
		if centrelines[i] != null:
			stage_cl = centrelines[i]
	if stage_cl != null:
		var stage_name: String = stage_area.def.name if stage_area != null and stage_area.def != null else "SHAKEDOWN"
		# The stage is TIMED between its gates; the run-up and runoff are road you drive but are not
		# scored on. Pass the finish GATE so the co-driver calls the finish where the clock stops.
		var s_fin := -1.0
		if stage_area != null and stage_area.gen != null:
			s_fin = float(stage_area.gen.timed_end_s)
		var line := Callable()
		if stage_area != null and stage_area.gen != null and stage_area.gen.has_method("has_driven_line") \
				and stage_area.gen.has_driven_line():
			line = stage_area.gen.driven_line_at
		_routes.append(_build_route(stage_cl, stage_name, curv_min_dirt, 1.0, s_fin, true, line))
	_active = -1
	_build_nearest_grid()
	if debug_print:
		_dump()

func notes_of(route: String) -> Array:
	for r in _routes:
		if r["name"] == route:
			return r["corners"]
	return []

# ---------------------------------------------------------------- nearest route point, exactly

# _process() needs the nearest point across EVERY route, every frame, and it used to get it by
# testing all of them - 4,494 points with the generated stage loaded, measured at 0.35-0.41 ms a
# frame, two thirds of all idle script time in the game. The points never move, so they are binned
# once into a uniform grid and the search walks outward ring by ring, exactly as
# Centreline._nearest_sample does, stopping only when the answer is PROVABLE.
#
# THE ANSWER IS THE SAME ONE, not a nearby one: same distance expression, same winner on an exact
# tie (the lowest route, then the lowest index - which is what a first-wins scan in route order
# gives), and the stop test carries a 1% margin so that 32-bit rounding in the distance can never
# let an unscanned point beat the winner. Far from every route the walk would cost more than the
# scan it replaces, so past a derived distance it IS that scan.
var _ng: Dictionary = {}              # cell -> PackedInt32Array of (route << 20 | index)
var _ng_cell := 16.0
var _ng_min_x := 0.0
var _ng_min_z := 0.0
var _ng_max_x := 0.0
var _ng_max_z := 0.0
var _ng_max_ring := 0
var _ng_brute := 0.0                  # beyond this distance from the routes the full scan is cheaper
var _ng_ring_limit := 0               # ...which is this many rings of cells
var _ng_last_d := 0.0                 # the last answer's distance, and where it was asked from:
var _ng_last_p := Vector3.ZERO        # the nearest point cannot come closer faster than the car moves
const NG_PROBE_COST := 5.6            # one cell probe costs this many point tests (measured, see below)
var _nb_d := 1e18                     # the three results of _nearest_route_point()
var _nb_r := -1
var _nb_j := 0

func _build_nearest_grid() -> void:
	_ng.clear()
	var n := 0
	var total_len := 0.0
	var first := true
	for route in _routes:
		var rpts: PackedVector3Array = route["pts"]
		n += rpts.size()
		total_len += float(route["total"])
		for p in rpts:
			if first:
				_ng_min_x = p.x; _ng_max_x = p.x; _ng_min_z = p.z; _ng_max_z = p.z
				first = false
			_ng_min_x = minf(_ng_min_x, p.x); _ng_max_x = maxf(_ng_max_x, p.x)
			_ng_min_z = minf(_ng_min_z, p.z); _ng_max_z = maxf(_ng_max_z, p.z)
	if n == 0:
		return
	# a handful of points per cell: eight times the mean spacing, the rule Centreline uses
	_ng_cell = maxf(total_len / float(n) * 8.0, 1.0)
	_ng_max_ring = int(ceil(maxf(_ng_max_x - _ng_min_x, _ng_max_z - _ng_min_z) / _ng_cell)) + 2
	# Reaching a distance d costs about 4*(d/cell)^2 cell probes and the full scan costs n point
	# tests, so the scan wins beyond the d where those meet. A probe is not a point test, though:
	# measured here, walking to 130 m took 143 us (about 320 probes) while the scan's ~4,500 point
	# tests took 354 us - one probe costs what NG_PROBE_COST point tests do. So
	# d = cell * sqrt(n / (4 * NG_PROBE_COST)), about 200 m on this map.
	_ng_brute = _ng_cell * sqrt(float(n) / (4.0 * NG_PROBE_COST))
	_ng_ring_limit = int(ceil(_ng_brute / _ng_cell))
	_ng_last_d = 0.0
	for ri in range(_routes.size()):
		var rpts2: PackedVector3Array = _routes[ri]["pts"]
		for i in range(rpts2.size()):
			var key := _ng_key(rpts2[i].x, rpts2[i].z)
			if not _ng.has(key):
				_ng[key] = PackedInt32Array()
			_ng[key].append((ri << 20) | i)

func _ng_key(x: float, z: float) -> Vector2i:
	return Vector2i(int(floor((x - _ng_min_x) / _ng_cell)), int(floor((z - _ng_min_z) / _ng_cell)))

func _nearest_scan(cp: Vector3) -> void:
	# the original search: every point of every route, first winner kept
	for ri in range(_routes.size()):
		var rpts: PackedVector3Array = _routes[ri]["pts"]
		for i in range(rpts.size()):
			var d := Vector2(cp.x - rpts[i].x, cp.z - rpts[i].z).length_squared()
			if d < _nb_d:
				_nb_d = d
				_nb_r = ri
				_nb_j = i

func _nearest_route_point(cp: Vector3) -> void:
	## Sets _nb_d (squared distance), _nb_r (route) and _nb_j (point index) to the nearest route
	## point to `cp` - the same three values the full scan produces.
	_nb_d = 1e18
	_nb_r = -1
	_nb_j = 0
	if _ng.is_empty():
		_nearest_scan(cp)
		return
	# FAR FROM EVERY ROUTE THE SCAN IS THE CHEAPER WAY, and two things say "far" without searching:
	# the box round all the routes, and the last answer - the nearest point was _ng_last_d away when
	# asked from _ng_last_p, and it cannot be nearer now than that minus how far the car has moved.
	# Either way the answer is the scan's own, so which path runs changes the cost and nothing else.
	var dx_out: float = maxf(maxf(_ng_min_x - cp.x, cp.x - _ng_max_x), 0.0)
	var dz_out: float = maxf(maxf(_ng_min_z - cp.z, cp.z - _ng_max_z), 0.0)
	var moved: float = Vector2(cp.x - _ng_last_p.x, cp.z - _ng_last_p.z).length()
	if dx_out * dx_out + dz_out * dz_out > _ng_brute * _ng_brute or _ng_last_d - moved > _ng_brute:
		_nearest_scan(cp)
		_ng_last_d = sqrt(_nb_d)
		_ng_last_p = cp
		return
	var ck := _ng_key(cp.x, cp.z)
	var best_key := -1
	var proven := false
	var r := 0
	while r <= mini(_ng_max_ring, _ng_ring_limit):
		for dxi in range(-r, r + 1):
			var stride: int = 1 if (absi(dxi) == r or r == 0) else 2 * r
			var dzi := -r
			while dzi <= r:
				var key := Vector2i(ck.x + dxi, ck.y + dzi)
				dzi += stride
				if not _ng.has(key):
					continue
				for pk: int in _ng[key]:
					var rpts: PackedVector3Array = _routes[pk >> 20]["pts"]
					var q: Vector3 = rpts[pk & 0xFFFFF]
					var d := Vector2(cp.x - q.x, cp.z - q.z).length_squared()
					if d < _nb_d or (d == _nb_d and pk < best_key):
						_nb_d = d
						best_key = pk
		# everything unscanned lies outside the square of cells swept so far
		var lo_x := _ng_min_x + float(ck.x - r) * _ng_cell
		var hi_x := _ng_min_x + float(ck.x + r + 1) * _ng_cell
		var lo_z := _ng_min_z + float(ck.y - r) * _ng_cell
		var hi_z := _ng_min_z + float(ck.y + r + 1) * _ng_cell
		var safe := minf(minf(cp.x - lo_x, hi_x - cp.x), minf(cp.z - lo_z, hi_z - cp.z)) * 0.99
		if best_key >= 0 and safe > 0.0 and _nb_d <= safe * safe:
			proven = true
			break
		r += 1
	if not proven:
		# nothing within the walk's reach was provably the nearest: let the scan answer from scratch
		_nb_d = 1e18
		_nb_r = -1
		_nb_j = 0
		_nearest_scan(cp)
	else:
		_nb_r = best_key >> 20
		_nb_j = best_key & 0xFFFFF
	_ng_last_d = sqrt(_nb_d)
	_ng_last_p = cp

# ---------------------------------------------------------------- build a circuit's route + notes

func _build_route(cl: Centreline, rname: String, cmin: float, sev_scale: float, finish_s := -1.0,
		by_line := false, line := Callable()) -> Dictionary:
	# Take every stride-th centreline sample, which lands on exactly the positions this file used
	# to compute itself - so the corner list is unchanged - while the road's SHAPE is now somebody
	# else's problem. That is the whole re-parameterisation: _detect/_severity/_crest below are
	# untouched, and a point-to-point stage reaches them through the same door.
	var stride: int = maxi(1, cl.sample_count() / samples)
	var count: int = cl.sample_count() / stride
	_rn = count
	_rloop = cl.is_loop()
	var pts := PackedVector3Array(); pts.resize(count)
	var elev := PackedFloat32Array(); elev.resize(count)
	for i in range(count):
		var p: Vector3 = cl.point_index(mini(i * stride, cl.sample_count() - 1))
		pts[i] = p
		elev[i] = p.y
	var arc := PackedFloat32Array(); arc.resize(count)
	var s := 0.0
	for i in range(count):
		arc[i] = s
		if i == count - 1 and not _rloop:
			break                          # an open road ends here; there is no closing segment
		var a := pts[i]
		var b := pts[_idx(i + 1)]
		s += Vector2(b.x - a.x, b.z - a.z).length()
	var hw := PackedFloat32Array()
	if by_line:
		hw.resize(count)
		for i in range(count):
			hw[i] = cl.halfwidth_index(mini(i * stride, cl.sample_count() - 1))
	var kline := PackedFloat32Array()
	if by_line and line.is_valid():
		kline = _line_curvature(pts, arc, line)
	var kg := PackedFloat32Array()         # stages: |curvature| of the path the car takes, filled in by _detect
	if by_line:
		kg.resize(count)
	var corners := _detect(pts, arc, elev, s, cmin, sev_scale, hw, kline, kg)
	if not _rloop:
		# A road book ends by calling the FINISH. On a closed circuit there is nothing to call - you
		# just come round again - but on a point-to-point stage the co-driver telling you the finish
		# is coming is the difference between committing and lifting. It is a call, not a corner:
		# no direction, no severity, so `dir` is 0 and the UI renders it without an arrow.
		#
		# DRIVE VERDICT 2026-08-30: "finish pace notes referring to the end of the road instead of
		# the finish line". This used to sit at arc[count - 1] - the far end of the RUNOFF, which is
		# `finish_runoff_m` (80 m) PAST the finish gate - so the co-driver called the finish long
		# after you had crossed it, and at a lead distance that put the call somewhere in the
		# slowing-down area. The gate is `StageGen.timed_end_s`: the same arc length `time_trial.gd`
		# stops the clock on and `stage_area.gd` builds the FINISH banner at. Caller passes it, so
		# the call, the clock and the banner now all refer to one place on the road.
		var s_end: float = arc[count - 1]
		var s_fin: float = s_end if finish_s < 0.0 else clampf(finish_s, 0.0, s_end)
		corners.append({"a": _index_at_s(arc, s_fin), "b": _index_at_s(arc, s_fin),
			"s0": s_fin, "s1": s_fin,
			"dir": 0, "sev": 0, "mods": [], "link": false, "spoken": false,
			"display": "FINISH", "speech_base": "finish"})
	if by_line:
		corners = _road_book(corners, pts, arc, elev, kg)
	# `loop` and `n` travel WITH the route. They used to live only in the members _rloop/_rn, which
	# are per-build scratch: the last route built wins, and _process then read another road's
	# topology through _idx. See _process for the measured damage that did.
	# `s0s`: every corner's start arc length again, as a packed array in the same order. _process
	# asks "how far ahead is each corner" every frame; reading a packed double is several times
	# cheaper than a Dictionary lookup, and a double holds the Dictionary's value exactly.
	var s0s := PackedFloat64Array(); s0s.resize(corners.size())
	for k in range(corners.size()):
		s0s[k] = float(corners[k]["s0"])
	return {"name": rname, "pts": pts, "arc": arc, "elev": elev, "total": s, "corners": corners,
		"s0s": s0s, "loop": _rloop, "n": count, "book": by_line}

func _index_at_s(arc: PackedFloat32Array, s_target: float) -> int:
	## Nearest sample to an arc length. The gate is a distance along the road, not a sample index,
	## and the two only coincide by luck.
	var best := 0
	var bd := 1e18
	for i in range(arc.size()):
		var d: float = absf(arc[i] - s_target)
		if d < bd:
			bd = d
			best = i
	return best

func _idx(i: int) -> int:
	## Wrap on a closed circuit, CLAMP on an open stage. A point-to-point road has no sample after
	## its last one, and pretending otherwise invents a corner joining the finish to the start.
	if _rloop:
		return ((i % _rn) + _rn) % _rn
	return clampi(i, 0, _rn - 1)

func _heading_at(pts: PackedVector3Array, i: int) -> Vector2:
	var a := pts[i]
	var b := pts[_idx(i + 1)]
	return Vector2(b.x - a.x, b.z - a.z).normalized()

func _seg_len_at(pts: PackedVector3Array, i: int) -> float:
	var a := pts[i]
	var b := pts[_idx(i + 1)]
	return Vector2(b.x - a.x, b.z - a.z).length()

func _detect(pts: PackedVector3Array, arc: PackedFloat32Array, elev: PackedFloat32Array, total: float, cmin: float, sev_scale: float,
		hw := PackedFloat32Array(), kline := PackedFloat32Array(), kg := PackedFloat32Array()) -> Array:
	var kappa := PackedFloat32Array(); kappa.resize(_rn)   # signed curvature rad/m
	var turn := PackedFloat32Array(); turn.resize(_rn)     # signed heading change rad (+ = left)
	for i in range(_rn):
		if not _rloop and i >= _rn - 2:
			break                          # no segment after the last: its zero heading read as a 180 degree turn
		var h0 := _heading_at(pts, i)
		var h1 := _heading_at(pts, _idx(i + 1))
		var cross := h0.y * h1.x - h0.x * h1.y
		var dot := clampf(h0.dot(h1), -1.0, 1.0)
		var dphi := atan2(cross, dot)
		turn[i] = dphi
		kappa[i] = dphi / maxf(_seg_len_at(pts, i), 0.01)
	var by_line := not hw.is_empty()
	if by_line:
		kappa = _curvature_over(turn, arc, curve_window_m, not kline.is_empty())
		for k in range(_rn):
			kg[k] = absf(kappa[k] if kline.is_empty() else kline[k])

	# WITH A DRIVEN LINE a bend is found by its gentle ends and judged on everything it turns. Testing only the
	# metres tighter than `cmin` lost whole bends: 16 of SHAKEDOWN's, 12 to 30 degrees each, had a tight part
	# too short to add up to turn_min, so nothing was called for 1.6 km before the hairpin.
	var known_line := not kline.is_empty()
	var kfind: float = minf(curv_min_stage, cmin) if known_line else cmin
	var raw: Array = []
	var i := 0
	while i < _rn:
		if absf(kappa[i]) >= kfind:
			var j := i
			var sign_i := signf(kappa[i])
			while j + 1 < _rn and absf(kappa[j + 1]) >= kfind and signf(kappa[j + 1]) == sign_i:
				j += 1
			raw.append({"a": i, "b": j})
			i = j + 1
		else:
			i += 1

	var merged: Array = []
	for seg in raw:
		if merged.size() > 0:
			var prev: Dictionary = merged[-1]
			var gap: float = arc[seg["a"]] - arc[prev["b"]]
			var same_dir: bool = signf(turn[seg["a"]]) == signf(turn[prev["b"]])
			if gap < merge_gap and same_dir:
				prev["b"] = seg["b"]
				continue
		merged.append(seg.duplicate())

	var corners: Array = []
	for mi in range(merged.size()):
		var seg: Dictionary = merged[mi]
		var a: int = seg["a"]
		var b: int = seg["b"]
		var a_all := a                    # the whole bend, before the call is moved to where it bites
		var b_all := b
		var total_turn := 0.0
		var peak := 0.0
		for k in range(a, b + 1):
			total_turn += turn[k]
			peak = maxf(peak, absf(kappa[k]))
		if absf(total_turn) < (turn_min_stage if known_line else 0.20):
			continue
		if known_line:
			# the call is timed to where the corner bites, as before, not to where the road first leans over
			var bite: float = minf(cmin, peak * 0.6)
			while a < b and absf(kappa[a]) < bite:
				a += 1
			while b > a and absf(kappa[b]) < bite:
				b -= 1
		var dir := 1 if total_turn > 0.0 else -1
		var rmin := 1.0 / maxf(peak, 1e-4)
		var length: float = arc[b] - arc[a]
		var sev := _severity(rmin * sev_scale)
		if by_line:
			# room to straighten the corner: half the straight on its shorter side
			var before: float = arc[a] - (arc[merged[mi - 1]["b"]] if mi > 0 else 0.0)
			var after: float = (arc[merged[mi + 1]["a"]] if mi + 1 < merged.size() else arc[_rn - 1]) - arc[b]
			var u: float = maxf(hw[(a + b) / 2] - CAR_HALF_W, 0.0) * line_use
			var lr: float = line_radius(rmin, absf(total_turn), u, 0.5 * minf(before, after))
			sev = maxi(_severity(lr), 1)
			if known_line:
				# no estimate needed: the tightest radius of the line the road was built with
				var kl := 0.0
				for k in range(maxi(a - 2, 0), mini(b + 3, _rn)):
					kl = maxf(kl, kline[k] * float(dir))
				lr = 1.0 / maxf(kl, 1e-4)
				sev = maxi(_severity(lr), 1)
			else:
				# the bend was found by its tight metres only: look at its gentle ends as well
				while a_all > 0 and kappa[a_all - 1] * float(dir) >= curv_min_stage:
					a_all -= 1
				while b_all < _rn - 1 and kappa[b_all + 1] * float(dir) >= curv_min_stage:
					b_all += 1
				for k in range(a_all, b_all + 1):
					kg[k] *= rmin / maxf(lr, 0.1)     # no line to read: straighten the bend by what the grade assumes
			if absf(total_turn) >= hairpin_sweep and lr < hairpin_line_r:
				sev = 0                       # turns back on itself, tightly: a hairpin
		var mods: Array = []
		if length > 60.0 and not by_line:
			mods.append("long")
		var third := maxi((b - a) / 3, 1)
		var k_in := 0.0; var k_out := 0.0
		for k in range(a, a + third):
			k_in = maxf(k_in, absf(kappa[k]))
		for k in range(b - third + 1, b + 1):
			k_out = maxf(k_out, absf(kappa[k]))
		if by_line:
			var shape := _bend_shape(kg, arc, a_all, b_all, sev)
			mods.append_array(shape["mods"])
			if shape["entry"] > 0:            # "5 tightens to 3": the call belongs where the 5 begins
				sev = shape["entry"]
				a = shape["a"]
			if length > 60.0:
				mods.append("long")
		elif k_out > k_in * 1.35:
			mods.append("tightens")
		elif k_in > k_out * 1.35:
			mods.append("opens")
		if not by_line and _crest(elev, a, b):     # stages: _road_book finds every crest, in a bend or not
			mods.append("crest")
		corners.append({"a": a, "b": b, "s0": arc[a], "s1": arc[b], "dir": dir, "sev": sev, "mods": mods, "link": false, "spoken": false})

	for ci in range(corners.size()):
		var cur: Dictionary = corners[ci]
		var prev: Dictionary = corners[(ci - 1 + corners.size()) % corners.size()]
		var gap: float = fposmod(cur["s0"] - prev["s1"], total)
		cur["link"] = gap < link_gap
		cur["display"] = _display_text(cur)
		cur["speech_base"] = _speech_base(cur)
	return corners

func _bend_shape(kg: PackedFloat32Array, arc: PackedFloat32Array, a: int, b: int, sev: int) -> Dictionary:
	## Does the bend change on the way round? Its tight part is where the curvature is within 20 % of the
	## peak; what lies before and after it is compared. Every bend eases in and out, so an end only counts
	## when it lasts (`shape_min_m`) and is clearly longer than the other one.
	##   a gentler GRADE first      -> "5 tightens to 3" (the note starts with the 5: that is what you see)
	##   the same grade, but closing -> "closes"
	##   easing into a gentler grade -> "opens to 4", the same grade -> "opens"
	var out := {"mods": [], "entry": 0, "a": a}
	var peak := 0.0
	for k in range(a, b + 1):
		peak = maxf(peak, kg[k])
	var p0 := a
	while p0 < b and kg[p0] < peak * 0.8:
		p0 += 1
	var p1 := b
	while p1 > p0 and kg[p1] < peak * 0.8:
		p1 -= 1
	# an end begins where the car is really turning, a third of the peak, not where the road first leans over
	var e0 := a
	while e0 < p0 and kg[e0] < peak * 0.33:
		e0 += 1
	var e1 := b
	while e1 > p1 and kg[e1] < peak * 0.33:
		e1 -= 1
	var l_in: float = arc[p0] - arc[e0]
	var l_out: float = arc[e1] - arc[p1]
	if sev == 6:
		return out                             # flat out is flat out, whatever it does on the way
	if l_in >= shape_min_m and l_in > l_out * 1.5:
		var g_in := _mean_grade(kg, e0, p0)
		if g_in > maxi(sev, 1):
			out["entry"] = g_in
			out["a"] = e0
			out["mods"].append("tightens to " + ("hairpin" if sev == 0 else str(sev)))
		else:
			out["mods"].append("closes")
	elif l_out >= shape_min_m and l_out > l_in * 1.5:
		var g_out := _mean_grade(kg, p1, e1)
		out["mods"].append("opens to %d" % g_out if g_out > maxi(sev, 1) else "opens")
	return out

func _mean_grade(kg: PackedFloat32Array, a: int, b: int) -> int:
	## Grade of a stretch by its average curvature, weighted by how much it turns: a plain average counts the
	## metres where the bend is only easing in, and reads a 5 as a 6.
	var sum := 0.0
	var sum2 := 0.0
	for k in range(a, b + 1):
		sum += kg[k]
		sum2 += kg[k] * kg[k]
	return maxi(_severity(sum / maxf(sum2, 1e-8)), 1)

# ---------------------------------------------------------------- the road book: crests, braking, link words

func _speed_profile(pts: PackedVector3Array, arc: PackedFloat32Array, kg: PackedFloat32Array) -> Dictionary:
	## How fast the car can be at every metre of the road, the standard two-sweep lap estimate: the grip sets
	## the speed each bend allows, a forward sweep limits what the engine can add, a backward sweep makes sure
	## the brakes can get it off again. `free` is the forward sweep alone - the speed you would arrive with if
	## you did not brake - so the road where v < free is exactly where you are braking.
	## Grip comes from the ground map, so ice or a sealed stretch moves the braking points by itself.
	var acc := PackedFloat32Array(); acc.resize(_rn)       # m/s^2 the tyres give here
	var cap := PackedFloat32Array(); cap.resize(_rn)
	var gm = stage.ground_map if stage != null and "ground_map" in stage else null
	for i in range(_rn):
		var grip: float = float(gm.grip_at(pts[i].x, pts[i].z)) if gm != null else 1.1
		acc[i] = maxf(grip * g_per_grip * 9.81, 0.5)
		cap[i] = sqrt(acc[i] / maxf(kg[i], 1e-4))
	var mass := 1250.0
	var power := 225000.0
	if car != null and "peak_torque" in car:
		mass = float(car.mass)
		power = float(car.peak_torque) * float(car.peak_torque_rpm) * TAU / 60.0
	power *= power_use
	var free := PackedFloat32Array(); free.resize(_rn)
	var v := PackedFloat32Array(); v.resize(_rn)
	# both sweeps feed each other: you leave a bend at the speed the BRAKED car had in it
	free[0] = minf(cap[0], 5.0)
	for i in range(1, _rn):
		var ds: float = arc[i] - arc[i - 1]
		var u: float = maxf(minf(free[i - 1], cap[i - 1]), 3.0)
		free[i] = sqrt(u * u + 2.0 * minf(acc[i], power / (mass * u)) * ds)
	for i in range(_rn - 1, -1, -1):
		v[i] = minf(free[i], cap[i])
		if i < _rn - 1:
			v[i] = minf(v[i], sqrt(v[i + 1] * v[i + 1] + 2.0 * acc[i] * brake_use * (arc[i + 1] - arc[i])))
	return {"v": v, "acc": acc, "cap": cap}

func _brake_zone(v: PackedFloat32Array, cap: PackedFloat32Array, a: int, b: int) -> Dictionary:
	## The braking that ends in the bend a..b: from the slowest point back to where the speed stops rising.
	## `drop` is 0 when the bend is not what you brake FOR (it is driven slowly only because of a later one).
	var lo := a
	for k in range(a, b + 1):
		if v[k] < v[lo]:
			lo = k
	# inside the bend the speed wobbles by a few percent with the survey of the road; before it, the braking is
	# one unbroken fall, and the first metre that is not part of it is where the braking starts
	var top := lo
	for k in range(a, lo):
		if v[k] > v[top]:
			top = k
	var t := a
	while t > 0 and v[t - 1] >= v[t]:
		t -= 1
	if v[t] >= v[top]:
		top = t
	return {"from": top, "top": v[top], "drop": v[top] - v[lo] if v[lo] > cap[lo] * 0.97 else 0.0, "v": v[lo]}

func _find_crests(arc: PackedFloat32Array, elev: PackedFloat32Array, v: PackedFloat32Array, acc: PackedFloat32Array) -> Array:
	## Every place the road curves over, kept when it matters AT THE SPEED THE CAR ARRIVES WITH:
	##   blind - somewhere within the distance it takes to stop, a car (`crest_hides`) could stand unseen, or
	##   light - following the road over it takes `crest_light` of the car's weight off the tyres.
	## A hump with neither is not worth a word; the same hump on a faster road is.
	var kv := PackedFloat32Array(); kv.resize(_rn)         # 1/m, + = curving over, taken 10 m either way
	for i in range(_rn):
		var a := i
		while a > 0 and arc[i] - arc[a] < 10.0:
			a -= 1
		var b := i
		while b < _rn - 1 and arc[b] - arc[i] < 10.0:
			b += 1
		if a == i or b == i:
			continue
		var g_in: float = (elev[i] - elev[a]) / (arc[i] - arc[a])
		var g_out: float = (elev[b] - elev[i]) / (arc[b] - arc[i])
		kv[i] = (g_in - g_out) / ((arc[b] - arc[a]) * 0.5)
	var out: Array = []
	var i := 0
	while i < _rn:
		if kv[i] <= 0.0005:
			i += 1
			continue
		var j := i
		var top := i
		while j + 1 < _rn and kv[j + 1] > 0.0005:
			j += 1
			if kv[j] > kv[top]:
				top = j
		var light: float = v[top] * v[top] * kv[top] / 9.81
		var hides := 0.0
		var k := top
		while k >= 0 and arc[top] - arc[k] < 60.0 and hides < crest_hides and light < crest_light:
			var stop: float = v[k] * react_time + v[k] * v[k] / (2.0 * acc[k] * brake_use)
			hides = maxf(hides, _hidden(arc, elev, k, stop))
			k -= 1
		if hides >= crest_hides or light >= crest_light:
			out.append({"i": top, "light": light})
		i = j + 1
	return out

func _hidden(arc: PackedFloat32Array, elev: PackedFloat32Array, i: int, want: float) -> float:
	## How far below the driver's line of sight the road drops, at worst, in the next `want` metres (0 = all
	## in view). The line of sight is the steepest one so far from the eye down to the road.
	var eye: float = elev[i] + eye_height
	var best := -1e9
	var h := 0.0
	for k in range(i + 1, _rn):
		var d: float = arc[k] - arc[i]
		if d >= want:
			break
		best = maxf(best, (elev[k] - eye) / maxf(d, 0.1))
		h = maxf(h, eye + best * d - elev[k])
	return h

func _road_book(corners: Array, pts: PackedVector3Array, arc: PackedFloat32Array, elev: PackedFloat32Array,
		kg: PackedFloat32Array) -> Array:
	## Turns the list of bends into a road book: crests get their place, and every note knows how it follows
	## from the one before.
	##   into       the next bend starts within about a second, with no braking to speak of
	##   slowing    you have to be on the brakes before you are clear of THIS note
	##   immediate  ...and this is the bend you were braking for, less than `brake_room` further on
	##   brake      a straight, then a bend that takes a lot of speed off
	var prof := _speed_profile(pts, arc, kg)
	var v: PackedFloat32Array = prof["v"]
	var notes: Array = corners.duplicate()
	for cr in _find_crests(arc, elev, v, prof["acc"]):
		var ci: int = cr["i"]
		var s: float = arc[ci]
		var word := "jump" if float(cr["light"]) >= 1.0 else "crest"
		var inside := false
		for c in corners:
			if int(c["dir"]) != 0 and s >= float(c["s0"]) and s <= float(c["s1"]):
				if not c["mods"].has("over " + word):
					c["mods"].append("over " + word)
				inside = true
		if not inside:
			notes.append({"a": ci, "b": ci, "s0": s, "s1": s, "dir": 0, "sev": 0, "mods": [], "link": false,
				"spoken": false, "word": word})
	notes.sort_custom(func(x, y): return float(x["s0"]) < float(y["s0"]))
	for c in notes:
		c["v"] = v[int(c["a"])]
		c["free"] = 1e9                     # the speed this bend by itself allows
		for k in range(int(c["a"]), int(c["b"]) + 1):
			c["free"] = minf(c["free"], prof["cap"][k])
		c["acc"] = float(prof["acc"][int(c["a"])]) * brake_use
		c["brake"] = false
		c["stop"] = false                   # a bend with a braking word, whichever word it is
		c["slowing"] = false
		c["join"] = ""
	for ni in range(notes.size()):
		var c: Dictionary = notes[ni]
		var prev: Dictionary = notes[ni - 1] if ni > 0 else {"s1": -brake_room, "v": 0.0}     # a clear road before the first
		var gap: float = maxf(float(c["s0"]) - float(prev["s1"]), 0.0)
		var braking := false
		var clear_from := -brake_room         # braking room counts from the last BEND: a crest does not shorten a straight
		var room: float = float(c["s0"]) + brake_room
		if int(c["dir"]) != 0:
			var z := _brake_zone(v, prof["cap"], c["a"], c["b"])
			c["v"] = z["v"]
			c["v_top"] = z["top"]
			var last := _bend_before(notes, ni)
			if not last.is_empty():
				clear_from = float(last["s1"])
				room = maxf(float(c["s0"]) - clear_from, 0.0)
			var step: float = 1e9 if last.is_empty() or room >= brake_room else float(last["free"]) - float(z["v"])
			if float(z["drop"]) * 3.6 >= brake_call_kmh and step * 3.6 >= brake_step_kmh:
				braking = true
				c["stop"] = true
				var s_from: float = arc[int(z["from"])]
				if s_from >= clear_from and room >= brake_room:
					c["brake"] = true
				else:
					# the word goes on the last note begun before the braking starts, which can be two back
					var at := maxi(ni - 1, 0)
					while at > 0 and float(notes[at]["s0"]) > s_from:
						at -= 1
					# ...unless a straight follows that note: then you brake on it, for the first bend of the two
					if at < ni - 1 and int(notes[at + 1]["dir"]) != 0 and s_from >= float(notes[at]["s1"]) \
							and float(notes[at + 1]["s0"]) - float(notes[at]["s1"]) >= brake_room:
						at += 1
						notes[at]["brake"] = true
					notes[at]["slowing"] = true
		if braking and room < brake_room:
			c["join"] = "immediate"
		elif String(c.get("word", "")) != "" or c.get("speech_base", "") == "finish":
			c["join"] = ""                      # "into crest" is not something a co-driver says
		elif gap < maxf(float(prev["v"]), 5.0) * link_time:
			c["join"] = "into"
		c["link"] = c["join"] != ""
	for ci2 in range(notes.size()):
		var c: Dictionary = notes[ci2]
		if c.has("word"):
			c["display"] = String(c["word"]).to_upper()
			c["speech_base"] = String(c["word"])
		elif int(c["dir"]) != 0:
			c["display"] = _display_text(c)
			c["speech_base"] = _speech_base(c)
		if c["slowing"]:
			c["display"] += " slowing"
			c["speech_base"] += ", slowing"
		if c["brake"]:
			c["display"] = "BRAKE  " + c["display"]
			c["speech_base"] = "brake, " + c["speech_base"]
		var gap_in: float = float(c["s0"]) - (float(notes[ci2 - 1]["s1"]) if ci2 > 0 else 0.0)
		c["dur"] = _spoken_time(String(c["join"]) + (" 60 " if not c["link"] and gap_in >= say_dist_min else " ") + String(c["speech_base"]))
	for ni in range(notes.size() - 1):
		var c2: Dictionary = notes[ni + 1]
		var gap2: float = float(c2["s0"]) - float(notes[ni]["s1"])
		if gap2 < 100.0:
			notes[ni]["after"] = (String(c2["join"]) if c2["link"] else "%d m" % int(round(gap2 / 10.0) * 10.0)) \
				+ "  " + String(c2["display"])
	return notes

func _bend_before(notes: Array, ni: int) -> Dictionary:
	for k in range(ni - 1, -1, -1):
		if int(notes[k]["dir"]) != 0:
			return notes[k]
	return {}

func _curvature_over(turn: PackedFloat32Array, arc: PackedFloat32Array, window: float,
		by_length := false) -> PackedFloat32Array:
	## Curvature as heading change over `window` metres of road, not between two neighbouring samples.
	## A surveyed road has kinks a car never feels; at ~1.5 m spacing a 6 degree kink reads as a 15 m
	## radius. Over about three car lengths it reads as what it is.
	## `by_length` divides by the road the sum really covers. Points 3 m apart put 3 or 4 steps in a 12 m window,
	## so dividing by the window reads a 40 m corner as up to 52 m - part of why notes came out a grade fast.
	var out := PackedFloat32Array(); out.resize(_rn)
	var lo := 0
	var hi := 0
	var acc := 0.0                         # sum of turn[lo..hi-1]
	for i in range(_rn):
		while hi < _rn and arc[hi] <= arc[i] + window * 0.5:
			acc += turn[hi]
			hi += 1
		while lo < hi and arc[lo] < arc[i] - window * 0.5:
			acc -= turn[lo]
			lo += 1
		var span: float = arc[mini(hi, _rn - 1)] - arc[lo] if by_length else window
		out[i] = acc / maxf(span, 0.01)
	return out

func _line_curvature(pts: PackedVector3Array, arc: PackedFloat32Array, line: Callable) -> PackedFloat32Array:
	## Curvature of the DRIVEN LINE (StageGen.driven_line_at: outside, inside, outside, within the road's
	## width), over the same window as the road's own and with the same sign.
	var q := PackedVector3Array(); q.resize(_rn)
	for i in range(_rn):
		var h := (_heading_at(pts, maxi(i - 1, 0)) + _heading_at(pts, mini(i, _rn - 2))).normalized()
		var off: float = line.call(arc[i])
		q[i] = pts[i] + Vector3(h.y, 0.0, -h.x) * off
	var turn := PackedFloat32Array(); turn.resize(_rn)
	for i in range(_rn - 2):
		var h0 := _heading_at(q, i)
		var h1 := _heading_at(q, i + 1)
		turn[i] = atan2(h0.y * h1.x - h0.x * h1.y, clampf(h0.dot(h1), -1.0, 1.0))
	return _curvature_over(turn, arc, curve_window_m, true)

static func line_radius(r: float, sweep: float, u: float, room: float) -> float:
	## The radius the CAR drives, which is what a co-driver grades, against the radius the ROAD has.
	## Entering wide, clipping the inside and running wide again, with `u` metres of usable road each
	## side of the centre, the largest arc tangent to both sides of a corner of radius r and sweep q is
	##     R = r + u * cot^2(q / 4)
	## (from r(sec(q/2) - 1) + u(1 + sec(q/2)) = R(sec(q/2) - 1)). A 180 degree hairpin gains only u;
	## a 30 degree kink nearly straightens out. That is why a real 15 m kink is a "4" and a 15 m
	## hairpin is not. The bigger arc starts earlier, by (R - r - u) tan(q/2), and that has to fit in
	## the `room` there is before the neighbouring corner.
	var q: float = clampf(sweep, 0.05, PI - 0.01)
	var gain: float = u / pow(tan(q * 0.25), 2.0)
	return r + minf(gain, u + maxf(room, 0.0) / tan(q * 0.5))

func _severity(radius: float) -> int:
	if radius < 12.0: return 0          # 0 = hairpin
	if radius < 22.0: return 1
	if radius < 35.0: return 2
	if radius < 55.0: return 3
	if radius < 85.0: return 4
	if radius < 130.0: return 5
	return 6

func _crest(elev: PackedFloat32Array, a: int, b: int) -> bool:
	var lo := _idx(a - 6)
	var n := (b - a) + 12
	var maxh := -1e9
	var maxpos := -1
	var k := lo
	for s in range(n):
		if elev[k] > maxh:
			maxh = elev[k]
			maxpos = s
		k = _idx(k + 1)
	var h_start: float = elev[lo]
	var h_end: float = elev[_idx(lo + n - 1)]
	var interior := maxpos > 1 and maxpos < n - 2
	return interior and (maxh - h_start) > crest_prom and (maxh - h_end) > crest_prom

# ---------------------------------------------------------------- note text

func _dir_word(d: int, caps: bool) -> String:
	if d > 0:
		return "LEFT" if caps else "left"
	return "RIGHT" if caps else "right"

func _sev_word(sev: int, caps: bool) -> String:
	if sev == 0:
		return "HAIRPIN" if caps else "hairpin"
	return str(sev) if caps else _NUMW[sev]

func _display_text(c: Dictionary) -> String:
	var t := _dir_word(c["dir"], true) + " " + _sev_word(c["sev"], true)
	for m in c["mods"]:
		t += " " + m
	return t

func _speech_base(c: Dictionary) -> String:
	var t := _dir_word(c["dir"], false) + " " + _sev_word(c["sev"], false)
	for m in c["mods"]:
		t += (" " if str(m).begins_with("tightens to") else ", ") + str(m)
	return t

func _round_dist(m: float) -> String:
	var step := 50.0 if m > 150.0 else (25.0 if m > 60.0 else 10.0)
	return str(int(round(m / step) * step))

func _dump() -> void:
	for route in _routes:
		var corners: Array = route["corners"]
		print("[PACE] %-8s loop=%.0f m  corners=%d  tts=%s" % [route["name"], route["total"], corners.size(), str(_tts)])
		for ci in range(corners.size()):
			var c: Dictionary = corners[ci]
			print("   %-26s (sev %d)" % [c["display"], c["sev"]])

# ---------------------------------------------------------------- runtime playback

func _process(delta: float) -> void:
	_hold = maxf(0.0, _hold - delta)
	if car == null or _routes.is_empty():
		return
	var cp: Vector3 = car.global_position

	# pick the circuit you're actually on: nearest centreline sample across all routes
	_nearest_route_point(cp)
	var best_d := _nb_d
	var best_r := _nb_r
	var best_j := _nb_j
	if best_r < 0:
		return
	if best_r != _active:                 # switched circuits -> re-arm its notes
		_active = best_r
		for c in _routes[best_r]["corners"]:
			c["spoken"] = false

	var on_route := sqrt(best_d) < on_route_dist
	var route: Dictionary = _routes[best_r]
	# Adopt THIS route's topology before anything calls _idx (via _heading_at below). _rn/_rloop are
	# written per route while building, so without this they hold whichever route was built LAST -
	# the open SHAKEDOWN stage, whose sample count is far short of a circuit's 1440. _idx then
	# CLAMPED every index past its end, so _heading_at read a heading between two unrelated points.
	# MEASURED before this line existed: 434/1440 samples of both the RALLY LOOP and the ASPHALT
	# RING (30.1%) got a wrong heading, worst case 180 deg, and all 434 drove `fwd` below the 0.25
	# gate - i.e. the co-driver went SILENT over 30% of both legacy circuits. It appeared the moment
	# D3 added a third route and nothing on the old map had changed.
	_rn = int(route["n"])
	_rloop = bool(route["loop"])
	var pts: PackedVector3Array = route["pts"]
	var arc: PackedFloat32Array = route["arc"]
	var total: float = route["total"]
	var corners: Array = route["corners"]
	if corners.is_empty():
		_update_ui({}, 0.0, false)
		return

	var jn := best_j
	var vel: Vector3 = car.linear_velocity
	var vflat := Vector2(vel.x, vel.z)
	var speed := vflat.length()
	var fwd := 0.0
	if speed > 0.5:
		fwd = vflat.normalized().dot(_heading_at(pts, jn))
	var s_car: float = arc[jn]

	# One pass over the corners does both jobs that used to take two: re-arm the ones clearly
	# passed, and find the nearest one ahead. Same distances, same order, so the same answers.
	var s0s: PackedFloat64Array = route["s0s"]
	var rearm: float = total * 0.6
	var nxt_k := -1
	var nxt_rem := 1e18
	for k in range(s0s.size()):
		if not _rloop and s0s[k] < s_car - 1.0:   # an open road does not come round again
			corners[k]["spoken"] = false
			continue
		var rem: float = fposmod(s0s[k] - s_car, total)
		if rem > rearm:                   # re-arm corners we've clearly passed
			corners[k]["spoken"] = false
		if rem < nxt_rem:
			nxt_rem = rem
			nxt_k = k
	var nxt: Dictionary = {}
	if nxt_k >= 0:
		nxt = corners[nxt_k]

	_t += delta
	var driving := on_route and fwd > 0.25 and speed > 2.5
	if bool(route["book"]):
		if driving and nxt_k >= 0:
			_call_from_book(corners, nxt_k, s_car, speed)
	elif not nxt.is_empty() and driving:
		var lead := lead_base + speed * lead_time
		if nxt_rem <= lead and not nxt["spoken"]:
			nxt["spoken"] = true
			_hold = 3.0
			var speech: String = nxt["speech_base"]
			if nxt["link"]:
				speech = "into " + speech
			elif nxt_rem >= 25.0:
				speech = _round_dist(nxt_rem) + ", " + speech
			_say(speech)

	_update_ui(nxt, nxt_rem, driving)

var _t := 0.0                           # s, this node's own clock
var _speak_until := 0.0                 # when the call being read should be finished

func _spoken_time(text: String) -> float:
	## Seconds the voice needs. From a frame log: a three-word note takes 0.99 s at rate 1.18.
	var words := 0.0
	for w in text.split(" ", false):
		var n := w.to_int()
		words += 1.0 if n < 20 or (n < 100 and n % 10 == 0) else (2.0 if n <= 100 else 4.0)
	return words * 0.33 * 1.18 / maxf(speech_rate, 0.1)

func _call_from_book(notes: Array, k0: int, s_car: float, speed: float) -> void:
	## Reads the first unread note ahead. It is due at the usual lead, or EARLIER when the notes behind it need
	## the time: read back to back from now, every one of the next few has to be over before its bend begins,
	## or, for a bend you brake for, before the braking point at the speed you are doing NOW.
	## From "slowing" up to the bend it is for is one sentence: hearing "slowing" without the hairpin is no
	## help, and hearing the hairpin after the six is too late to brake for it.
	var k := k0
	while k < notes.size() and notes[k]["spoken"]:
		k += 1
	if k >= notes.size():
		return
	var rem: float = float(notes[k]["s0"]) - s_car
	if rem > 500.0:
		return
	var due := rem <= lead_base + speed * lead_time
	var last := k                          # the end of this sentence
	var open: bool = notes[k]["slowing"]
	var talk := 0.0
	for i in range(k, mini(k + 6, notes.size())):
		var c: Dictionary = notes[i]
		if open and i > last:
			last = i
			# braking bend after braking bend would never end: after three notes the next sentence takes over
			open = not c["stop"] or (c["slowing"] and i - k < 2)
		talk += float(c["dur"])
		var need: float = speed * (talk + 0.2)
		if c["stop"] or c["brake"]:
			# you may still be accelerating towards it: allow for the speed the road lets you reach, within reason
			var vt: float = c["v"]
			var vb: float = maxf(speed, minf(float(c["v_top"]), speed * 1.25))
			need = 0.5 * (speed + vb) * (talk + react_time) + maxf(vb * vb - vt * vt, 0.0) / (2.0 * float(c["acc"]))
		if float(c["s0"]) - s_car <= need:
			due = true
	# let the co-driver finish the sentence, unless this one cannot wait
	if not due or (_t < _speak_until and rem > speed * 1.0):
		return
	var speech := ""
	for i in range(k, last + 1):
		var c: Dictionary = notes[i]
		c["spoken"] = true
		if i > k:
			speech += ", "
		var from: float = float(notes[i - 1]["s1"]) if i > 0 else 0.0
		if c["link"]:
			speech += String(c["join"]) + " "
		elif float(c["s0"]) - from >= say_dist_min:
			# road left to it: from the car, or from the end of the note before when that is still to come
			var left: float = float(c["s0"]) - maxf(from, s_car)
			if left >= 25.0:
				speech += _round_dist(left) + ", "
		speech += String(c["speech_base"])
	_hold = 3.0
	_speak_until = _t + _spoken_time(speech)
	_say(speech)

# ---------------------------------------------------------------- TTS + UI

func _init_tts() -> void:
	var voices := DisplayServer.tts_get_voices_for_language("en")
	if voices.size() > 0:
		_voice = voices[0]
		_tts = true

func _say(text: String) -> void:
	if debug_print:
		print("[PACE] t=%.2f say: %s" % [_t, text])
	if _tts:
		DisplayServer.tts_speak(text, _voice, 60, 1.0, speech_rate, 0, true)   # interrupt any prior call

var _box: VBoxContainer
## Where the notes sit, as a fraction of the screen height from the top (0 = top, 1 = bottom).
## Set from the HUD menu ([H]) and saved there. 0.85 is about where they always were.
var note_height := 0.85

func set_note_height(f: float) -> void:
	note_height = clampf(f, 0.05, 0.95)
	if _box != null:
		_box.anchor_top = note_height
		_box.anchor_bottom = note_height
		_box.offset_top = -40
		_box.offset_bottom = 40

func _build_ui() -> void:
	var box := VBoxContainer.new()
	box.anchor_left = 0.5; box.anchor_right = 0.5
	box.offset_left = -260; box.offset_right = 260
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH     # a long note stays centred
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(box)
	_box = box
	set_note_height(note_height)

	_cur_label = Label.new()
	_cur_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cur_label.add_theme_font_size_override("font_size", 40)
	_cur_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_cur_label.add_theme_constant_override("outline_size", 8)
	box.add_child(_cur_label)

	_next_label = Label.new()
	_next_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_next_label.add_theme_font_size_override("font_size", 20)
	_next_label.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85))
	_next_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_next_label.add_theme_constant_override("outline_size", 6)
	box.add_child(_next_label)

func _update_ui(nxt: Dictionary, rem: float, driving: bool) -> void:
	# A corner far down the road is not the next instruction: the screen used to say "HAIRPIN 1500 m"
	if nxt.is_empty() or not driving or rem > show_ahead:
		_cur_label.text = ""
		_next_label.text = ""
		return
	var d: int = int(nxt["dir"])
	var col := Color(0.55, 0.8, 1.0) if d > 0 else Color(1.0, 0.7, 0.45)   # blue=left, orange=right
	if d == 0:
		col = Color(0.85, 1.0, 0.6)                                        # a call, not a corner
	var arrow := "◄  " if d > 0 else "  ►"
	# only when it CHANGES: a theme override re-notifies the label and re-shapes its text even when
	# the colour is the one it already has, and this runs every frame
	var shown: Color = col if _hold > 0.0 else col.darkened(0.15)
	if shown != _cur_col:
		_cur_col = shown
		_cur_label.add_theme_color_override("font_color", shown)
	if d == 0:
		_cur_label.text = String(nxt["display"])
	else:
		_cur_label.text = (arrow if d > 0 else "") + String(nxt["display"]) + ("" if d > 0 else arrow)
	_next_label.text = "%d m" % int(round(rem))
	if nxt.has("after"):
		_next_label.text += "    then  " + String(nxt["after"])
