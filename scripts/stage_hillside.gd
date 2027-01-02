extends RefCounted
## A road cut into a hillside: GREECE SHAKEDOWN's ground beside the road, and the wall of trees along it.
## Only stages with StageDef.hillside use this; SHAKEDOWN never makes one.
##
## Two jobs, both pure functions of the stage's seed:
##   1. THE CROSS-SECTION. A mountain road is a bench: cut out of the slope on its uphill side, falling away on
##      the other. Uphill is a ditch, a steep earth bank and the hill rising on to a crest; downhill is a lip of
##      loose gravel, a grass shelf and then the valley. Which side is which comes from the landform (plan_sides).
##   2. THE WALL. Trees stand close to the gravel with a hedge behind them, so that the eye stops a few metres
##      off the road (sagi, 2027-01-01: "crowding the trees much closer to the road would help reduce the amount
##      of background visible thus rendering less object at all times"). What the wall hides is then not built at
##      all: longest_sight() measures how far along the road one can really see, and StageChunks loads that much.
##
## `lateral` and `side` have the sign of Centreline.nearest_point's lateral throughout.

const SIDE_STEP := 5.0                   ## m between stored values along the road
const REACH := 72.0                      ## m from the centreline that is shaped; past it the plain landform
const BEHIND_M := 10.0                   ## how far below the landform the ground is at REACH, behind the hill...
const DOWN_M := 16.0                     ## ...and down in the valley
const DITCH_AT := 1.1                    ## m outside the gravel: middle of the ditch
const CUT_FROM := 1.7                    ## ...foot and crest of the cut bank
const CUT_TO := 4.1
const CREST := 14.0                      ## ...top of the hill, behind the last trees. The ground goes down again past it, so
                                         ## that from across the valley its end is behind the crest and not in the sky
const APRON_SIGHT := 18.0
const APRON_MAX := 2.2
const ARCH_SHARE := 0.85                 ## of the stage has oaks reaching over the road...
const ARCH_EVERY := 14.0                 ## ...a pair every so many metres, one from each side
const SHELF := 3.2                       ## ...where the downhill side starts to fall

## tiles of assets/stage/greece.png, and each card's [width, height] in metres
enum {GRASS, GOLD, HEDGE, OAK, SCRUB, BUSH, BIRCH, PINE}
const CARDS := [Vector2(1.9, 0.72), Vector2(1.9, 0.95), Vector2(3.6, 3.0), Vector2(5.2, 7.5), Vector2(1.9, 1.1),
		Vector2(2.3, 2.3), Vector2(5.6, 8.5), Vector2(4.6, 8.0)]

var def: StageDef
var gen: StageGen
var _up := PackedFloat32Array()          ## -1..1 every SIDE_STEP: +1 = the bank is on the positive-lateral side
var _rough := FastNoiseLite.new()
var _views := FastNoiseLite.new()
var _grove_from := INF                   ## see in_grove()

func _init(d: StageDef, g: StageGen) -> void:
	def = d
	gen = g
	_rough.seed = d.seed + 31
	_rough.frequency = 0.09
	_rough.fractal_octaves = 3
	_views.seed = d.seed + 57
	_views.frequency = 1.0 / 130.0
	_plan_sides()

# ---------------------------------------------------------------- which side is the hill

