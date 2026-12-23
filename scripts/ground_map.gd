extends RefCounted
class_name GroundMap
## D1 — ONE AUTHORITY for what the ground IS at any world position
## (docs/PLAN-stages-ground-map.md §5 Phase D1).
##
## Before this existed, "what surface is this?" was decided independently in four places:
## stage.grip_at (polar distance tests), stage.is_tarmac_at (C1's road_class seam),
## effects.gd's tarmac gate (a grip threshold), and sound.gd's tyre-audio split (another grip
## threshold). Four sources that can disagree - and two of them DO, measured; see the D1 entry in
## CHANGELOG.md. Today that is mostly theoretical; the moment D6 drags gravel onto tarmac it stops
## being theoretical, because the tyre would grip one surface while the audio and particles played
## another.
##
## THE COMPOSITION IS THE POINT. The map is a stack of LAYERS, each a pure function of position,
## resolved in priority order: the first layer that claims a position owns it. That is what later
## lets a second area exist without touching the first (D5) and lets a surface transition be one
## new layer rather than four edited call sites (D6).
##
## D1 CHANGES NO BEHAVIOUR. Every value here is the legacy value, and the layer order below is
## grip_at's own historical test order, preserved deliberately - see _classify().

## The four surfaces. PATCH is the centre reactive-dirt skid-pad: it grips as dirt but terrain.gd
## owns real geometry there, which is why it is a surface in its own right rather than DIRT.
enum Surface { GRASS, DIRT, ASPHALT, PATCH }

const SURFACE_NAMES: Array[StringName] = [&"grass", &"dirt", &"asphalt", &"dirt"]

var stage                        # RallyStage - owns the geometry every layer is a function of

# D3: EXTRA AREAS, queried before the legacy map's own layers. This is the composition D1 was built
# for paying off - a second area exists by ADDING a layer, and not one line of stage.gd, sound.gd,
# effects.gd, roughness.gd or wear.gd changed to make the generated stage grip, sound and throw dust
# correctly. Each entry needs in_area(x, z) (a cheap box test, checked first so driving on the
# legacy map costs almost nothing) and on_road(x, z).
var areas: Array = []
var road_class_source            # scripts/roughness.gd - owns the ISO 8608 coefficients (see below)

# ISO 8608 fallbacks, used only if no road_class_source is wired. The LIVE values belong to the
# Roughness node: they are its exports, mirrored onto the car and re-synced every tick so the Tab
# sliders stay live (C1's follow-up). Duplicating them here as exports would recreate exactly the
# multiple-sources-of-truth problem this file exists to remove, so the map READS them instead.
const ROAD_CLASS_GRAVEL_FALLBACK := 128.0    # ISO 8608 Gd(n0) in 1e-6 m^3 units, as roughness.gd stores it
const ROAD_CLASS_TARMAC_FALLBACK := 4.0

# --- D6: the resolved MIX at the last queried position -------------------------------------------
# A blend cannot be expressed in one enum, and it must not cost an allocation to express. These are
# fields rather than an Array or Dictionary return because _resolve() runs once per wheel per
# physics tick per consumer: D1 measured a per-call Dictionary on exactly this path at 0.487 ms/tick
# against 0.153 for the same work returned by value, which is why the single-field accessors below
# exist at all. Returning a 3-element Array here would put that cost straight back.
var _track := 0.0
var _loose := 0.0
var _winter_area
var _cold := 0.0

func winter_at(x: float, z: float) -> float:
	_resolve(x, z)
	return _cold

func _resolved_grip() -> float:
	if _winter_area == null:
		return lerpf(_grip_for(_ra), _grip_for(_rb), _rt)
	var c = _winter_area.car
	var factor := lerpf(1.0, c.mc_damp, smoothstep(0, 1, _cold))
	factor = lerpf(factor, c.mc_ice, smoothstep(1, 2, _cold))
	factor = lerpf(factor, c.mc_snow, smoothstep(2, 3, _cold))
	if _ra == Surface.GRASS:
		# Apply the same freeze curve to uncleaned soil. Even with user
		# overrides the loose shoulder stays below dirty pavement.
		return minf(_grip_for(Surface.GRASS),_grip_for(Surface.ASPHALT)*0.9)*factor
	if not _winter_area.gen.ribbon.is_empty():
		var clean: float = c.mc_clean*_track
		factor = lerpf(factor*(1.0-_loose*(1.0-clean)),1.0,clean*smoothstep(0.0,2.0,_cold)*0.45)
	return _grip_for(Surface.ASPHALT)*factor

