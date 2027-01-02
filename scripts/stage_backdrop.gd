extends RefCounted
## GREECE SHAKEDOWN's far view: dry limestone mountains, a bay with islands, and white villages on the slopes
## (sagi, 2027-01-02: "make the some better backgrounds/backdrops for the greece stage"). Seen in the gaps between the
## trees and from the outside of the hairpins. One sheet and one village mesh, no shadows: two draw calls.
## StageChunks builds the sheet's grid and owns both nodes; SHAKEDOWN never makes one.

const CELLS := 128
const SEA_Y := -88.0                     ## metres; the road lies between about -11 and +14
const COAST := Vector2(0.45, -0.89)      ## the way to the sea, in x and z
const HAZE := """
uniform vec3 haze_col = vec3(0.6, 0.7, 0.8);      // the horizon's own colour, linear (StageChunks.update)
// The scene lights the road well at night, so that it can be driven; far land that bright would outshine the sky.
float night() { return smoothstep(0.10, 0.05, haze_col.b); }
vec4 haze(float dist, float more) {
	// Distance first takes the warm light away and only then all contrast, which is what sets one ridge behind another.
	float a = 1.0 - (1.0 - more) * exp(-dist * 0.00032);
	return vec4(haze_col * mix(vec3(0.70, 0.82, 0.98), vec3(1.0), a * a), a);
}
"""
const LAND_SHADER := """
shader_type spatial;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable, hint_normal;
uniform float sea_y;
varying vec3 wpos;
varying vec3 up_n;
varying float rim;
""" + HAZE + """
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
	up_n = NORMAL;
	rim = UV.x;
}
void fragment() {
	vec2 p = wpos.xz;
	float dist = length(VERTEX);
	SPECULAR = 0.1;
	ROUGHNESS = 1.0;
	if (wpos.y < sea_y + 0.5) {
		float wind = vnoise(p * 0.006) * 0.6 + vnoise(p * 0.021 + 5.0) * 0.4;      // streaks of ruffled water
		ALBEDO = mix(vec3(0.012, 0.085, 0.135), vec3(0.030, 0.150, 0.195), wind);
		ROUGHNESS = mix(0.22, 0.38, wind);
		SPECULAR = 0.5;
		NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	} else {
		vec2 r = (texture(relief, p / 900.0).rg - 0.5) * 1.5 + (texture(relief, p.yx / 260.0).rg - 0.5) * 0.9;
		vec3 n = normalize(up_n + vec3(r.x, 0.0, r.y));
		float big = vnoise(p * 0.0045);
		float mid = vnoise(p * 0.028 + 3.0);
		float fine = vnoise(p * 0.12 + 9.0);
		vec3 dry = mix(vec3(0.36, 0.285, 0.145), vec3(0.27, 0.235, 0.115), mid);
		// maquis: dark scrub, closed in the hollows and scattered in single bushes over the slopes
		float scrub = smoothstep(0.50, 0.60, fine * 0.38 + vnoise(p * 0.4) * 0.12 + mid * 0.30 + big * 0.35 - (wpos.y - 120.0) * 0.0007);
		vec3 c = mix(dry, mix(vec3(0.060, 0.080, 0.032), vec3(0.105, 0.120, 0.050), fine), scrub * 0.92);
		// olive groves on the gentle ground: silver-green crowns in rows
		float grove = smoothstep(0.60, 0.64, vnoise(p * 0.0065 + 21.0)) * smoothstep(0.90, 0.95, up_n.y);
		vec2 cell = p / 8.5 + (mid - 0.5) * 3.0;
		vec2 row = fract(cell) - 0.5 + (vec2(hash2(floor(cell)), hash2(floor(cell) + 7.0)) - 0.5) * 0.35;
		c = mix(c, mix(dry * 1.1, vec3(0.125, 0.155, 0.085), smoothstep(0.16, 0.06, dot(row, row)) * 0.85), grove * smoothstep(450.0, 750.0, dist));
		// bare limestone where it is steep or high, in beds that lie nearly level
		float bed = vnoise(vec2(wpos.y * 0.09 + mid * 2.5, big * 7.0));
		vec3 rock = mix(vec3(0.215, 0.175, 0.130), vec3(0.43, 0.365, 0.275), bed * 0.7 + fine * 0.3);
		float bare = smoothstep(0.80, 0.62, n.y + (fine - 0.5) * 0.12 - clamp((wpos.y - 210.0) * 0.0007, 0.0, 0.12));
		c = mix(c, rock, bare);
		c = mix(vec3(0.52, 0.47, 0.36), c, smoothstep(sea_y + 1.0, sea_y + 7.0, wpos.y));      // the beach
		ALBEDO = c * (1.0 - 0.6 * night());
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	}
	FOG = haze(dist, rim);
}
"""
const HOUSE_SHADER := """
shader_type spatial;
""" + HAZE + """
void fragment() {
	// UV counts windows along a wall and storeys up it; a roof has none (UV.y < 0)
	vec3 c = COLOR.rgb;
	if (UV.y > 0.0) {
		vec2 q = abs(fract(UV) - vec2(0.5, 0.55));
		float pane = step(max(q.x / 0.14, q.y / 0.24), 1.0);
		c = mix(c, vec3(0.055, 0.105, 0.17), pane);
		float lit = step(0.45, fract(sin(dot(floor(UV) + floor(COLOR.r * 300.0), vec2(12.99, 78.23))) * 43758.5));
		EMISSION = vec3(1.0, 0.55, 0.20) * pane * lit * night() * 2.0;      // lamps
	}
	ALBEDO = c * (1.0 - 0.6 * night());
	// whitewash in the shade is lit by the sunlit street and its neighbours, not by blue sky alone
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(0.0, 0.75, 0.0, 0.0)).xyz);
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
	FOG = haze(length(VERTEX), 0.0);
}
"""

