extends RefCounted
class_name StageForest
## ARC E - the roadside spruce forest of the generated stage (SHAKEDOWN).
##
## Two jobs, and the second is why it exists now:
##   1. It is scenery: tall spruces lining a gravel road are what a forest rally stage LOOKS like,
##      and they give the eye scale and parallax that open grass cannot.
##   2. It is an OCCLUDER. A sight line through a forest survives with probability
##      exp(-density x crown width x depth) - at one tree per `spacing^2` (33 m^2), ~4 m crowns and
##      two chunks (90 m) of depth that is ~1e-5. That is what lets StageChunks stream only a narrow
##      window `band_chunks` wide either side of the road instead of everything in sight.
##
## DETERMINISTIC AND LOAD-ORDER FREE, like the ground it stands on. Trees live on a GLOBAL lattice of
## `spacing` metre cells; each cell's tree position, size, yaw and tint are a hash of the cell and the
## stage seed. A tree belongs to the one chunk its jittered position falls in, so neighbouring chunks
## partition the forest exactly and the same seed always grows the same forest, at any LOD.
##
## Trees are built from the chunk's OWN sample arrays (height and edge distance, apron included), so
## growing a chunk's forest costs no extra sample_at() - the 11.4 us road search D4 measured as 96% of
## a chunk's cost. A chunk's trees are MultiMesh children of the chunk's MeshInstance3D: they hide,
## cache and free with it, and cost one draw call per chunk per LOD.

var area                                 ## StageArea
var spacing := 5.75                      ## m: one tree per spacing^2 = 33 m^2, before clearings
var clearance := 5.0                     ## m outside the carriageway edge kept clear of trunks
var edge_ramp := 7.0                     ## m over which the forest thickens from the clearance line
var detail_m := 80.0                     ## camera distance at which a chunk swaps to silhouettes.
                                         ## 110 -> 80 m after the fullscreen drive: past 80 m a
                                         ## 25 m spruce is under ~1/8 of the screen tall, and the
                                         ## silhouette is the same outline.
var min_h := 16.0                        ## m, tree height range (mature Norway spruce: 15-35 m)
var max_h := 29.0
var collide := true                      ## trunks near the car are solid

var _seed := 0
var _noise: FastNoiseLite
var _ends: Array = []                    ## road ends: no trees in front of the tunnel mouths
var clearings: Array = []                ## Vector3(x, z, radius) kept free of trees: where spectators stand
var mesh_near: ArrayMesh
var mesh_far: ArrayMesh
var mesh_birch: Array                    ## [near, far outline]
var mesh_bush: Array
## THE YOUNG GROWTH along the forest's edge: small spruces, birches and bushes (sagi, 2027-01-01: the flat picture
## trees "look a bit out of place next to the big 3d ones", and growing out of the ground at 70 m was "distracting").
## They are plain shapes lit by the same material as the big trees, and belong to chunk_trees(), so a chunk has
## them at every detail level: they come into view with the forest and never appear in front of the car.
const YOUNG_CELL := 3.5                  ## m: at most one per cell
const LEAFY_RANGE := 450.0               ## m: birches and bushes are ~10 pixels tall by here, and in the haze
var _mat: ShaderMaterial

const FOREST_SHADER := """
shader_type spatial;
// Vertex colour carries the bough shading (dark inside, light tips, darker low down); the MultiMesh
// instance colour, multiplied in by the engine, carries each tree's tint.
// Wind: a slow two-frequency sway that grows with height squared, phased by the tree's position so
// neighbours do not move in lockstep. The mesh is built at UNIT height, so VERTEX.y is the fraction
// of the tree's height and the sway scales with the instance.
uniform float sway = 0.010;
// LIGHT THROUGH THE NEEDLES. Looking toward a low sun, spruce tips glow: the light comes through them, and
// most of it goes straight on. The engine's own version (BACKLIGHT) moves every tree pixel to a dearer
// lighting path (see below), so this is a few multiplies instead: strong only toward the sun, on the light
// bough tips, and in the upper crown, because the lower boughs stand in their neighbours' shade.
uniform vec3 through_light = vec3(0.0);        // the sun's light, set by world.gd with the time of day
uniform vec3 sun_toward = vec3(0.0, 1.0, 0.0);
varying float crown;
void vertex() {
	crown = VERTEX.y;
	vec3 wp = MODEL_MATRIX[3].xyz;
	float ph = wp.x * 0.071 + wp.z * 0.053;
	float h = VERTEX.y;
	float s = (sin(TIME * 0.83 + ph) * 0.65 + sin(TIME * 2.07 + ph * 1.7) * 0.25) * sway * h * h;
	VERTEX.x += s;
	VERTEX.z += s * 0.6;
}
// The colours are authored in sRGB (as a person picks them); the shader works in linear light.
vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}
void fragment() {
	ALBEDO = to_linear(clamp(COLOR.rgb, 0.0, 1.0));
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
	float toward = clamp(-dot(VIEW, (VIEW_MATRIX * vec4(sun_toward, 0.0)).xyz), 0.0, 1.0);
	toward *= toward;
	float tips = smoothstep(0.16, 0.40, COLOR.g) * smoothstep(0.15, 0.7, crown);
	EMISSION = ALBEDO * vec3(3.2, 2.8, 0.7) * through_light * (toward * toward * toward * tips);
	// (No BACKLIGHT: it switches the material onto the translucency lighting path for every tree
	// pixel, and the 2026-11-17 fullscreen drive was bound by per-pixel cost.)
}
"""