func _plan_sides() -> void:
	## The bank goes where the ground is higher: the landform's cross slope 30 m either side of the road, averaged
	## over about 200 m of it. It changes sides only when the slope has clearly turned and at least 250 m after the
	## last change, over 60 m in which both sides are level. Flat at both ends, where the tunnel pads meet the ground.
	var cl := gen.centreline
	var n: int = int(cl.length() / SIDE_STEP) + 2
	var tilt := PackedFloat32Array()
	for i in range(n):
		var p: Dictionary = cl.point_at(minf(float(i) * SIDE_STEP, cl.length()))
		var pos: Vector3 = p["pos"]
		var hd: Vector2 = p["heading"]
		tilt.append(def.elevation_at(pos.x + hd.y * 30.0, pos.z - hd.x * 30.0) - def.elevation_at(pos.x - hd.y * 30.0, pos.z + hd.x * 30.0))
	var sign_at := PackedFloat32Array()
	var now := 0.0
	var since := 1e9
	for i in range(n):
		var sum := 0.0
		for j in range(-20, 21):
			sum += tilt[clampi(i + j, 0, n - 1)]
		sum /= 41.0
		since += SIDE_STEP
		if now == 0.0 or (sum * now < -1.0 and since > 250.0):
			now = 1.0 if sum > 0.0 else -1.0
			since = 0.0
		sign_at.append(now)
	_up.resize(n)
	for i in range(n):
		var sum := 0.0
		for j in range(-6, 7):
			sum += sign_at[clampi(i + j, 0, n - 1)]
		var to_end: float = minf(float(i) * SIDE_STEP, cl.length() - float(i) * SIDE_STEP)
		_up[i] = sum / 13.0 * smoothstep(40.0, 130.0, to_end)

func up_at(s: float) -> float:
	var f: float = clampf(s / SIDE_STEP, 0.0, float(_up.size() - 1))
	var i: int = mini(int(f), _up.size() - 2)
	return lerpf(_up[i], _up[i + 1], f - float(i))

func bank_side(s: float) -> float:
	return 1.0 if up_at(s) >= 0.0 else -1.0

func apron_at(s: float, side: float) -> float:
	## Extra gravel on the INSIDE of a tight bend, metres (sagi, 2027-01-01: "a bit more leeway on the apex of turns
	## that are tight 3-1"). A bank on the inside of a bend hides the road; to see `APRON_SIGHT` metres of it from the
	## middle of the lane the edge has to stand back S^2 / 8R, which is how roads are cut, and then cars use the room.
	var k: float = gen.bank_curvature_at(s)
	if side * k >= 0.0:
		return 0.0                            # the outside (see StageArea.sample_at)
	return minf(maxf(APRON_SIGHT * APRON_SIGHT * absf(k) / 8.0 - 0.35, 0.0), APRON_MAX)

func height(x: float, z: float, lateral: float, half: float, s: float, road_y: float, base: float) -> float:
	## The ground at `lateral` metres from the road's middle. `road_y` already carries the camber.
	var d: float = absf(lateral) - half
	if d <= 0.0:
		return road_y
	var up: float = up_at(s) * signf(lateral)
	var hill: float = maxf(up, 0.0)
	var fall: float = maxf(-up, 0.0)
	var n: float = _rough.get_noise_2d(x, z)
	var h := 0.0
	if hill > 0.0:
		var dd: float = (d - DITCH_AT) / 0.75
		h += hill * (-0.5 * exp(-dd * dd) + (3.1 + 1.4 * n) * smoothstep(CUT_FROM, CUT_TO, d + n * 0.8) \
				+ 0.36 * clampf(d - CUT_TO, 0.0, CREST - CUT_TO) - 0.7 * maxf(d - CREST, 0.0))
	if fall > 0.0:
		var lip: float = (d - 0.7) / 0.5
		h += fall * (0.13 * exp(-lip * lip) - 0.58 * maxf(d - SHELF - n, 0.0) * smoothstep(SHELF - 0.6, SHELF + 2.0, d))
	h += 0.3 * n * smoothstep(1.5, 5.0, d)
	h *= smoothstep(0.0, 0.7, d)            # both shapes start from the gravel's own height, without a step at its edge
	return lerpf(road_y + h, base - BEHIND_M * hill - DOWN_M * fall, smoothstep(26.0, 60.0, d))

# ---------------------------------------------------------------- the wall

func view_at(s: float) -> float:
	## 0 = closed wall, 1 = a gap on the valley side with only low scrub in it. Few and short: a view is worth more
	## when it is rare, and each one shows far ground that has to be drawn.
	return smoothstep(0.34, 0.42, _views.get_noise_1d(s)) * smoothstep(0.7, 1.0, absf(up_at(s)))