static func shape(hs: PackedFloat32Array, n: int, c0: Vector3, step: float, area) -> void:
	## The sheet goes down under the valley beside the road; away from it, it rises into ridges inland and falls to
	## the sea on the other side. `hs` is changed in place. Distance to the road is counted outward in cells.
	var ring := PackedInt32Array()
	ring.resize(n * n)
	ring.fill(9999)
	var front := PackedInt32Array()
	var cl = area.gen.centreline
	var coast := -INF
	var s := 0.0
	while s <= cl.length():
		var p: Vector3 = cl.point_at(s)["pos"]
		coast = maxf(coast, p.x * COAST.x + p.z * COAST.y)
		var i := int(round((p.x - c0.x) / step))
		var j := int(round((p.z - c0.z) / step))
		if i >= 0 and j >= 0 and i < n and j < n and ring[j * n + i] != 0:
			ring[j * n + i] = 0
			front.append(j * n + i)
		s += step * 0.4
	var at := 0
	while at < front.size():
		var q: int = front[at]
		at += 1
		var i: int = q % n
		for d in [1 if i < n - 1 else 0, -1 if i > 0 else 0, n, -n]:
			var k: int = q + d
			if k >= 0 and k < n * n and ring[k] == 9999:
				ring[k] = ring[q] + 1
				front.append(k)
	var ridge := FastNoiseLite.new()
	ridge.seed = int(area.def.seed) + 11
	ridge.frequency = 0.00085
	ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	ridge.fractal_octaves = 5
	var bay := FastNoiseLite.new()
	bay.seed = int(area.def.seed) + 23
	bay.frequency = 0.0011
	for j in range(n):
		for i in range(n):
			var x: float = c0.x + float(i) * step
			var z: float = c0.z + float(j) * step
			var far: float = float(ring[j * n + i]) * step
			var high: float = maxf(ridge.get_noise_2d(x, z) * 0.5 + 0.5, 0.0)
			var land: float = smoothstep(130.0, 900.0, far) * (40.0 + 400.0 * pow(high, 1.7))
			# metres past the coast, which starts 350 m beyond the road's own outermost point and swings in and out
			var off: float = x * COAST.x + z * COAST.y - coast - 350.0 + bay.get_noise_2d(x, z) * 620.0
			var sea: float = smoothstep(-700.0, 60.0, off)
			var isle: float = maxf(bay.get_noise_2d(x * 1.9 + 900.0, z * 1.9) - 0.30, 0.0) * 620.0 * smoothstep(450.0, 900.0, off) * (0.4 + high)
			var h: float = lerpf(hs[j * n + i] * (1.0 - smoothstep(200.0, 700.0, far)) + land, SEA_Y - 12.0 + isle, sea)
			hs[j * n + i] = maxf(h - 22.0 * (1.0 - smoothstep(130.0, 400.0, far)), SEA_Y)