## BAKED-SHADOW VARIANT (2026-11-18). The same material plus a light() function that takes the sun's
## visibility from INSTANCE_CUSTOM.r - baked per tree from the trees around it (StageChunks) - and
## combines it with the live shadow, if any, by taking the darker of the two. Used only when the
## shadow mode is hybrid or baked; the live-only mode keeps Godot's own lighting untouched.
const BAKED_LIGHT := """
uniform float bake_strength = 1.0;
void light() {
	float a = ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) {
		// SELF-SHADOW: the live shadow map shaded each spruce's inner boughs under the tier above;
		// without it the baked trees came out pale grey-green. The mesh is built at unit height
		// with a 0.17 base radius, so a vertex's distance from the axis over the crown radius at
		// its height says how far out on the bough it is: the tips see the sun, the inside does not.
		a = min(a, mix(1.0, ivis * mix(0.06, 1.0, iself * iself * iself), bake_strength));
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
	// No specular: a spruce crown at roughness 0.92 has next to none, and a hand-written highlight
	// here turned every sunlit bough grey.
}
"""
var mat_baked: ShaderMaterial

func _init(a) -> void:
	area = a
	_seed = int(area.def.seed)
	_noise = FastNoiseLite.new()
	_noise.seed = _seed & 0x7FFFFFFF
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 1.0 / 140.0         # clearings and thickets on a ~100 m scale
	_noise.fractal_octaves = 2
	var cl = area.gen.centreline if area.gen != null else null
	if cl != null:
		_ends = [cl.point_at(0.0)["pos"], cl.point_at(cl.length())["pos"]]
	var sh := Shader.new()
	var forest := FOREST_SHADER
	if area.def.snow:
		forest = forest.replace("varying float crown;", """
uniform sampler2D snow_tex : filter_linear_mipmap, repeat_enable;
varying vec2 bough;
varying float crown;
""").replace("crown = VERTEX.y;", """
	crown = VERTEX.y;
	vec3 p = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	bough = vec2(p.x+p.z*0.68,p.y+0.23*p.z-0.12*p.x)*0.24;
""")
		forest = forest.replace("ROUGHNESS = 0.92;", """
	vec3 tuft = texture(snow_tex,bough).rgb;
	float top = (INV_VIEW_MATRIX*vec4(NORMAL,0.0)).y;
	float cover = tuft.r+0.28*tuft.g+0.20*top+0.22*COLOR.g;
	float snow = smoothstep(0.47,0.83,cover)*smoothstep(0.01,0.40,top)*smoothstep(0.08,0.23,crown);
	snow *= 0.54+0.44*tuft.r;
	ALBEDO = mix(ALBEDO*vec3(0.62,0.72,0.8),vec3(0.68,0.76,0.84),snow);
	ROUGHNESS = 0.92;""").replace("through_light * (toward", "through_light * (1.0-snow) * (toward")
	sh.code = forest
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	var shb := Shader.new()
	shb.code = forest.replace("uniform float sway", "varying float ivis;\nvarying float iself;\nuniform float sway").replace("void vertex() {", "void vertex() {\n\tivis = INSTANCE_CUSTOM.r;\n\tiself = smoothstep(0.25, 0.85, length(VERTEX.xz) / max(0.17 * (1.0 - VERTEX.y * 0.92), 0.01));") + BAKED_LIGHT
	if area.def.snow: # same lamp shoulder as the snow on the ground
		shb.code = shb.code.replace("a = ATTENUATION;", "a = ATTENUATION; if (!LIGHT_IS_DIRECTIONAL) { a /= 1.0 + 1.5*a*LIGHT_COLOR.r; }")
	mat_baked = ShaderMaterial.new()
	mat_baked.shader = shb
	if area.def.snow:
		for mat in [_mat,mat_baked]:
			mat.set_shader_parameter("snow_tex",load("res://assets/stage/snow.png"))
	mesh_near = _spruce_mesh(8, 7, true)
	mesh_far = _spruce_mesh(3, 4, false)
	mesh_birch = [_leafy_mesh(true, false), _leafy_mesh(true, true)]
	mesh_bush = [_leafy_mesh(false, false), _leafy_mesh(false, true)]
	if area.hill != null:
		clearance = 3.5                    # where the grass gives way to litter
		max_h = 17.0
		_plan_wall()

var lit_for := Vector3.ZERO              ## the sun direction set_sun() was last called for (world.gd)
func set_sun(toward: Vector3, col: Color, energy: float) -> void:
	var c := col.srgb_to_linear() * energy
	for m in [_mat, mat_baked]:
		m.set_shader_parameter("sun_toward", toward)
		m.set_shader_parameter("through_light", Vector3(c.r, c.g, c.b))

# ---------------------------------------------------------------- the tree meshes