func _resolved_class() -> float:
	var base := lerpf(_road_class_for(_ra), _road_class_for(_rb), _rt)
	return lerpf(base, _road_class_for(Surface.DIRT), smoothstep(2, 3, _cold))

var _ra := Surface.GRASS         ## the surface being blended FROM
var _rb := Surface.GRASS         ## and TO
var _rt := 0.0                   ## 0 = pure _ra, 1 = pure _rb

func _init(stage_ref) -> void:
	stage = stage_ref

# ---------------------------------------------------------------- the layer stack

func _classify(x: float, z: float) -> int:
	_resolve(x, z)
	return _rb if _rt >= 0.5 else _ra

func _pure(s: int) -> void:
	_ra = s
	_rb = s
	_rt = 0.0

func _resolve(x: float, z: float) -> void:
	# LAYER ORDER IS LOAD-BEARING AND IS grip_at's ORIGINAL ORDER, kept to the letter so D1 is a
	# refactor and not a feel change. §5 describes the stack conceptually as "base terrain, then
	# road corridors, then overrides"; the historical order tests the asphalt ring BEFORE the
	# centre patch, so that is what runs here. It is equivalent today (the ring at r~300 and the
	# patch at r<75 do not overlap, and where the ring and the drag strip DO overlap near x~285
	# they both resolve to ASPHALT), but the two orders stop being equivalent the moment D6 adds
	# an override that crosses a corridor - so this reads as an ordered list, and D6 changes the
	# ORDER here rather than editing any consumer.

	# 0. Generated areas (D3). Highest priority because they are somewhere else entirely - the box
	# test rejects every query on the legacy map before any centreline work happens.
	for a in areas:
		if not a.in_area(x, z):
			continue
		_resolve_area(a, x, z)
		return
	_resolve_legacy(x, z)

func _resolve_area(a, x: float, z: float) -> void:
	_winter_area = null
	_cold = 0.0
	## One generated area's answer for a position it has already claimed with in_area().
	# D5: a layer may NAME its own surface. Generated stages are gravel roads on grass, which is
	# the default below; a tunnel is paved, and saying so here is what stops every consumer -
	# grip, audio, dust, roughness - having to learn what a tunnel is.
	if a.has_method("surface_at"):
		_pure(int(a.surface_at(x, z)))
		return
	if not a.on_road(x, z):
		_pure(Surface.GRASS)
		if a is StageArea and a.imported and a.car != null and not a.gen.ribbon.is_empty():
			_winter_area = a
			_cold = a.winter_at(x,z)
		return
	# D6: a generated stage's road is a MIX of gravel and seal, from one factor the area owns.
	# §1.1 keeps this off the legacy map entirely - the calibration bed's edges stay hard, and its
	# ground lattice stays bit-identical, because no layer below this one blends.
	if a is StageArea and a.imported and a.car != null:
		_pure(Surface.ASPHALT)
		_winter_area = a
		if not a.gen.ribbon.is_empty():
			var np: Dictionary = a._nearest(x,z)
			var p: Dictionary = a.gen.section_at(np.s)
			_cold = clampf(p.cold+a.car.mc_winter*12.0-6.0,0,3)
			_track = exp(-pow((absf(-np.lateral-p.line)-0.75)/0.42,2))
			_loose = 0.025*minf(absf(p.curvature)*20.0,1.0)
		else:
			_cold = a.winter_at(x,z)
		return
	if a.has_method("road_mix_at"):
		_ra = Surface.DIRT
		_rb = Surface.ASPHALT
		_rt = clampf(float(a.road_mix_at(x, z)), 0.0, 1.0)
		return
	_pure(Surface.DIRT)