static func material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = LAND_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	# gullies and spurs smaller than the grid can carry, as a normal map: light finds them, the triangles stay few
	var nz := FastNoiseLite.new()
	nz.seed = 5
	nz.frequency = 0.009
	nz.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	nz.fractal_octaves = 5
	var img := nz.get_seamless_image(512, 512)
	img.convert(Image.FORMAT_RGBA8)
	img.bump_map_to_normal_map(10.0)
	img.generate_mipmaps(true)
	m.set_shader_parameter("relief", ImageTexture.create_from_image(img))
	m.set_shader_parameter("sea_y", SEA_Y)
	return m

static func villages(hs: PackedFloat32Array, n: int, c0: Vector3, step: float, area) -> MeshInstance3D:
	## White houses with tiled roofs around a church, where a gap in the trees or the outside of a hairpin looks at them.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ground := func(x: float, z: float) -> float:
		var fx: float = clampf((x - c0.x) / step, 0.0, float(n) - 1.001)
		var fz: float = clampf((z - c0.z) / step, 0.0, float(n) - 1.001)
		var a: int = int(fz) * n + int(fx)
		return lerpf(lerpf(hs[a], hs[a + 1], fx - floorf(fx)), lerpf(hs[a + n], hs[a + n + 1], fx - floorf(fx)), fz - floorf(fz))
	var cl = area.gen.centreline
	var placed: Array = []
	for s in range(200, int(cl.length()) - 200, 10):
		var p: Dictionary = cl.point_at(s)
		var k: float = area.gen.bank_curvature_at(s)
		var side: float = -area.hill.bank_side(s)
		if area.hill.view_at(s) < 0.5 and not (absf(k) > 0.05 and side * k > 0.0):
			continue
		var from: Vector3 = p["pos"]
		var hd: Vector2 = p["heading"]
		var best := Vector3.ZERO
		var score := 0.0
		for turn in [-0.6, -0.3, 0.0, 0.3, 0.6]:
			var way := Vector2(hd.y * side, -hd.x * side).rotated(turn)
			var hid := -1.0                   # the steepest line of sight so far: what lies under it cannot be seen
			for r in range(150, 1100, 50):
				var x: float = from.x + way.x * r
				var z: float = from.z + way.y * r
				var y: float = ground.call(x, z)
				var see: float = (y - from.y - 1.5) / float(r)
				if r >= 350 and see > hid and y > SEA_Y + 9.0:
					var lie: float = absf(ground.call(x + 40.0, z) - y) + absf(ground.call(x, z + 40.0) - y)
					var v: float = 1.0 - absf(float(r) - 520.0) / 700.0 - lie * 0.02 + (see - hid) * 2.0
					if v > score:
						score = v
						best = Vector3(x, y, z)
				hid = maxf(hid, see)
		if score <= 0.0 or placed.size() >= 5 or placed.any(func(q): return (q as Vector3).distance_to(best) < 450.0) \
				or absf(float(cl.nearest_point(best.x, best.z)["lateral"])) < 300.0:
			continue
		placed.append(best)
		_village(st, best, ground, placed.size())
	if placed.is_empty():
		return null
	var mi := MeshInstance3D.new()
	mi.name = "Villages"
	mi.mesh = st.commit()
	var sh := Shader.new()
	sh.code = HOUSE_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	mi.mesh.surface_set_material(0, m)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("sites", placed)
	return mi