func _spruce_mesh(tiers: int, points: int, trunk: bool) -> ArrayMesh:
	## A Norway spruce at UNIT height: a narrow cone of drooping bough tiers. Each tier is a star of
	## `points` branch tips (alternating long and short, so the silhouette is ragged rather than a
	## clean cone) fanned from a stem point above, with an underside fanned back to the stem so the
	## crown is dark from below rather than hollow. Instances scale it to their height and width.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var crown_base := 0.18 if area.def.snow else 0.10                # the lowest boughs start at a tenth of the height
	var base_r := 0.17                    # crown radius at the bottom, in heights (width ~ 0.34 H)
	for t in range(tiers):
		var f0: float = float(t) / float(tiers)          # 0 at the bottom tier
		var f1: float = float(t + 1) / float(tiers)
		var y_bot: float = lerpf(crown_base, 0.93, f0)
		var y_top: float = lerpf(crown_base, 0.93, f1) + 0.16 * (1.0 - f0) + 0.03
		if t == tiers - 1:
			y_top = 1.0
		var r: float = base_r * pow(1.0 - f0 * 0.92, 1.1) * (1.0 + 0.12 * sin(float(t) * 2.3))
		var droop: float = 0.025 * (1.0 - f0)           # tips hang below the tier's attachment
		var ao: float = lerpf(0.55, 1.0, f0)            # low boughs are shaded by those above
		var apex := Vector3(0.0, y_top, 0.0)
		var under := Vector3(0.0, y_bot + 0.02, 0.0)
		var ring: Array = []
		var n: int = points * 2
		var rot: float = float(t) * 0.9
		for i in range(n):
			var a: float = TAU * float(i) / float(n) + rot
			var rr: float = r * (1.0 if i % 2 == 0 else 0.62)
			var yy: float = y_bot - (droop if i % 2 == 0 else droop * 0.4)
			ring.append(Vector3(cos(a) * rr, yy, sin(a) * rr))
		var c_tip := Color(0.30, 0.42, 0.26) * ao
		var c_in := Color(0.10, 0.15, 0.09) * ao
		var c_under := Color(0.07, 0.09, 0.06) * ao
		for i in range(n):
			var p0: Vector3 = ring[i]
			var p1: Vector3 = ring[(i + 1) % n]
			# upper surface: apex -> tips. Godot's front face is CLOCKWISE seen from outside, and the
			# ring runs clockwise seen from above (+x toward +z), so apex, p0, p1 faces up and out.
			_v(st, apex, Vector3.UP, c_in)
			_v(st, p0, (Vector3(p0.x, 0.0, p0.z).normalized() + Vector3(0, 0.8, 0)).normalized(), c_tip if i % 2 == 0 else c_tip * 0.8)
			_v(st, p1, (Vector3(p1.x, 0.0, p1.z).normalized() + Vector3(0, 0.8, 0)).normalized(), c_tip if (i + 1) % 2 == 0 else c_tip * 0.8)
			if trunk and f0 < 0.5:
				# underside: back to the stem, facing down. Only the lower half of the crown - nobody
				# stands under the top of a 25 m spruce, and it saves a quarter of the triangles.
				_v(st, under, Vector3.DOWN, c_under)
				_v(st, p1, (Vector3(p1.x, 0.0, p1.z).normalized() + Vector3(0, -0.6, 0)).normalized(), c_under * 1.4)
				_v(st, p0, (Vector3(p0.x, 0.0, p0.z).normalized() + Vector3(0, -0.6, 0)).normalized(), c_under * 1.4)
	if trunk:
		# a six-sided trunk from the ground into the crown
		var tr0 := 0.014
		var tr1 := 0.006
		var yt := 0.55
		var ct := Color(0.24, 0.17, 0.11)
		for i in range(6):
			var a0: float = TAU * float(i) / 6.0
			var a1: float = TAU * float(i + 1) / 6.0
			var d0 := Vector3(cos(a0), 0.0, sin(a0))
			var d1 := Vector3(cos(a1), 0.0, sin(a1))
			var b0 := d0 * tr0
			var b1 := d1 * tr0
			var t0 := d0 * tr1 + Vector3(0, yt, 0)
			var t1 := d1 * tr1 + Vector3(0, yt, 0)
			b0.y = -0.02
			b1.y = -0.02
			_v(st, b0, d0, ct)
			_v(st, b1, d1, ct)
			_v(st, t1, d1, ct * 0.8)
			_v(st, b0, d0, ct)
			_v(st, t1, d1, ct * 0.8)
			_v(st, t0, d0, ct * 0.8)
	var m: ArrayMesh = st.commit()
	m.surface_set_material(0, _mat)
	return m

func _v(st: SurfaceTool, p: Vector3, n: Vector3, c: Color) -> void:
	st.set_color(c)
	st.set_normal(n)
	st.add_vertex(p)

# ---------------------------------------------------------------- placement

static func _hash(i: int, j: int, s: int) -> int:
	var h: int = (i * 73856093) ^ (j * 19349663) ^ (s * 83492791)
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	h = (h * 668265263) ^ (h >> 15)
	return h & 0x7FFFFFFF

static func _u(h: int) -> float:
	return float(h & 0xFFFFFF) / 16777216.0

func grow(k: Vector2i, lod: int, h: PackedFloat32Array, e: PackedFloat32Array, ax: int,
		step: float, o: Vector3, span: float) -> Dictionary:
	## The chunk's trees. Kept with its old signature for StageChunks; the work is chunk_trees().
	return chunk_trees(k, o, span)

## Per-chunk tree lists, cached. A PURE function of the chunk key and the seed - the same trees
## whatever was built first - because the baked shadows (2026-11-18) need the trees of chunks that
## are not built yet: a spruce's shadow falls up to ~60 m from its trunk, across chunk borders.
## Until then the trees were read off the chunk's own sample arrays, which only the chunk itself has.
## Now every candidate asks StageArea.sample_at() for its exact ground height and edge distance.
## Most candidates are rejected first by the cheap hash and clearing tests, which need neither.
var _trees: Dictionary = {}             ## Vector2i -> Dictionary
var _trees_order: Array = []
const TREES_CACHE_MAX := 4096