func _resolve_legacy(x: float, z: float) -> void:
	_winter_area = null
	_cold = 0.0
	## The calibration map's own layers, in grip_at's original order (see _resolve).
	# 1. Asphalt ring corridor.
	var ad: float = stage._asphalt_dist(x, z)
	if ad < float(stage.asphalt_width) * 0.5 + 1.0:
		_pure(Surface.ASPHALT)
		return

	# 2. Drag strip + its runoff pad (an override on top of the base terrain).
	if bool(stage._on_drag_strip(x, z)):
		_pure(Surface.ASPHALT)
		return

	# 3. Centre reactive-dirt patch. NOTE the EUCLIDEAN radius test: this is grip_at's own test,
	# and it is deliberately NOT the chebyshev one deformable_patch_factor uses. They disagree on
	# 392 of D1's 6608 lattice points - a pre-existing inconsistency, recorded in CHANGELOG.md and
	# left alone, because reconciling them would move both grip and roughness inside a refactor.
	var dx: float = x - stage.road_center.x
	var dz: float = z - stage.road_center.z
	if sqrt(dx * dx + dz * dz) < float(stage.patch_radius):
		_pure(Surface.PATCH)
		return

	# 4. Rally loop corridor.
	if stage._road_t(x, z) > 0.4:
		_pure(Surface.DIRT)
		return

	# 5. Base terrain.
	_pure(Surface.GRASS)

# ---------------------------------------------------------------- the sample

func sample(x: float, z: float) -> Dictionary:
	## The full authority: everything the ground is at one position. Consumers that need several
	## fields at once should call this; the hot single-field paths below skip the allocation.
	_resolve(x, z)
	var s := _rb if _rt >= 0.5 else _ra
	return {
		"surface": s,
		"road_class": _resolved_class(),
		"deformable": patch_factor(x, z) < 1.0,
		"grip": _resolved_grip(),
		"colour": colour_at(x, z),
		"audio": SURFACE_NAMES[s],
		# D6: how far through the blend, so a consumer that CAN crossfade is not forced to pick.
		# The discrete fields above take the dominant surface, which changes at t = 0.5 - the point
		# where grip is exactly halfway, so audio and dust switch when the ground has genuinely
		# become the other thing rather than at the first hint of it.
		"mix": _rt,
		"mix_from": _ra,
		"mix_to": _rb,
	}

# Single-field accessors. These exist because sample() is called per wheel per physics tick (4 x
# 120 Hz) and by several consumers on top of that, and building a Dictionary for a caller that
# wanted one float is measurable at that rate - see probe 3 in the D1 CHANGELOG entry. They are
# the SAME classifier, so they cannot drift from sample().

func grip_at(x: float, z: float) -> float:
	# D6: INTERPOLATED, not switched. A blend that stepped would be a grip change the tyre model
	# reads as an impulse, which is the one thing a mixed surface must not be.
	_resolve(x, z)
	return _resolved_grip()

func surface_at(x: float, z: float) -> int:
	return _classify(x, z)

func is_tarmac_at(x: float, z: float) -> bool:
	# Same area walk as _resolve(), with one exit added: an area that vouches its ground here is
	# certainly gravel (see road_class_at) is not tarmac, whether this point is on its road or not.
	for a in areas:
		if not a.in_area(x, z):
			continue
		if a.has_method("road_is_gravel_at") and a.road_is_gravel_at(x, z):
			return false
		_resolve_area(a, x, z)
		return (_rb if _rt >= 0.5 else _ra) == Surface.ASPHALT
	_resolve_legacy(x, z)
	return (_rb if _rt >= 0.5 else _ra) == Surface.ASPHALT