func plan_wall(s_from: float, s_to: float) -> Array:
	## Every tree and hedge plant as [x, z, tile, width, height, yaw, shade, lateral, rank], in rows along the road.
	## `tile` -1 is a modelled spruce (StageForest's mesh); the rest are cards. Heights are asked for later, chunk by chunk.
	var out: Array = []
	# [spacing, nearest and farthest from the gravel on the bank side, the same on the valley side]
	var rows := [[3.6, 4.2, 5.3, 1.9, 2.9], [2.1, 5.4, 6.2, 3.7, 4.5], [3.4, 7.4, 10.5, 5.6, 8.0]]
	for r in range(rows.size()):
		var row: Array = rows[r]
		for side in [-1.0, 1.0]:
			var i: int = int(s_from / float(row[0]))
			while float(i) * float(row[0]) < s_to:
				i += 1
				var h: int = StageForest._hash(i, r * 2 + int(side > 0.0), def.seed)
				var s: float = (float(i) + (StageForest._u(h) - 0.5) * 0.7) * float(row[0])
				if s < s_from or s > s_to:
					continue
				var up: float = up_at(s) * side
				var gap: float = view_at(s) if up < 0.0 else 0.0
				var k: float = _more(h, 3)
				var v: float = _more(h, 4)
				var tile := HEDGE
				var size := 1.0
				if r == 0:
					# no spruces here: a few metres from the car their flat boughs fill the screen
					tile = BIRCH if k < 0.38 else (OAK if k < 0.72 else PINE)
					size = lerpf(0.8, 1.15, v)
				elif r == 1:
					tile = HEDGE if k < 0.86 else OAK
					size = lerpf(0.85, 1.2, v) if tile == HEDGE else lerpf(0.55, 0.75, v)
				else:
					tile = -1 if k < 0.6 else (PINE if k < 0.85 else OAK)
					size = lerpf(0.85, 1.3, v)
				# under the oaks' roof nobody sees what stands in the last row
				if r == 2 and in_grove(s - 25.0) and in_grove(s) and in_grove(s + 25.0) and gap < 0.1:
					continue
				if gap > 0.5:
					if r != 1 or k > 0.7:
						continue
					tile = SCRUB
					size = lerpf(0.6, 1.0, v)
				var dist: float = lerpf(row[1] if up > 0.0 else row[3], row[2] if up > 0.0 else row[4], _more(h, 5))
				var c: Vector2 = Vector2(0.0, lerpf(10.0, 17.0, v)) if tile < 0 else CARDS[tile] * size
				if tile < 0:
					c.x = c.y * lerpf(0.72, 0.95, _more(h, 6))          # narrower than SHAKEDOWN's spruces: they stand closer
				var p: Dictionary = gen.centreline.point_at(s)
				var pos: Vector3 = p["pos"]
				var hd: Vector2 = p["heading"]
				var lat: float = side * (float(p["width"]) * 0.5 + apron_at(s, side) + dist)
				# a hedge plant shows its broad side to the road, give or take. The other cards stand about 45 degrees to
				# it: end-on to the driver, one of a tree's two pictures is a dark upright line. A spruce stands any way round.
				var yaw: float = _more(h, 7) * TAU
				if tile >= 0:
					yaw = atan2(-hd.y, hd.x) + (_more(h, 7) - 0.5) * 0.8 + (0.0 if tile == HEDGE else PI * 0.25)
				out.append([pos.x + hd.y * lat, pos.z - hd.x * lat, tile, c.x, c.y, yaw, _more(h, 8), lat, r])
	return out

func in_grove(s: float) -> bool:
	## Do the oaks close over the road here? The ARCH_SHARE of the stage where a slow noise is highest.
	if _grove_from == INF:
		var level := PackedFloat32Array()
		for q in range(140, int(gen.centreline.length()) - 140, 20):
			level.append(_views.get_noise_1d(float(q) * 0.55 + 7000.0))
		level.sort()
		_grove_from = level[int(float(level.size() - 1) * (1.0 - ARCH_SHARE))]
	return _views.get_noise_1d(s * 0.55 + 7000.0) >= _grove_from