func chunk_trees(k: Vector2i, o: Vector3, span: float) -> Dictionary:
	if _trees.has(k):
		return _trees[k]
	if area.hill != null:
		return _keep(k, _wall_trees(k))
	var xf: Array = []
	var tint: Array = []
	var trunks := PackedVector4Array()
	var occ := PackedFloat32Array()     # x, y, z, height, width per tree - for shadows and AO
	var i0: int = int(floor(o.x / spacing))
	var i1: int = int(floor((o.x + span) / spacing))
	var j0: int = int(floor(o.z / spacing))
	var j1: int = int(floor((o.z + span) / spacing))
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var hs: int = _hash(i, j, _seed)
			var px: float = (float(i) + _u(hs)) * spacing
			var pz: float = (float(j) + _u(hs >> 7 ^ hs * 31)) * spacing
			if px < o.x or px >= o.x + span or pz < o.z or pz >= o.z + span:
				continue                      # this cell's tree belongs to a neighbour
			var h2: int = _hash(i, j, _seed ^ 0x5bd1e995)
			# Density: thin at the clearance line and thickening into the wood, with clearings and
			# thickets from a low-frequency field so the treeline is not a uniform wall. The clearing
			# factor is tested FIRST: it needs no road search, and it rejects most candidates.
			var nv: float = _noise.get_noise_2d(px, pz)
			var dens_clear: float = smoothstep(-0.55, -0.15, nv)
			if _u(h2) >= dens_clear:
				continue
			var near_end := false
			for p in _ends:
				var pe: Vector3 = p
				if Vector2(pe.x - px, pe.z - pz).length_squared() < 70.0 * 70.0:
					near_end = true
			for c in clearings:
				if (c.x - px) * (c.x - px) + (c.y - pz) * (c.y - pz) < c.z * c.z:
					near_end = true
			if near_end:
				continue
			var smp: Vector3 = area.sample_at(px, pz)
			var ed: float = smp.z
			if ed < clearance:
				continue
			var dens: float = smoothstep(clearance, clearance + edge_ramp, ed) * dens_clear
			if _u(h2) >= dens:
				continue
			# skip cliffs: no spruce stands on a slope steeper than ~40 degrees. Base terrain only:
			# trees stand beyond the clearance, where the road's cut has already blended out.
			var gx: float = (area.def.elevation_at(px + 1.0, pz) - area.def.elevation_at(px - 1.0, pz)) * 0.5
			var gz: float = (area.def.elevation_at(px, pz + 1.0) - area.def.elevation_at(px, pz - 1.0)) * 0.5
			if gx * gx + gz * gz > 0.7:
				continue
			var py: float = smp.x
			var h3: int = _hash(i, j, _seed ^ 0x27d4eb2f)
			var hgt: float = lerpf(min_h, max_h, pow(_u(h3), 0.8))
			# trees at the forest edge are younger: the clearing was cut, and they grew back
			hgt *= lerpf(0.7, 1.0, smoothstep(clearance, clearance + edge_ramp * 2.0, ed))
			var wid: float = hgt * lerpf(0.85, 1.2, _u(h3 >> 9))
			var yaw: float = _u(h2 >> 5) * TAU
			var lean := Vector3(_u(h3 >> 3) - 0.5, 0.0, _u(h3 >> 13) - 0.5) * 0.05
			var b := Basis(Vector3.UP, yaw)
			b = Basis(Vector3(lean.z, 0.0, -lean.x).normalized() if lean.length() > 1e-4 else Vector3.RIGHT,
					lean.length()) * b
			b = b * Basis.from_scale(Vector3(wid, hgt, wid))     # scale in the tree's own frame
			xf.append(Transform3D(b, Vector3(px, py, pz)))
			# tint: blue-green to yellow-green, a little brighter or darker per tree
			var hue: float = _u(h2 >> 11)
			var val: float = lerpf(0.78, 1.12, _u(h3 >> 17))
			tint.append(Color(lerpf(0.86, 1.10, hue) * val, val, lerpf(1.06, 0.84, hue) * val))
			trunks.append(Vector4(px, py, pz, maxf(hgt * 0.014, 0.18)))
			occ.append_array([px, py, pz, hgt, wid])
	var rec := {"xf": xf, "tint": tint, "trunks": trunks, "occ": occ, "birch": [[], []], "bush": [[], []]}
	_young(rec, o, span)
	return _keep(k, rec)

# ---------------------------------------------------------------- the tree wall of a hillside stage

var _wall: Dictionary = {}               ## chunk key -> the plants of StageHillside.plan_wall() standing in it

var _arches: Dictionary = {}             ## chunk key -> oaks reaching over the road: [x, z, yaw, road height, size, shade]

func _plan_wall() -> void:
	var span: float = float(area.def.chunk_cells) * area._cs
	var cl = area.gen.centreline
	# the pads in front of the tunnels stay open
	for t in area.hill.plan_wall(55.0, cl.length() - 55.0):
		var k := Vector2i(int(floor(float(t[0]) / span)), int(floor(float(t[1]) / span)))
		if not _wall.has(k):
			_wall[k] = []
		_wall[k].append(t)
	for t in area.hill.plan_arches(140.0, cl.length() - 140.0):
		var k := Vector2i(int(floor(float(t[0]) / span)), int(floor(float(t[1]) / span)))
		if not _arches.has(k):
			_arches[k] = []
		_arches[k].append(t)