func road_class_at(x: float, z: float) -> float:
	# Interpolated with the same factor as grip, so the suspension's roughness and the tyre's grip
	# can never describe different ground.
	#
	# THE HOT PATH OF THE WHOLE GROUND MAP: the roughness field asks this 36 times a tick, nine
	# samples under each wheel. On a generated stage every one of those used to find the nearest
	# road point (on_road, then road_mix_at) to learn the class - and GRASS and DIRT share ONE
	# class, so on ground that cannot be sealed the search could only ever return the same number.
	# An area that can vouch for that (road_is_gravel_at) is answered without it. Exact, not
	# approximate: the area's test is a proof, and the value returned is the one _resolve() would
	# have reached. Measured on SHAKEDOWN gravel: 14.5 us a call before, see CHANGELOG 2026-11-17.
	# The legacy map never reaches this branch - no area claims it - so its lattice cannot move.
	for a in areas:
		if not a.in_area(x, z):
			continue
		if a is StageArea and a.imported and a.car != null:
			# The three vertices are constant between weather changes. Only the
			# on-road test needs projection, and never outside the corridor.
			if not a.near_road(x,z) or not a.on_road(x,z):
				return _road_class_for(Surface.GRASS)
			return lerpf(_road_class_for(Surface.ASPHALT), _road_class_for(Surface.DIRT), smoothstep(2,3,a.winter_at(x,z)))
		if a.has_method("road_is_gravel_at") and a.road_is_gravel_at(x, z):
			return _road_class_for(Surface.DIRT)
		_resolve_area(a, x, z)
		return _resolved_class()
	_resolve_legacy(x, z)
	return _resolved_class()

func audio_at(x: float, z: float) -> StringName:
	return SURFACE_NAMES[_classify(x, z)]

# ---------------------------------------------------------------- per-surface properties

func _grip_for(s: int) -> float:
	# PATCH grips as dirt: the centre skid-pad has always returned dirt_grip, and terrain.gd's
	# ruts are what make it feel different, not a separate coefficient.
	match s:
		Surface.ASPHALT:
			return float(stage.asphalt_grip)
		Surface.DIRT, Surface.PATCH:
			return float(stage.dirt_grip)
		_:
			return float(stage.grass_grip)

func _road_class_for(s: int) -> float:
	var tarmac := s == Surface.ASPHALT
	if road_class_source != null:
		return float(road_class_source.road_class_tarmac if tarmac else road_class_source.road_class_gravel)
	return ROAD_CLASS_TARMAC_FALLBACK if tarmac else ROAD_CLASS_GRAVEL_FALLBACK

# ---------------------------------------------------------------- continuous fields
# Not every property of the ground is a class. These two are blends, and both are read by
# consumers that need the gradient rather than the classification, so they stay continuous.

func patch_factor(x: float, z: float) -> float:
	# 0 inside the centre reactive-dirt patch (terrain.gd owns real geometry there - a procedural
	# roughness field would double-count it), ramping to 1 over the same grass blend the patch
	# already uses. CHEBYSHEV distance, because the DeformableTerrain zone is a SQUARE tile grid
	# and this factor exists to match its extent. This is the body of what C1 wrote as
	# stage.deformable_patch_factor, moved here per §6.3, with the call site untouched.
	var dx: float = x - stage.road_center.x
	var dz: float = z - stage.road_center.z
	var cheb := maxf(absf(dx), absf(dz))
	return smoothstep(float(stage.patch_radius), float(stage.patch_radius) + float(stage.center_blend), cheb)

func colour_at(x: float, z: float) -> Color:
	# What the ground LOOKS like - the terrain mesh's vertex colour, and the colour effects.gd
	# lifts its dust from. A blend, not a class: the whole point is that the patch edge and the
	# road shoulder fade rather than step. Moved verbatim from stage._surface_color.
	# D6: an area answers for its own ground first, exactly as it does for surface and grip - the
	# generated stage's sealed stretches are a different colour, and dust lifted from the legacy
	# map's palette three kilometres away would be the wrong one. §1.1: the legacy blend below is
	# untouched, and no legacy layer blends, so the calibration bed's colours are unchanged.
	for a in areas:
		if a.in_area(x, z) and a.has_method("colour_at"):
			return a.colour_at(x, z) as Color
	var c: Color = Color(stage.grass_color).lerp(Color(stage.road_color), stage._road_t(x, z))
	c = c.lerp(Color(stage.patch_color), 1.0 - patch_factor(x, z))
	var ad: float = stage._asphalt_dist(x, z)
	var w := float(stage.asphalt_width) * 0.5
	var ta := 1.0 - smoothstep(w, w + 1.5, ad)                # crisp asphalt edge
	c = c.lerp(Color(stage.asphalt_color), ta)
	if x >= float(stage.strip_x0) and x <= float(stage.strip_x1):
		var hw := float(stage.strip_hw)
		var ts := 1.0 - smoothstep(hw, hw + 3.5, absf(z))
		c = c.lerp(Color(stage.asphalt_color), ts)
	return c