static func _village(st: SurfaceTool, at: Vector3, ground: Callable, no: int) -> void:
	var white := Color(0.80, 0.78, 0.72)
	var tile := Color(0.46, 0.19, 0.10)
	for i in range(64):
		var h: int = StageForest._hash(i, no, 771)
		var a: float = float(i) * 2.4
		var r: float = 11.0 + 9.5 * sqrt(float(i)) * lerpf(0.9, 1.2, StageForest._u(h))
		var x: float = at.x + cos(a) * r
		var z: float = at.z + sin(a) * r * 0.75
		if absf(ground.call(x, z) - at.y) > 20.0:
			continue
		var v: float = lerpf(0.84, 1.0, StageForest._u(h >> 5))
		_house(st, Vector3(x, ground.call(x, z), z), Vector3(lerpf(7.0, 11.0, v), 3.2 * (1 + h % 2) + 0.6, lerpf(6.0, 8.0, StageForest._u(h >> 9))),
				StageForest._u(h >> 3) * 0.7 + (PI * 0.5 if i % 3 == 0 else 0.0), white * v, tile * lerpf(0.8, 1.15, v))
	# the church: a white hall, a bell tower, a blue dome
	_house(st, at, Vector3(11, 8, 17), 0.3, white, tile)
	_house(st, at + Vector3(9, 0, 8), Vector3(4, 17, 4), 0.3, white, tile)
	for j in range(4):
		for i in range(10):
			var q: Array = []
			for c in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]:
				var u: float = TAU * float(c[0]) / 10.0
				var w: float = PI * 0.5 * float(c[1]) / 4.0
				q.append(Vector3(cos(u) * cos(w), sin(w), sin(u) * cos(w)))
			for d in q:
				st.set_color(Color(0.035, 0.13, 0.34))
				st.set_normal(d)
				st.set_uv(Vector2(0, -1))
				st.add_vertex(at + Vector3(0, 9.5, 0) + d * 5.0)

static func _house(st: SurfaceTool, at: Vector3, size: Vector3, yaw: float, wall: Color, roof: Color) -> void:
	var b := Basis(Vector3.UP, yaw)
	var x: float = size.x * 0.5
	var z: float = size.z * 0.5
	var top: float = size.y
	var ridge: float = top + size.x * 0.22
	var put := func(pts: Array, col: Color, windows: Vector2):
		var nrm: Vector3 = b * ((pts[2] as Vector3) - pts[0]).cross((pts[1] as Vector3) - pts[0]).normalized()
		var uv := [Vector2(0, 0.001), Vector2(windows.x, 0.001), Vector2(windows.x, windows.y), Vector2(0, windows.y)]
		for i in ([0, 1, 2, 0, 2, 3] if pts.size() == 4 else [0, 1, 2]):
			st.set_color(col)
			st.set_normal(nrm)
			st.set_uv(uv[i] if windows.y > 0.0 else Vector2(0, -1))
			st.add_vertex(at + b * (pts[i] as Vector3))
	var floors: float = maxf(roundf(top / 3.3), 1.0)
	var foot := -5.0                        # into the slope
	var c := [Vector2(-x, z), Vector2(x, z), Vector2(x, -z), Vector2(-x, -z)]
	for i in range(4):
		var p: Vector2 = c[i]
		var q: Vector2 = c[(i + 1) % 4]
		put.call([Vector3(p.x, top, p.y), Vector3(q.x, top, q.y), Vector3(q.x, 0, q.y), Vector3(p.x, 0, p.y)], wall, Vector2(roundf(p.distance_to(q) / 3.0), floors))
		put.call([Vector3(p.x, 0, p.y), Vector3(q.x, 0, q.y), Vector3(q.x, foot, q.y), Vector3(p.x, foot, p.y)], wall, Vector2.ZERO)
	put.call([Vector3(0, ridge, z), Vector3(x, top, z), Vector3(-x, top, z)], wall, Vector2.ZERO)
	put.call([Vector3(0, ridge, -z), Vector3(-x, top, -z), Vector3(x, top, -z)], wall, Vector2.ZERO)
	put.call([Vector3(0, ridge, -z), Vector3(x + 0.4, top - 0.1, -z), Vector3(x + 0.4, top - 0.1, z), Vector3(0, ridge, z)], roof, Vector2.ZERO)
	put.call([Vector3(0, ridge, z), Vector3(-x - 0.4, top - 0.1, z), Vector3(-x - 0.4, top - 0.1, -z), Vector3(0, ridge, -z)], roof, Vector2.ZERO)