func _wall_trees(k: Vector2i) -> Dictionary:
	## The same record chunk_trees() gives, plus "cards": the plants that are pictures, in MultiMesh buffer layout.
	## Spruces come first in "occ", then the cards, so that the baked sun can be handed to each.
	var xf: Array = []
	var tint: Array = []
	var trunks := PackedVector4Array()
	var occ := PackedFloat32Array()
	var occ_cards := PackedFloat32Array()
	var cards := PackedFloat32Array()
	for t in _wall.get(k, []):
		var x: float = t[0]
		var z: float = t[1]
		var tile: int = t[2]
		var smp: Vector3 = area.sample_at(x, z)
		# the road may come back past here: no tree on its other leg
		if smp.z < 1.5 or _in_clearing(x, z):
			continue
		var wide: float = t[3]
		var tall: float = t[4]
		var shade: float = t[6]
		var y: float = smp.x - 0.1
		var b := Basis(Vector3.UP, t[5]) * Basis.from_scale(Vector3(wide, tall, wide))
		if tile < 0:
			xf.append(Transform3D(b, Vector3(x, y, z)))
			var v: float = lerpf(0.85, 1.15, shade)
			tint.append(Color(1.04 * v, v, 0.88 * v))
			occ.append_array([x, y, z, tall, wide])
			trunks.append(Vector4(x, y, z, 0.2))
		else:
			var v: float = lerpf(0.80, 1.08, shade)
			StageScenery._put(cards, b, Vector3(x, y, z), Color(v * lerpf(0.97, 1.08, shade), v, v * 0.92), Color(1.0, float(tile), shade, 0.0))
			occ_cards.append_array([x, y, z, tall, wide / 0.34 * 0.8])      # the bake's cone is 0.17 of its width in radius
			if tile == StageArea.Hillside.BIRCH or tile == StageArea.Hillside.OAK or tile == StageArea.Hillside.PINE:
				trunks.append(Vector4(x, y, z, 0.18))
	occ.append_array(occ_cards)
	var arches := PackedFloat32Array()
	for t in _arches.get(k, []):
		var x: float = t[0]
		var z: float = t[1]
		var smp: Vector3 = area.sample_at(x, z)
		if smp.z < 1.5 or _in_clearing(x, z):
			continue
		# one that stands on the bank is that much shorter, so that all of them meet at the same height over the road
		var tall: float = maxf(1.0 - maxf(smp.x - float(t[3]), 0.0) * 0.075, 0.7) * float(t[4])
		var shade: float = t[5]
		var v: float = lerpf(0.88, 1.12, shade)
		StageScenery._put(arches, Basis(Vector3.UP, t[2]) * Basis.from_scale(Vector3(float(t[4]), tall, float(t[4]))), Vector3(x, smp.x, z),
				Color(v * 1.03, v, v * 0.92), Color(1.0, 0.0, shade, 0.0))
		occ.append_array([x, smp.x, z, 10.0 * tall, 9.0])
		trunks.append(Vector4(x, smp.x, z, 0.30))
	return {"arches": arches, "xf": xf, "tint": tint, "trunks": trunks, "occ": occ, "cards": cards, "birch": [[], []], "bush": [[], []]}

func _in_clearing(x: float, z: float) -> bool:
	for c in clearings:
		if (c.x - x) * (c.x - x) + (c.y - z) * (c.y - z) < c.z * c.z:
			return true
	return false

func _attach_cards(mi: Node3D, g: Dictionary, vis: PackedFloat32Array) -> void:
	var buf: PackedFloat32Array = g.get("cards", PackedFloat32Array())
	var arches: PackedFloat32Array = g.get("arches", PackedFloat32Array())
	var first: int = (g["xf"] as Array).size()
	for part in [buf, arches]:
		var n: int = part.size() / 20
		for q in range(n if vis.size() >= first + n else 0):
			part[q * 20 + 16] = vis[first + q]
		first += n
		if n == 0:
			continue
		if part == arches:
			var a: MultiMeshInstance3D = area.scenery._instances(arches, area.scenery.arch_mesh, Vector3.ZERO, 0.0)
			a.name = "Arches"
			mi.add_child(a)
			var leaves: MultiMeshInstance3D = area.scenery._instances(arches, area.scenery.arch_rim, Vector3.ZERO, 0.0)
			leaves.name = "ArchesRim"
			leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.add_child(leaves)
			continue
		var solid: MultiMeshInstance3D = area.scenery._instances(buf, area.scenery.wall_solid, Vector3.ZERO, 0.0)
		solid.name = "WallSolid"
		mi.add_child(solid)
		var rim: MultiMeshInstance3D = area.scenery._instances(buf, area.scenery.wall_mesh, Vector3.ZERO, 0.0)
		rim.name = "WallRim"
		rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.add_child(rim)

func _keep(k: Vector2i, rec: Dictionary) -> Dictionary:
	_trees[k] = rec
	_trees_order.append(k)
	while _trees_order.size() > TREES_CACHE_MAX:
		_trees.erase(_trees_order.pop_front())
	return rec