func plan_arches(s_from: float, s_to: float) -> Array:
	## The oaks that make a tunnel of leaves here and there (sagi, 2027-01-01: "overarching oaks that cover 1/3 to 1/2 of the
	## way between the top like a subtle tunnel", then 2027-01-02: lower, "but also make way for the sky to show - the main thing they should
	## block is the trees and banks which are further then 100-200m"). In groves over ARCH_SHARE of the stage, in pairs that meet over
	## the road. Each is a thin band of leaves, 3.5 to 5.7 m up: the arches 15 to 60 m ahead lie one behind the other just above the
	## road's far end, and the sky is open above the nearest. Closer together they close into a roof again: [x, z, yaw, road height, size, shade].
	var out: Array = []
	var every := ARCH_EVERY
	for i in range(2 * int(s_from / every) + 2, 2 * int(s_to / every)):
		var h: int = StageForest._hash(i, 11, def.seed)
		var s: float = (float(i >> 1) + (StageForest._u(StageForest._hash(i >> 1, 12, def.seed)) - 0.5) * 0.4 + (StageForest._u(h) - 0.5) * 0.12) * every
		if not in_grove(s):
			continue
		var side: float = 1.0 if i % 2 == 0 else -1.0
		var p: Dictionary = gen.centreline.point_at(s)
		var up: float = up_at(s) * side
		if float(p["width"]) > 7.0 or (up < 0.0 and view_at(s) > 0.3):
			continue
		var pos: Vector3 = p["pos"]
		var hd: Vector2 = p["heading"]
		var lat: float = side * (float(p["width"]) * 0.5 + apron_at(s, side) + (4.6 if up > 0.3 else 2.5) + _more(h, 2) * 0.5)
		# +X of the tree points back at the road
		var to_road := Vector3(-hd.y * side, 0.0, hd.x * side)
		out.append([pos.x + hd.y * lat, pos.z - hd.x * lat, atan2(-to_road.z, to_road.x) + (_more(h, 3) - 0.5) * 0.5, pos.y,
				lerpf(0.94, 1.12, _more(h, 4)) * (1.12 if up > 0.3 else 1.0), _more(h, 5)])
	return out

static func _more(h: int, k: int) -> float:
	return StageForest._u(StageForest._hash(h, k, 0x2f0b4c47))

func seen_from_road(s: float) -> float:
	## How far from the road's middle there has to be ground: under the last row of trees, and further in a view gap.
	return 17.0 + 25.0 * view_at(s)

func longest_sight() -> float:
	## How far along the road the driver can see at most, metres: from each place, the directions that still pass
	## between the two walls, narrowed cross-section by cross-section until none is left. In a view gap the wall
	## on that side is taken 30 m further out.
	var cl := gen.centreline
	var step := 6.0
	var n: int = int(cl.length() / step)
	var lo := PackedVector2Array()
	var hi := PackedVector2Array()
	for i in range(n):
		var s: float = float(i) * step
		var p: Dictionary = cl.point_at(s)
		var at := Vector2((p["pos"] as Vector3).x, (p["pos"] as Vector3).z)
		var hd: Vector2 = p["heading"]
		var out := Vector2(hd.y, -hd.x)                                # toward positive lateral
		var half: float = float(p["width"]) * 0.5
		var open: float = 30.0 * view_at(s)
		var up: float = up_at(s)
		hi.append(at + out * (half + (CUT_TO if up > 0.0 else 3.2 + open)))
		lo.append(at - out * (half + (CUT_TO if up < 0.0 else 3.2 + open)))
	var best := 0.0
	for i in range(0, n - 1, 2):
		var eye: Vector2 = (lo[i] + hi[i]) * 0.5
		var hd: Vector2 = cl.point_at(float(i) * step)["heading"]
		var a := -1.2
		var b := 1.2
		var j := i + 1
		while j < n:
			var va := hd.angle_to(lo[j] - eye)
			var vb := hd.angle_to(hi[j] - eye)
			a = maxf(a, minf(va, vb))
			b = minf(b, maxf(va, vb))
			if a >= b or maxf(absf(va), absf(vb)) > 1.5:
				break
			j += 1
		best = maxf(best, float(j - i) * step)
	return best