func _young(rec: Dictionary, o: Vector3, span: float) -> void:
	var bare := true                         # most chunks lie off the road: no search for them
	for q in range(25):
		if area.near_road(o.x + span * float(q % 5) * 0.25, o.z + span * float(q / 5) * 0.25):
			bare = false
			break
	if bare:
		return
	for j in range(int(floor(o.z / YOUNG_CELL)), int(floor((o.z + span) / YOUNG_CELL)) + 1):
		for i in range(int(floor(o.x / YOUNG_CELL)), int(floor((o.x + span) / YOUNG_CELL)) + 1):
			var h1: int = _hash(i, j, _seed ^ 0x2c1b3c6d)
			var px: float = (float(i) + _u(h1)) * YOUNG_CELL
			var pz: float = (float(j) + _u(h1 >> 7 ^ h1 * 31)) * YOUNG_CELL
			if px < o.x or px >= o.x + span or pz < o.z or pz >= o.z + span:
				continue
			# it comes up in groups, where light reaches the ground
			var h2: int = _hash(i, j, _seed ^ 0x297a2d39)
			var group: float = smoothstep(-0.25, 0.35, _noise.get_noise_2d(px * 4.0, pz * 4.0))
			if _u(h2) > 0.10 + 0.55 * group or not area.near_road(px, pz):
				continue
			var shut := false
			for p in _ends:
				shut = shut or Vector2(p.x - px, p.z - pz).length_squared() < 70.0 * 70.0
			for c in clearings:
				shut = shut or (c.x - px) * (c.x - px) + (c.y - pz) * (c.y - pz) < c.z * c.z
			if shut:
				continue
			var smp: Vector3 = area.sample_at(px, pz)
			var ed: float = smp.z
			if ed < 3.2 or ed > 15.0:
				continue
			var h3: int = _hash(i, j, _seed ^ 0x7a1e9f35)
			var size: float = _u(h3)
			var kind: float = _u(_hash(h2, 1, 5))
			var yaw: float = _u(_hash(h2, 2, 5)) * TAU
			var val: float = lerpf(0.80, 1.12, _u(_hash(h2, 3, 5)))
			var hue: float = _u(_hash(h2, 4, 5))
			var col := Color(lerpf(0.90, 1.12, hue) * val, val, lerpf(1.04, 0.84, hue) * val)
			var at := Vector3(px, smp.x - 0.04, pz)
			# Nearer than the trunks' clearance only bushes, which a car drives through. A tree tall enough to
			# look solid is solid, and stands where the big ones may.
			if ed < clearance + 0.3 or kind > 0.62:
				var bh: float = lerpf(0.8, 2.1, size) * smoothstep(1.5, 5.5, ed)
				var bw: float = bh * lerpf(1.0, 1.45, _u(_hash(h2, 6, 5)))
				rec["bush"][0].append(Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(bw, bh, bw)), at - Vector3(0, 0.08 * bh, 0)))
				rec["bush"][1].append(col)
				continue
			var hgt: float
			if kind > 0.40:
				hgt = lerpf(5.0, 10.5, size)
				var w: float = hgt * lerpf(0.85, 1.15, _u(_hash(h2, 6, 5)))
				rec["birch"][0].append(Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(w, hgt, w)), at))
				rec["birch"][1].append(col)
			else:
				# young spruces are the big ones' own shape and go in the same list: shadows, far outline and all
				hgt = lerpf(2.2, 10.0, size * size)
				var w2: float = hgt * lerpf(1.25, 1.6, _u(_hash(h2, 6, 5)))
				rec["xf"].append(Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(w2, hgt, w2)), at))
				rec["tint"].append(col * 1.08)
				(rec["occ"] as PackedFloat32Array).append_array([px, smp.x, pz, hgt, w2])
			if hgt > 4.0:
				(rec["trunks"] as PackedVector4Array).append(Vector4(px, smp.x, pz, maxf(hgt * 0.014, 0.10)))

func _leafy_mesh(birch: bool, far: bool) -> ArrayMesh:
	## A birch (pale banded stem, airy crown) or a bush (widest at the ground), at UNIT height. Both are the spruce's
	## own build, ragged drooping layers in flat facets, only rounder and lighter: light tips, dark underneath.
	## `far` keeps the outline with a fraction of the triangles; it also casts the near one's shadow.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# per layer: radius, height of its tips, height of its top
	var layers: Array = [[0.125, 0.27, 0.52], [0.165, 0.384, 0.616], [0.160, 0.498, 0.712], [0.130, 0.612, 0.808],
			[0.090, 0.726, 0.904], [0.050, 0.84, 1.0]] if birch else [[0.56, 0.04, 0.58], [0.47, 0.30, 0.80], [0.29, 0.58, 1.0]]
	var green := Color(0.37, 0.50, 0.22) if birch else Color(0.33, 0.46, 0.22)
	var droop: float = 0.045 if birch else 0.10
	var lean: float = 0.018 if birch else 0.07
	if area.def.snow:
		# Replace leafy crowns with bare stems and forks. Crossed strips
		# are wound both ways so winter branches show against the sky.
		layers = []
		for i in (9 if far else 20):
			var f := i/20.0
			var angle := i*2.4
			var base := Vector3.UP*(0.24+0.43*f if birch else 0.06)
			var tip := Vector3(cos(angle),0,sin(angle))*(0.16*(1-f*0.65) if birch else 0.48)
			tip += base + Vector3.UP*(0.24 if birch else 0.55+f*0.4)
			_twig(st,base,tip,0.006 if birch else 0.018)
			if not far:
				_twig(st,base.lerp(tip,0.53),tip+Vector3(0.06*sin(angle),0.07,0.06*cos(angle)),0.003 if birch else 0.009)
	for t in range(0, layers.size(), 2 if far else 1):
		var r: float = layers[t][0]
		var y: float = layers[t][1]
		var top: float = layers[t][2]
		var mid := Vector3(lean * sin(t * 2.4), 0.0, lean * cos(t * 2.4))
		var lit: Color = green * lerpf(0.68, 1.0, float(t) / float(layers.size() - 1))
		var ring: Array = []
		var bend: Array = []
		for i in range(12):
			var ang: float = TAU * float(i) / 12.0 + float(t) * 0.8
			var long: float = (1.0 if i % 2 == 0 else 0.66) * lerpf(0.84, 1.16, _u(_hash(i, t, 977)))
			ring.append(mid + Vector3(cos(ang) * r * long, y - (droop if i % 2 == 0 else 0.0), sin(ang) * r * long))
			bend.append(mid + Vector3(cos(ang) * r * 0.62, lerpf(y, top, 0.56), sin(ang) * r * 0.62))
		var hub := mid + Vector3(0, y - 0.06, 0)
		var tip := mid + Vector3(0, top, 0)
		for i in range(0, 12, 2 if far else 1):
			var k: int = (i + (2 if far else 1)) % 12
			var face: Vector3 = (ring[i] + ring[k]) * 0.5 - hub
			if far:
				_facet(st, tip, ring[i], ring[k], face + Vector3(0, r, 0), lit * 0.66, lit * 0.84, lit * 0.84)
				continue
			var ci: Color = lit if i % 2 == 0 else lit * 0.72
			var ck: Color = lit if k % 2 == 0 else lit * 0.72
			_facet(st, tip, bend[i], bend[k], face + Vector3(0, r, 0), lit * 0.8, lit * 0.62, lit * 0.62)
			_facet(st, bend[i], ring[i], ring[k], face, lit * 0.62, ci, ck)
			_facet(st, bend[i], ring[k], bend[k], face, lit * 0.62, ck, lit * 0.62)
			if birch:                        # nobody sees a bush from below
				_facet(st, mid + Vector3(0, y + 0.03, 0), ring[i], ring[k], Vector3.DOWN, lit * 0.22, lit * 0.35, lit * 0.35)
	var sides: int = 3 if far else 5
	for b in range((3 if far else 9) if birch else 0):           # from far only the bare stem shows
		var y0: float = 0.08 * float(b) - 0.01
		var y1: float = y0 + 0.08
		var c: Color = Color(0.25, 0.22, 0.19) if b == 0 else Color(0.74, 0.73, 0.68) if b % 2 == 0 else Color(0.52, 0.50, 0.46)
		for i in range(sides):
			var d0 := Vector3(cos(TAU * i / sides), 0.0, sin(TAU * i / sides))
			var d1 := Vector3(cos(TAU * (i + 1) / sides), 0.0, sin(TAU * (i + 1) / sides))
			var r0: float = 0.013 * (1.0 - y0 * 0.8)
			var r1: float = 0.013 * (1.0 - y1 * 0.8)
			_facet(st, d0 * r0 + Vector3(0, y0, 0), d1 * r0 + Vector3(0, y0, 0), d1 * r1 + Vector3(0, y1, 0), d0 + d1, c, c, c)
			_facet(st, d0 * r0 + Vector3(0, y0, 0), d1 * r1 + Vector3(0, y1, 0), d0 * r1 + Vector3(0, y1, 0), d0 + d1, c, c, c)
	var m: ArrayMesh = st.commit()
	m.surface_set_material(0, _mat)
	return m

func _twig(st: SurfaceTool, start: Vector3, end: Vector3, width: float):
	var d := end-start
	var side := d.cross(Vector3.UP).normalized()*width
	var n := d.cross(side)
	var bark := Color(0.35,0.30,0.27)
	for sign_n in [-1,1]:
		_facet(st,start-side,start+side,end,n*sign_n,bark,bark,bark)

func _facet(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, out: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	## One flat triangle facing `out`, whichever way round its corners were given (front faces are clockwise).
	var n := (c - a).cross(b - a)
	if n.length_squared() < 1e-12:
		return
	n = n.normalized()
	if n.dot(out) < 0.0:
		n = -n
		_v(st, a, n, ca); _v(st, c, n, cc); _v(st, b, n, cb)
	else:
		_v(st, a, n, ca); _v(st, b, n, cb); _v(st, c, n, cc)

func instances(xf: Array, tint: Array, mesh: Mesh, shadows: bool, vis: PackedFloat32Array = PackedFloat32Array()) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var baked: bool = vis.size() == xf.size() and not vis.is_empty()
	mm.use_custom_data = baked
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for n in range(xf.size()):
		mm.set_instance_transform(n, xf[n])
		mm.set_instance_color(n, tint[n])
		if baked:
			mm.set_instance_custom_data(n, Color(vis[n], 0.0, 0.0, 0.0))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	if baked:
		mmi.material_override = mat_baked
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mmi

func attach(mi: Node3D, g: Dictionary, lod: int) -> void:
	## Hang this chunk's trees off its ground mesh. A full-detail chunk carries both meshes and lets
	## the renderer swap them by camera distance (visibility ranges, measured to the chunk's centre);
	## a coarse chunk is only ever far away, so it carries the silhouettes alone.
	var xf: Array = g["xf"]
	var sun: PackedFloat32Array = g.get("vis", PackedFloat32Array())
	_attach_cards(mi, g, sun)
	if sun.size() > xf.size():
		sun = sun.slice(0, xf.size())      # the rest were the cards'
	_hang(mi, "Trees", xf, g["tint"], mesh_near, mesh_far, sun, lod, 0.0)
	for kind in [["Birches", "birch", mesh_birch], ["Bushes", "bush", mesh_bush]]:
		_hang(mi, kind[0], g[kind[1]][0], g[kind[1]][1], kind[2][0], kind[2][1],
				g.get(kind[1] + "_vis", PackedFloat32Array()), lod, LEAFY_RANGE)

func _hang(mi: Node3D, called: String, xf: Array, tint: Array, m_near: Mesh, m_far: Mesh, vis: PackedFloat32Array, lod: int, end: float) -> void:
	if xf.is_empty():
		return
	if lod == 1:
		# The detailed trees cast NO shadow of their own: a twin set of silhouettes renders into the
		# shadow map only. A spruce's shadow on the road is its outline, which the 24-triangle
		# silhouette already has, so this costs a tenth of the shadow triangles for the same picture.
		# MEASURED (chase view, 300 m into SHAKEDOWN): see CHANGELOG 2026-11-17.
		var near := instances(xf, tint, m_near, false, vis)
		near.name = called + "Near"
		near.visibility_range_end = detail_m
		mi.add_child(near)
		var shadow := instances(xf, tint, m_far, true)
		shadow.name = called + "Shadow"
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		shadow.visibility_range_end = detail_m
		mi.add_child(shadow)
		var far := instances(xf, tint, m_far, false, vis)
		far.name = called + "Far"
		far.visibility_range_begin = detail_m
		far.visibility_range_end = end
		mi.add_child(far)
		# Born with NO margin, given it a few frames later - see settle() for why.
		_fresh.append([Engine.get_frames_drawn(), near, shadow, far])
	else:
		var far2 := instances(xf, tint, m_far, false, vis)
		far2.name = called + "Far"
		far2.visibility_range_end = end
		mi.add_child(far2)

## THE NEAR/FAR SWAP'S DEAD BAND (fixed 2026-11-26). The near trees end and the silhouettes begin
## at `detail_m`, each with a SWAP_MARGIN of hysteresis so a camera hovering at the line does not
## flicker between them. But Godot's hysteresis (RendererSceneCull::_visibility_range_check) keys off
## each instance's own last state, and a NEW instance starts as "not visible": the near set then
## needs d < detail_m - margin to appear and the silhouettes d > detail_m + margin. A chunk BORN with
## its trees 70-90 m from the camera drew neither - no trees and no tree shadows - until the car came
## within 70 m. Streaming rarely builds a chunk there (it builds them out at r_detail), but a
## shadow-mode or time-of-day switch re-bakes every chunk around a parked car at once: sagi's "trees
## (very few) sometime seem to spawn only when really close to the vehicle", and "the same for some
## random shadows of the trees (more then a few)". MEASURED (cloud, 640x360): 4 chunks in that band
## at a rebake, 669 -> 666 objects drawn. So every new chunk's sets are born with no margin - each
## draws exactly on its own side of detail_m, the first frame - and get the margin once the renderer
## has culled them, by which time they carry a real visible/hidden state for it to hold.
const SWAP_MARGIN := 10.0
const SWAP_SETTLE_FRAMES := 3
var _fresh: Array = []                   ## [frame born, near, shadow, far] awaiting their margin

func settle() -> void:
	## StageChunks.update() calls this every tick; it is a no-op unless chunks were just built.
	var now: int = Engine.get_frames_drawn()
	while not _fresh.is_empty() and now - int(_fresh[0][0]) >= SWAP_SETTLE_FRAMES:
		var e: Array = _fresh.pop_front()
		for n in [1, 2]:
			if is_instance_valid(e[n]):
				(e[n] as GeometryInstance3D).visibility_range_end_margin = SWAP_MARGIN
		if is_instance_valid(e[3]):
			(e[3] as GeometryInstance3D).visibility_range_begin_margin = SWAP_MARGIN

func trunk_body(trunks: PackedVector4Array, rocks := PackedVector4Array()) -> StaticBody3D:
	## One static body per chunk holding all its trunks (and its big rocks: x, y, z, radius), built complete BEFORE it enters the tree so
	## the physics engine assembles its shape once - adding trunks one at a time to the area's own
	## body would rebuild that body's compound shape per trunk.
	if not collide or (trunks.is_empty() and rocks.is_empty()):
		return null
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	for t in trunks:
		var col := CollisionShape3D.new()
		var cs := CylinderShape3D.new()
		cs.radius = t.w
		cs.height = 6.0
		col.shape = cs
		col.position = Vector3(t.x, t.y + 2.5, t.z)
		body.add_child(col)
	for r in rocks:
		var ball := CollisionShape3D.new()
		var ss := SphereShape3D.new()
		ss.radius = r.w
		ball.shape = ss
		ball.position = Vector3(r.x, r.y, r.z)
		body.add_child(ball)
	return body
