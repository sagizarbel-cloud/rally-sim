extends Node3D
class_name StageScenery
## SHAKEDOWN's roadside (sagi, 2027-01-01: "add some more foliage, rocks, distance posts to hard breaking
## zones (150m,100m,50m), maybe some spectators"). Four things, all flat pictures or a few triangles:
##   plants      grass, ferns, flowers: crossed picture cards (assets/stage/plants.png), grown per ground chunk.
##               Young trees and bushes are real shapes and belong to the forest (StageForest._young)
##   rocks       one lumpy stone, scaled and turned; the big ones are solid
##   boards      150 / 100 / 50 m before the bends you brake hard for
##   spectators  picture cards that turn to the camera, behind tape
##
## Plants and rocks live on global lattices and are read off the ground chunk's OWN height and edge-distance
## samples, so they stand exactly on the drawn ground, cost no nearest-road search (the 11.4 us of D4), and the
## same seed grows the same ones in any load order. The plants are laid out on a worker thread: the main thread
## only hands the finished buffer to the GPU. They hide, cache and free with their chunk.
##
## Where spectators stand is a pure function of the road and is settled BEFORE the first chunk is built, because
## the forest has to leave those places open (StageForest.clearings).

const PLANT_CELL := 1.0                  ## m: at most one plant per cell
const ROCK_CELL := 4.0
const BOARD_SIZE := 0.62                 ## of a board 1 m wide and 1.8 m high: "the signs for breaking should be smaller" (sagi, 2027-01-01)
const PLANT_FADE := 78.0                 ## m: the last plant has faded out by here (see PLANT_SHADER)
const ROCK_RANGE := 115.0
const SOLID_ROCK := 0.42                 ## m: a stone with this radius stops a wheel, so it is solid
const TAPE_GAP := 6.5                    ## m from the road edge to the tape
## tile -> [width, height] in metres
const PLANTS := [Vector2(1.0, 0.62), Vector2(1.0, 0.85), Vector2(1.35, 0.85), Vector2(1.0, 1.35),
		Vector2(1.3, 0.65), Vector2(1.1, 0.55), Vector2(1.1, 0.95), Vector2(1.5, 0.8)]

var area                                 ## StageArea
var car                                  ## for the Tab switches and for knocking boards over
var clearings: Array = []                ## Vector3(x, z, radius): no trunks, rocks or tall plants in here
var sites: Array = []                    ## {s, side, gap} of each group of spectators
var boards: Array = []                   ## {s, m, side, xf, down}
var show_plants := true
var show_rocks := true
var plant_mesh: ArrayMesh
var rock_mesh: ArrayMesh
var people_mesh: QuadMesh
var board_mesh: ArrayMesh
var wall_mesh: ArrayMesh                ## hillside stages: the tree wall, its ragged rim...
var wall_solid: ArrayMesh               ## ...its solid middle...
var arch_mesh: ArrayMesh                ## ...and the oaks that reach over the road
var arch_rim: ArrayMesh
var _fade := PLANT_FADE

var _seed := 0
var _patch: FastNoiseLite
var _jobs: Array = []                    ## {task, data, mi} being laid out on a worker
var _boards_mm: MultiMesh
var _boards_node: MultiMeshInstance3D
var _crowd: Node3D

# ---------------------------------------------------------------- what it looks like

## Shared by plants and spectators. A card's own normal points sideways, and lighting it with that makes every
## card of a crossed pair a different shade: they are lit as the ground they stand on is, plus a share of light
## that goes through or round them, which is also what lets headlights pick them out.
const CARD_LIGHT := """
void light() {
	float a = min(ATTENUATION, LIGHT_IS_DIRECTIONAL ? sun : 1.0);
	DIFFUSE_LIGHT += a * (0.38 + 0.62 * clamp(dot(NORMAL, LIGHT), 0.0, 1.0)) * LIGHT_COLOR / PI;
}
"""
## Alpha is tested, not blended. Averaged-down mipmaps lose thin blades, so alpha is raised with the mip level.
const CARD_ALPHA := """
float card_alpha(float a, vec2 uv, vec2 texels) {
	vec2 dx = dFdx(uv * texels);
	vec2 dy = dFdy(uv * texels);
	return a * (1.0 + 0.28 * max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy)))));
}
"""
const PLANT_SHADER := """
shader_type spatial;
render_mode cull_disabled;
// INSTANCE_CUSTOM: r = the sun this plant gets in the BAKED shadow mode (1 in LIVE), g = tile, b = phase
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float fade = 78.0;
varying float sun;
varying float gone;
void vertex() {
	sun = INSTANCE_CUSTOM.r;
	float tile = floor(INSTANCE_CUSTOM.g + 0.5);
	UV = (UV * 0.984 + 0.008 + vec2(mod(tile, 4.0), floor(tile / 4.0))) * vec2(0.25, 0.5);
	vec3 at = MODEL_MATRIX[3].xyz;
	float h = VERTEX.y;
	VERTEX.x += sin(TIME * 1.7 + INSTANCE_CUSTOM.b * 6.28 + at.x * 0.2) * 0.035 * h * h;
	// It comes into view leaf by leaf, standing still at its full size: growing out of the ground caught the eye
	// (sagi, 2027-01-01). Each plant has its own distance, so there is no line where the verge begins.
	float last = fade * mix(0.55, 1.0, fract(INSTANCE_CUSTOM.b * 7.13));
	gone = smoothstep(last * 0.55, last, distance(at, CAMERA_POSITION_WORLD));
	if (gone >= 1.0) { VERTEX = vec3(0.0); }
}
""" + CARD_ALPHA + """
void fragment() {
	vec4 c = texture(tex, UV);
	// which leaves are missing is fixed on the plant, not on the screen, so it does not crawl as the car moves
	vec3 g3 = fract(vec3(floor(UV * vec2(256.0, 128.0)).xyx) * 0.1031);
	g3 += dot(g3, g3.yzx + 33.33);
	if (card_alpha(c.a, UV, vec2(2048.0, 1024.0)) < 0.5 || fract((g3.x + g3.y) * g3.z) < gone) { discard; }
	ALBEDO = c.rgb * COLOR.rgb;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
""" + CARD_LIGHT
## THE TREE WALL (hillside stages). The same crossed pictures, but cut out along their outline, in two parts:
##   the middle, where a crown has no gaps worth seeing, is a plain solid surface. It hides what is behind it before
##   any of that is coloured in, which a surface with holes cannot do, and it casts the shadow;
##   only the ragged rim is tested leaf by leaf.
## Full squares tested all over, with everything behind them, cost the chase view its frames (sagi, 2027-01-01).
## Per tile of greece.png: eight corners of the outline, and [middle x, y, size of the solid part, size of its shadow].
## Measured from the picture: inside the solid part at least 98 % is leaves, gaps under 20 x 20 pixels counted as leaves.
const WALL_OUTLINE := [
	0.046, 0.000, 0.960, 0.000, 1.000, 0.040, 1.000, 0.718, 0.844, 0.874, 0.355, 0.874, 0.016, 0.535, 0.016, 0.029,   # GRASS
	0.046, 0.000, 0.956, 0.000, 1.000, 0.044, 1.000, 0.673, 0.795, 0.878, 0.318, 0.878, 0.000, 0.560, 0.000, 0.046,   # GOLD
	0.022, 0.000, 0.997, 0.000, 1.000, 0.003, 1.000, 0.796, 0.887, 0.909, 0.082, 0.909, 0.000, 0.828, 0.000, 0.022,   # HEDGE
	0.024, 0.000, 1.000, 0.000, 1.000, 0.706, 0.707, 0.999, 0.281, 0.999, 0.000, 0.718, 0.000, 0.024, 0.000, 0.024,   # OAK
	0.008, 0.000, 0.954, 0.000, 1.000, 0.046, 1.000, 0.339, 0.690, 0.650, 0.291, 0.650, 0.000, 0.359, 0.000, 0.008,   # SCRUB
	0.292, 0.000, 0.710, 0.000, 0.919, 0.209, 0.919, 0.752, 0.701, 0.970, 0.273, 0.970, 0.036, 0.733, 0.036, 0.256,   # BUSH
	0.366, 0.000, 0.566, 0.000, 0.896, 0.330, 0.896, 0.699, 0.658, 0.937, 0.348, 0.937, 0.100, 0.690, 0.100, 0.266,   # BIRCH
	0.030, 0.000, 0.943, 0.000, 0.997, 0.055, 0.997, 0.518, 0.525, 0.990, 0.435, 0.990, 0.005, 0.559, 0.005, 0.025]   # PINE
const WALL_SOLID := [Vector4(0.5, 0.3, 0.1, 0.7), Vector4(0.5, 0.3, 0.1, 0.7), Vector4(0.35, 0.25, 0.78, 0.94), Vector4(0.5, 0.35, 0.82, 0.92),
	Vector4(0.65, 0.2, 0.62, 0.86), Vector4(0.35, 0.6, 0.54, 0.82), Vector4(0.65, 0.5, 0.54, 0.80), Vector4(0.5, 0.2, 0.74, 0.86)]
const WALL_VERTEX := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 outline[64];
uniform vec4 solid[8];
varying float sun;
void vertex() {
	// UV2: which corner, and 1 = on the outline, 0 = on the solid part. UV.x: which of the two crossed cards.
	sun = INSTANCE_CUSTOM.r;
	int tile = int(INSTANCE_CUSTOM.g + 0.5);
	vec2 q = outline[tile * 8 + int(UV2.x + 0.5)];
	vec4 mid = solid[tile];
	bool shadow_pass = PROJECTION_MATRIX[3][3] > 0.5;
	float size = UV2.y > 0.5 ? 1.0 : (shadow_pass ? mid.w : mid.z);
	q = mid.xy + (q - mid.xy) * size;
	bool second = UV.x > 0.5;
	VERTEX = second ? vec3(0.0, q.y, q.x - 0.5) : vec3(q.x - 0.5, q.y, 0.0);
	vec3 at = MODEL_MATRIX[3].xyz;
	VERTEX.x += sin(TIME * 1.7 + INSTANCE_CUSTOM.b * 6.28 + at.x * 0.2) * 0.035 * q.y * q.y;
	UV = (vec2(q.x, 1.0 - q.y) * 0.984 + 0.008 + vec2(mod(float(tile), 4.0), floor(float(tile) / 4.0))) * vec2(0.25, 0.5);
"""
const WALL_RIM_SHADER := WALL_VERTEX + "}\n" + CARD_ALPHA + """
void fragment() {
	vec4 c = texture(tex, UV);
	// a card seen nearly end-on thins out: on a tree it is a dark upright line. Its crossed twin is then broadside on.
	vec3 face = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	float out_of = 1.0 - smoothstep(0.16, 0.38, abs(dot(face, VIEW)));
	// which leaves are missing is fixed on the plant, not on the screen, so it does not crawl as the car moves
	vec3 g3 = fract(vec3(floor(UV * vec2(256.0, 128.0)).xyx) * 0.1031);
	g3 += dot(g3, g3.yzx + 33.33);
	if (card_alpha(c.a, UV, vec2(2048.0, 1024.0)) < 0.5 || fract((g3.x + g3.y) * g3.z) < out_of) { discard; }
	ALBEDO = c.rgb * COLOR.rgb;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
""" + CARD_LIGHT
const WALL_SOLID_SHADER := WALL_VERTEX + """
	if (!shadow_pass) {
		// end-on the rim has thinned out, so the middle has to go as well
		vec3 across = normalize(second ? MODEL_MATRIX[0].xyz : MODEL_MATRIX[2].xyz);
		vec3 eye = CAMERA_POSITION_WORLD - (at + MODEL_MATRIX[1].xyz * 0.4);
		if (abs(dot(across, normalize(eye))) < 0.27) { VERTEX = vec3(0.0); }
	}
}
void fragment() {
	ALBEDO = texture(tex, UV).rgb * COLOR.rgb;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
""" + CARD_LIGHT
## AN OAK THAT REACHES OVER THE ROAD: a leaning trunk, boughs, and clumps of leaves (bough.png) up where they meet. COLOR.a
## is 0 on wood.
const ARCH_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
varying float sun;
varying float wood;
varying vec3 tint;
void vertex() {
	sun = INSTANCE_CUSTOM.r;
	wood = 1.0 - UV2.x;
	tint = COLOR.rgb;
	float h = VERTEX.y * 0.1;
	VERTEX.x += sin(TIME * 1.3 + INSTANCE_CUSTOM.b * 6.28 + VERTEX.z) * 0.05 * h * h;
}
""" + CARD_ALPHA + """
void fragment() {
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	if (wood > 0.5) {
		float ridge = sin(UV.x * 44.0 + sin(UV.y * 5.0) * 1.5) * 0.5 + 0.5;
		ALBEDO = mix(vec3(0.085, 0.062, 0.040), vec3(0.200, 0.158, 0.108), ridge);
		NORMAL = normalize(NORMAL + up * 0.3);
	} else {
		vec4 c = texture(tex, UV);
		vec3 face = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
		float out_of = 1.0 - smoothstep(0.06, 0.28, abs(dot(face, VIEW)));
		vec3 g3 = fract(vec3(floor(UV * 64.0).xyx) * 0.1031);
		g3 += dot(g3, g3.yzx + 33.33);
		if (card_alpha(c.a, UV, vec2(512.0)) < 0.5 || fract((g3.x + g3.y) * g3.z) < out_of) { discard; }
		ALBEDO = c.rgb * tint * 1.25;
		NORMAL = up;
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
""" + CARD_LIGHT
const PEOPLE_SHADER := """
shader_type spatial;
render_mode cull_disabled;
// INSTANCE_CUSTOM: r = mirrored, g = who, b = phase, a = how lively
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
varying float sun;
void vertex() {
	sun = 1.0;
	vec3 at = MODEL_MATRIX[3].xyz;
	// arms go up when a car comes near, each in their own time
	float beat = sin(TIME * (3.0 + 2.5 * INSTANCE_CUSTOM.b) + INSTANCE_CUSTOM.b * 40.0);
	float near = 1.0 - smoothstep(45.0, 75.0, distance(at, CAMERA_POSITION_WORLD));
	float up = step(1.0 - INSTANCE_CUSTOM.a * near, 0.5 + 0.5 * beat);
	vec2 q = UV;
	if (INSTANCE_CUSTOM.r > 0.5) { q.x = 1.0 - q.x; }
	UV = (q * 0.984 + 0.008 + vec2(floor(INSTANCE_CUSTOM.g + 0.5), up)) * vec2(0.125, 0.5);
	// Turned about the upright to whoever is looking. In the shadow pass that is the sun, so the shadow is the
	// whole figure's and never a card's edge.
	vec3 back = vec3(INV_VIEW_MATRIX[2].x, 0.0, INV_VIEW_MATRIX[2].z);
	back = length(back) > 0.05 ? normalize(back) : vec3(0.0, 0.0, 1.0);
	vec3 right = vec3(back.z, 0.0, -back.x);
	float sway = sin(TIME * 1.1 + INSTANCE_CUSTOM.b * 20.0) * 0.02 * VERTEX.y;
	vec3 p = at + right * (VERTEX.x + sway) * length(MODEL_MATRIX[0].xyz) + vec3(0.0, VERTEX.y * length(MODEL_MATRIX[1].xyz), 0.0);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
}
""" + CARD_ALPHA + """
void fragment() {
	vec4 c = texture(tex, UV);
	if (card_alpha(c.a, UV, vec2(2048.0, 1024.0)) < 0.5) { discard; }
	ALBEDO = c.rgb;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
""" + CARD_LIGHT
const ROCK_SHADER := """
shader_type spatial;
render_mode diffuse_burley;
// INSTANCE_CUSTOM.r as for the plants. COLOR.a (mesh) is 0 at the foot of the stone, 1 at its top.
uniform sampler2D tex : filter_linear_mipmap, repeat_enable;       // assets/ground/concrete.png: RG slope, B shade, A height
uniform float ground_detail = 1.0;
varying float sun;
varying vec3 wpos;
varying vec3 wn;
varying float high;
void vertex() {
	sun = INSTANCE_CUSTOM.r;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * (NORMAL / vec3(dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz),
			dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz), dot(MODEL_MATRIX[2].xyz, MODEL_MATRIX[2].xyz))));
	high = COLOR.a;
}
void fragment() {
	vec3 n = normalize(wn);
	vec4 t = texture(tex, (abs(n.y) > 0.6 ? wpos.xz : vec2(wpos.x + wpos.z, wpos.y)) * 0.45);
	float moss = smoothstep(0.45, 0.85, n.y + (t.a - 0.5) * 1.1);
	vec3 c = COLOR.rgb * (0.72 + (t.b - 0.5) * 2.4 + 0.28 * high);
	ALBEDO = mix(c, vec3(0.045, 0.062, 0.018) * (0.7 + t.a * 0.7), moss * 0.8);
	n = normalize(n + vec3(t.r - 0.5, 0.0, t.g - 0.5) * 0.9);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	AO = mix(0.35, 1.0, high);
	ROUGHNESS = 0.93;
	SPECULAR = 0.25;
}
void light() {
	float a = min(ATTENUATION, LIGHT_IS_DIRECTIONAL ? sun : 1.0);
	DIFFUSE_LIGHT += a * clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * LIGHT_COLOR / PI;
}
"""

func setup(a) -> void:
	area = a
	_seed = int(area.def.seed)
	_patch = FastNoiseLite.new()
	_patch.seed = (_seed ^ 0x51ab) & 0x7FFFFFFF
	_patch.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_patch.frequency = 1.0 / 22.0
	var picture := "res://assets/stage/plants.png"
	if area.hill != null:
		picture = "res://assets/stage/greece.png"
		_fade = 110.0                      # the verge is all there is to see between the trees, so it lasts longer
		wall_mesh = _wall_part(true)
		wall_solid = _wall_part(false)
		wall_mesh.surface_set_material(0, _material(WALL_RIM_SHADER, picture))
		wall_solid.surface_set_material(0, _material(WALL_SOLID_SHADER, picture))
		var corners := PackedVector2Array()
		for i in range(0, WALL_OUTLINE.size(), 2):
			corners.append(Vector2(WALL_OUTLINE[i], WALL_OUTLINE[i + 1]))
		for m in [wall_mesh, wall_solid]:
			(m.surface_get_material(0) as ShaderMaterial).set_shader_parameter("outline", corners)
			(m.surface_get_material(0) as ShaderMaterial).set_shader_parameter("solid", WALL_SOLID)
		arch_mesh = _arch_mesh(false)
		arch_rim = _arch_mesh(true)
		arch_mesh.surface_set_material(0, _material(ARCH_SHADER.replace("discard;", ""), "res://assets/stage/bough.png"))
		arch_rim.surface_set_material(0, _material(ARCH_SHADER, "res://assets/stage/bough.png"))
	plant_mesh = _plant_mesh()
	plant_mesh.surface_set_material(0, _material(PLANT_SHADER, picture))
	(plant_mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("fade", _fade)
	rock_mesh = _rock_mesh()
	rock_mesh.surface_set_material(0, _material(ROCK_SHADER, "res://assets/ground/concrete.png"))
	people_mesh = QuadMesh.new()
	people_mesh.size = Vector2(1.1, 2.2)
	people_mesh.center_offset = Vector3(0.0, 1.1, 0.0)
	people_mesh.material = _material(PEOPLE_SHADER, "res://assets/stage/people.png")
	board_mesh = _board_mesh()
	_plan_crowd()

func _material(code: String, picture: String) -> ShaderMaterial:
	var sh := Shader.new()
	if area.def.snow and code == PLANT_SHADER:
		code = code.replace("vec4 c = texture(tex, UV);", "vec4 c = texture(tex, UV); c.rgb = vec3(0.48,0.35,0.22)*c.g;")
	if area.def.snow and picture.ends_with("boards.png"):
		code = code.replace("ALBEDO = texture(tex, UV).rgb * 0.86;", "ALBEDO = mix(texture(tex, UV).rgb*0.86, vec3(0.8,0.84,0.91), 1.0-smoothstep(0.01,0.045,UV.y));")
	if area.def.snow and code == ROCK_SHADER:
		code = code.replace("ROUGHNESS =", "ALBEDO = mix(ALBEDO,vec3(0.71,0.78,0.85), smoothstep(0.1,0.55,n.y)); ROUGHNESS =")
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("tex", load(picture))
	return m

func _plant_mesh() -> ArrayMesh:
	## Two upright cards crossed at right angles, one metre each way; instances scale them.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for d in [Vector3(0.5, 0, 0), Vector3(0, 0, 0.5)]:
		var q := [[-d, Vector2(0, 1)], [d, Vector2(1, 1)], [d + Vector3.UP, Vector2(1, 0)], [-d + Vector3.UP, Vector2(0, 0)]]
		for i in [0, 2, 1, 0, 3, 2]:
			st.set_normal(Vector3.UP)
			st.set_uv(q[i][1])
			st.add_vertex(q[i][0])
	return st.commit()

func _wall_part(rim: bool) -> ArrayMesh:
	## Both crossed cards' rim, or both solid middles. The shader puts the corners where the picture's outline is;
	## the positions here only tell the renderer how much room a plant takes.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for card in range(2):
		var put := func(i: int, out: float):
			var a: float = TAU * (float(i) + 0.5) / 8.0
			var x: float = signf(cos(a)) * 0.5
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(card, 0))
			st.set_uv2(Vector2(i % 8, out))
			st.add_vertex(Vector3(x if card == 0 else 0.0, 1.0 if sin(a) > 0.0 else 0.0, x if card == 1 else 0.0))
		for i in range(8):
			if rim:
				for c in [[i, 1.0], [i + 1, 1.0], [i + 1, 0.0], [i, 1.0], [i + 1, 0.0], [i, 0.0]]:
					put.call(c[0], c[1])
			elif i > 0 and i < 7:
				for c in [0, i, i + 1]:
					put.call(c, 0.0)
	return st.commit()

func _arch_mesh(rim: bool) -> ArrayMesh:
	## The wood and the solid middles of the leaf clumps, or the clumps' ragged rims (see WALL_OUTLINE).
	## In metres, trunk at the origin, +X = over the road. The lowest leaves over the road hang 6.4 m above the trunk's foot.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var limb := func(path: Array, r0: float, r1: float, sides: int):
		for n in range(path.size() - 1):
			var a: Vector3 = path[n]
			var b: Vector3 = path[n + 1]
			var d := (b - a).normalized()
			var u := d.cross(Vector3.BACK if absf(d.z) < 0.8 else Vector3.RIGHT).normalized()
			var w := d.cross(u)
			var ra: float = lerpf(r0, r1, float(n) / float(path.size() - 1))
			var rb: float = lerpf(r0, r1, float(n + 1) / float(path.size() - 1))
			for i in range(sides):
				var p: Vector3 = u * cos(TAU * i / sides) + w * sin(TAU * i / sides)
				var q: Vector3 = u * cos(TAU * (i + 1) / sides) + w * sin(TAU * (i + 1) / sides)
				var x0: float = float(i) / sides
				var x1: float = float(i + 1) / sides
				for c in [[a + p * ra, p, x0], [b + q * rb, q, x1], [a + q * ra, q, x1], [a + p * ra, p, x0], [b + p * rb, p, x0], [b + q * rb, q, x1]]:
					st.set_normal(c[1])
					st.set_uv(Vector2(c[2], (c[0] as Vector3).y))
					st.set_uv2(Vector2(0, 0))
					st.add_vertex(c[0])
	if not rim:
		limb.call([Vector3(0, -0.6, 0), Vector3(-0.15, 1.6, 0.05), Vector3(0.15, 3.6, 0), Vector3(0.75, 5.4, -0.1)], 0.36, 0.21, 7)
		limb.call([Vector3(0.75, 5.4, -0.1), Vector3(1.9, 6.9, 0.1), Vector3(3.3, 7.8, 0.0), Vector3(4.5, 8.2, 0.2)], 0.19, 0.05, 5)
		limb.call([Vector3(0.6, 5.0, -0.05), Vector3(0.9, 6.6, 0.9), Vector3(1.9, 7.8, 1.8)], 0.11, 0.03, 4)
		limb.call([Vector3(0.7, 5.3, -0.1), Vector3(0.9, 7.0, -1.0), Vector3(2.0, 8.2, -1.7)], 0.11, 0.03, 4)
		limb.call([Vector3(0.3, 4.4, 0), Vector3(-0.5, 6.2, 0.2), Vector3(-1.2, 7.6, 0.1)], 0.12, 0.03, 4)
	var outline := [Vector2(0.919, 0.396), Vector2(0.919, 0.729), Vector2(0.670, 0.978), Vector2(0.246, 0.978), Vector2(0.020, 0.752),
			Vector2(0.020, 0.336), Vector2(0.314, 0.042), Vector2(0.565, 0.042)]
	# [middle, width, height, turned about the upright, tipped back from upright]
	for c in [[Vector3(4.3, 8.0, 0.5), 4.2, 3.2, 0.25, 0.25], [Vector3(3.7, 8.5, -1.2), 4.4, 3.4, -0.45, 0.45], [Vector3(3.4, 8.4, 0.0), 5.0, 4.6, 0.1, 1.25],
			[Vector3(2.6, 8.6, 1.8), 4.8, 4.0, 0.5, 0.15], [Vector3(2.2, 8.8, -2.0), 5.0, 4.2, -0.3, 0.1], [Vector3(1.5, 9.6, 0.1), 5.6, 4.0, 0.15, 0.2],
			[Vector3(1.0, 8.0, 1.1), 4.6, 4.2, 1.1, 0.1], [Vector3(0.3, 7.6, -1.4), 4.8, 4.4, -0.9, 0.1], [Vector3(-0.9, 7.2, 0.3), 5.0, 5.0, 0.2, 0.05],
			[Vector3(0.9, 9.4, 0.0), 5.2, 4.2, 1.6, 0.1], [Vector3(-0.4, 9.2, 1.0), 4.6, 3.8, 0.5, 0.2]]:
		var b := Basis(Vector3.UP, c[3]) * Basis(Vector3.RIGHT, c[4])
		var mid := Vector2(0.63, 0.48)
		for i in range(8):
			var inner := [mid + (outline[i] - mid) * 0.75, mid + (outline[(i + 1) % 8] - mid) * 0.75]
			for o in ([outline[i], outline[(i + 1) % 8], inner[1], outline[i], inner[1], inner[0]] if rim else [mid, inner[0], inner[1]]):
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(o.x, 1.0 - o.y))
				st.set_uv2(Vector2(1, 0))
				st.add_vertex((c[0] as Vector3) + b * Vector3((o.x - 0.5) * float(c[1]), (o.y - 0.5) * float(c[2]), 0.0))
	return st.commit()

func _rock_mesh() -> ArrayMesh:
	## A ball of radius 1 with flat cuts taken off it, so it has faces and edges as broken stone does.
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 11
	ball.rings = 5
	var src := ball.get_mesh_arrays()
	var v: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var cuts: Array = []
	for i in range(13):
		var h := StageForest._hash(i, 7, 97)
		var y: float = lerpf(-0.5, 0.95, StageForest._u(h))
		var a: float = float(i) * 2.4
		cuts.append([Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y)), lerpf(0.66, 0.86, StageForest._u(h >> 6))])
	for i in range(v.size()):
		for c in cuts:
			var over: float = v[i].dot(c[0]) - float(c[1])
			if over > 0.0:
				v[i] -= (c[0] as Vector3) * over
	var idx: PackedInt32Array = src[Mesh.ARRAY_INDEX]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in range(0, idx.size(), 3):
		var n := (v[idx[t + 2]] - v[idx[t]]).cross(v[idx[t + 1]] - v[idx[t]])
		if n.length() < 1e-5:
			continue
		for c in range(3):
			var p := v[idx[t + c]]
			# mostly the flat face's own slope, a little of the ball's, which softens the edges
			st.set_normal((n.normalized() * 0.75 + p.normalized() * 0.25).normalized())
			st.set_color(Color(1, 1, 1, clampf(p.y * 0.8 + 0.35, 0.0, 1.0)))
			st.add_vertex(p)
	return st.commit()

func _board_mesh() -> ArrayMesh:
	## A panel on two legs, foot at the origin, facing +Z. UV picks a quarter of boards.png; the material shifts
	## the panel's picture by the instance's tile, the legs and the back keep the bare wood.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box := func(c: Vector3, h: Vector3):
		for f in [[Vector3.RIGHT, Vector3.UP], [Vector3.UP, Vector3.BACK], [Vector3.BACK, Vector3.RIGHT]]:
			for s in [-1.0, 1.0]:
				var a: Vector3 = f[0] * s
				var b: Vector3 = f[1]
				var n := a.cross(b)
				var face: bool = n.z > 0.5 and h.x > 0.3
				var q := [-a - b, a - b, a + b, -a + b]
				for i in [0, 2, 1, 0, 3, 2]:
					var p: Vector3 = q[i] + n
					st.set_normal(n)
					st.set_color(Color(1.0 if face else 0.0, 0, 0))
					st.set_uv(Vector2(p.x * 0.5 + 0.5, 0.5 - p.y * 0.5) if face else Vector2((p.x + p.z) * 0.2 + 0.5, p.y * 0.5 + 0.5))
					st.add_vertex(c + p * h)
	box.call(Vector3(0, 1.28, 0), Vector3(0.5, 0.5, 0.012))
	for x in [-0.34, 0.34]:
		box.call(Vector3(x, 0.72, -0.045), Vector3(0.03, 1.0, 0.03))
	var m := st.commit()
	m.surface_set_material(0, _material("""
shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
void vertex() {
	float tile = COLOR.r > 0.5 ? floor(INSTANCE_CUSTOM.r + 0.5) : 3.0;
	UV = vec2((UV.x * 0.97 + 0.015 + tile) * 0.25, UV.y);
}
void fragment() {
	ALBEDO = texture(tex, UV).rgb * 0.86;
	ROUGHNESS = 0.6;
	SPECULAR = 0.35;
}
""", "res://assets/stage/boards.png"))
	return m

# ---------------------------------------------------------------- plants and rocks, per chunk

static func _more(h: int, k: int) -> float:
	## Another 0..1 number from the same cell. NOT StageForest._u(h >> k): a hash has 31 bits and _u reads 24, so
	## shifting by more than 7 shrinks the range - _u(h >> 9) never passes 0.25, and no stone here grew big.
	return StageForest._u(StageForest._hash(h, k, 0x2f0b4c47))

func _sample(a: PackedFloat32Array, ax: int, step: float, lx: float, lz: float) -> float:
	## The chunk's own field at (lx, lz) metres from its corner, on the same two triangles per cell that are drawn.
	var fx: float = lx / step
	var fz: float = lz / step
	var i: int = mini(int(fx), ax - 4)
	var j: int = mini(int(fz), ax - 4)
	fx -= float(i)
	fz -= float(j)
	var at: int = (j + 1) * ax + i + 1       # + the one-sample apron
	if fx + fz <= 1.0:
		return a[at] + (a[at + 1] - a[at]) * fx + (a[at + ax] - a[at]) * fz
	var d: float = a[at + ax + 1]
	return d + (a[at + ax] - d) * (1.0 - fx) + (a[at + 1] - d) * (1.0 - fz)

func _open(x: float, z: float, grow := 0.0) -> bool:
	for c in clearings:
		var r: float = c.z + grow
		if (c.x - x) * (c.x - x) + (c.y - z) * (c.y - z) < r * r:
			return true
	return false

func dress(mi: Node3D, h: PackedFloat32Array, e: PackedFloat32Array, ax: int, step: float, o: Vector3, span: float,
		vis: PackedFloat32Array, bank := PackedFloat32Array()) -> PackedVector4Array:
	## Called by StageChunks for each full-detail chunk. Rocks now (few, and the big ones are returned so that the
	## chunk can make them solid); plants on a worker, attached by settle().
	var near := false
	for v in e:
		if v < 20.0:
			near = true
			break
	var solid := PackedVector4Array()
	if not near:
		return solid
	var n: int = ax - 2
	var buf := PackedFloat32Array()
	if area.hill != null:
		solid = _bank_stones(buf, h, e, bank, ax, step, o, span, vis)
	for j in range(int(floor(o.z / ROCK_CELL)), int(floor((o.z + span) / ROCK_CELL)) + 1) if area.hill == null else []:
		for i in range(int(floor(o.x / ROCK_CELL)), int(floor((o.x + span) / ROCK_CELL)) + 1):
			var r1: int = StageForest._hash(i, j, _seed ^ 0x3c6ef35f)
			var x: float = (float(i) + StageForest._u(r1)) * ROCK_CELL - o.x
			var z: float = (float(j) + StageForest._u(r1 >> 7 ^ r1 * 31)) * ROCK_CELL - o.z
			if x < 0.0 or x >= span or z < 0.0 or z >= span:
				continue
			var r2: int = StageForest._hash(i, j, _seed ^ 0x1b873593)
			# stones come in spreads: some banks are full of them, others have none
			if StageForest._u(r2) > 0.22 + 0.7 * smoothstep(-0.1, 0.4, _patch.get_noise_2d((x + o.x) * 0.5, (z + o.z) * 0.5)):
				continue
			var ed: float = _sample(e, ax, step, x, z)
			if ed < 1.7 or ed > 26.0 or _open(x + o.x, z + o.z):
				continue
			var u3: float = _more(r2, 9)
			# nothing that can stop the car stands closer than the trunks do; beside the road there is only rubble
			var r: float = lerpf(0.17, 0.40, u3) if ed < 4.5 else lerpf(0.32, 1.45, pow(u3, 2.2))
			var h3: int = StageForest._hash(i, j, _seed ^ 0x6b43a9b5)
			var b := Basis(Vector3.UP, StageForest._u(h3) * TAU) * Basis(Vector3.RIGHT, (_more(h3, 5) - 0.5) * 0.7)
			b = b * Basis.from_scale(Vector3(r * lerpf(0.9, 1.35, _more(h3, 3)), r * lerpf(0.65, 0.95, _more(h3, 8)), r))
			var at := Vector3(x + o.x, _sample(h, ax, step, x, z) + r * 0.22, z + o.z)
			var g: float = lerpf(0.22, 0.34, _more(h3, 11))
			_put(buf, b, at, Color(g * 1.04, g, g * 0.93), Color(_sun_at(vis, n, step, x, z), 0, 0, 0))
			if r >= SOLID_ROCK:
				solid.append(Vector4(at.x, at.y, at.z, r * 0.85))
	if not buf.is_empty():
		var rocks := _instances(buf, rock_mesh, o, span)
		rocks.name = "Rocks"
		rocks.visibility_range_end = ROCK_RANGE
		rocks.visible = show_rocks
		mi.add_child(rocks)
	var data := {"h": h, "e": e, "ax": ax, "step": step, "o": o, "span": span, "vis": vis, "v": bank, "buf": PackedFloat32Array()}
	_jobs.append({"task": WorkerThreadPool.add_task((_grow if area.hill == null else _grow_verge).bind(data), false, "plants"), "data": data, "mi": mi})
	return solid

static func _put(buf: PackedFloat32Array, b: Basis, at: Vector3, col: Color, custom: Color) -> void:
	buf.append_array([b.x.x, b.y.x, b.z.x, at.x, b.x.y, b.y.y, b.z.y, at.y, b.x.z, b.y.z, b.z.z, at.z,
			col.r, col.g, col.b, 1.0, custom.r, custom.g, custom.b, custom.a])

static func _sun_at(vis: PackedFloat32Array, n: int, step: float, x: float, z: float) -> float:
	if vis.is_empty():
		return 1.0                            # LIVE: the shadow map knows
	return vis[clampi(int(round(z / step)), 0, n - 1) * n + clampi(int(round(x / step)), 0, n - 1)]

func _grow(data: Dictionary) -> void:
	## WORKER THREAD. Reads only `data`, the clearings and the noise, none of which changes while chunks exist.
	var h: PackedFloat32Array = data["h"]
	var e: PackedFloat32Array = data["e"]
	var vis: PackedFloat32Array = data["vis"]
	var ax: int = data["ax"]
	var step: float = data["step"]
	var o: Vector3 = data["o"]
	var span: float = data["span"]
	var buf := PackedFloat32Array()
	for j in range(int(floor(o.z / PLANT_CELL)), int(floor((o.z + span) / PLANT_CELL)) + 1):
		for i in range(int(floor(o.x / PLANT_CELL)), int(floor((o.x + span) / PLANT_CELL)) + 1):
			var r1: int = StageForest._hash(i, j, _seed ^ 0x2545f491)
			var x: float = (float(i) + StageForest._u(r1)) * PLANT_CELL - o.x
			var z: float = (float(j) + StageForest._u(r1 >> 7 ^ r1 * 31)) * PLANT_CELL - o.z
			if x < 0.0 or x >= span or z < 0.0 or z >= span:
				continue
			var ed: float = _sample(e, ax, step, x, z)
			if ed < 0.7 or ed > 20.0:
				continue
			var r2: int = StageForest._hash(i, j, _seed ^ 0x38495ab5)
			var wild: float = _patch.get_noise_2d(x + o.x, z + o.z)       # -1..1: where the verge is mown short or overgrown
			# thin at the gravel's edge, thickest along the foot of the trees, thinning again in their shade
			var dens: float = smoothstep(0.4, 3.5, ed) * (1.0 - 0.72 * smoothstep(7.0, 16.0, ed)) * lerpf(0.30, 0.95, smoothstep(-0.45, 0.35, wild))
			if StageForest._u(r2) > dens:
				continue
			var k: float = _more(r2, 6)
			var tile: int
			if ed < 4.0:
				tile = 1 if k < 0.18 else 6 if k < 0.32 else 5 if k < 0.62 else 0
				if k > 0.90 and wild > 0.1 and ed > 2.0:
					tile = 3
			elif ed < 8.5:
				tile = 5 if k < 0.20 else 0 if k < 0.34 else 6 if k < 0.50 else 4 if k < 0.70 else 2 if k < 0.80 else 7 if k < 0.90 else 3
				if tile == 3 and wild < 0.0:
					tile = 4
			else:
				tile = 2 if k < 0.28 else 7 if k < 0.54 else 4
			var wx: float = x + o.x
			var wz: float = z + o.z
			if _open(wx, wz):                 # people stand here: the grass is short and nothing grows tall
				if (tile != 0 and tile != 5) or k < 0.15:
					continue
			var r3: int = StageForest._hash(i, j, _seed ^ 0x7ed558cc)
			var sc: float = lerpf(0.6, 1.2, StageForest._u(r3))
			var size: Vector2 = PLANTS[tile] * sc
			if ed < 2.2:
				size *= 0.7
			var b := Basis(Vector3.UP, _more(r3, 5) * TAU) * Basis.from_scale(Vector3(size.x, size.y, size.x))
			var val: float = lerpf(0.72, 1.05, _more(r3, 9)) * (1.0 - 0.25 * smoothstep(7.0, 14.0, ed))
			var warm: float = lerpf(0.94, 1.10, _more(r3, 11))
			_put(buf, b, Vector3(wx, _sample(h, ax, step, x, z) - 0.03, wz), Color(val * warm, val, val * 0.92),
					Color(_sun_at(vis, ax - 2, step, x, z), float(tile), _more(r3, 13), 0))
	data["buf"] = buf

func _bank_stones(buf: PackedFloat32Array, h: PackedFloat32Array, e: PackedFloat32Array, v: PackedFloat32Array, ax: int, step: float,
		o: Vector3, span: float, vis: PackedFloat32Array) -> PackedVector4Array:
	## Hillside stages: rubble along the gravel's edge, and stones lying on top of the bank. None in its face (sagi,
	## 2027-01-01: "i think they should only be on top of them"). Those from SOLID_ROCK up are solid.
	var solid := PackedVector4Array()
	var c := 1.25
	for j in range(int(floor(o.z / c)), int(floor((o.z + span) / c)) + 1):
		for i in range(int(floor(o.x / c)), int(floor((o.x + span) / c)) + 1):
			var r1: int = StageForest._hash(i, j, _seed ^ 0x3c6ef35f)
			var x: float = (float(i) + StageForest._u(r1)) * c - o.x
			var z: float = (float(j) + StageForest._u(r1 >> 7 ^ r1 * 31)) * c - o.z
			if x < 0.0 or x >= span or z < 0.0 or z >= span:
				continue
			var ed: float = _sample(e, ax, step, x, z)
			var on_top: bool = ed > 4.5
			if ed < -0.25 or ed > 6.6 or (ed > 1.7 and not on_top):
				continue
			if on_top and _sample(v, ax, step, x, z) < 0.5:
				continue
			var k: float = _more(r1, 3)
			if k > (0.30 if on_top else 0.5 if ed < 1.2 else 0.12):
				continue
			var u3: float = _more(r1, 9)
			var r: float = lerpf(0.16, 0.78, pow(u3, 2.0)) if on_top else lerpf(0.03, 0.11, u3 * u3)
			var b := Basis(Vector3.UP, _more(r1, 6) * TAU) * Basis(Vector3.RIGHT, (_more(r1, 5) - 0.5) * 0.7)
			b = b * Basis.from_scale(Vector3(r * lerpf(0.9, 1.35, _more(r1, 4)), r * lerpf(0.65, 0.95, _more(r1, 8)), r))
			var at := Vector3(x + o.x, _sample(h, ax, step, x, z) + r * 0.15, z + o.z)
			var g: float = lerpf(0.34, 0.50, _more(r1, 11))
			_put(buf, b, at, Color(g * 1.10, g * 0.98, g * 0.82), Color(_sun_at(vis, ax - 2, step, x, z), 0, 0, 0))
			if r >= SOLID_ROCK:
				solid.append(Vector4(at.x, at.y, at.z, r * 0.85))
	return solid

func _grow_verge(data: Dictionary) -> void:
	## WORKER THREAD, as _grow(). Hillside stages: tall grass right up to the gravel and into its edge, a few tufts on
	## the bank. Nothing past the hedge, where nobody can see it. Wide cards, so that a closed verge takes few.
	var h: PackedFloat32Array = data["h"]
	var e: PackedFloat32Array = data["e"]
	var v: PackedFloat32Array = data["v"]
	var vis: PackedFloat32Array = data["vis"]
	var ax: int = data["ax"]
	var step: float = data["step"]
	var o: Vector3 = data["o"]
	var span: float = data["span"]
	var buf := PackedFloat32Array()
	var c := 0.55
	for j in range(int(floor(o.z / c)), int(floor((o.z + span) / c)) + 1):
		for i in range(int(floor(o.x / c)), int(floor((o.x + span) / c)) + 1):
			var r1: int = StageForest._hash(i, j, _seed ^ 0x2545f491)
			var x: float = (float(i) + StageForest._u(r1)) * c - o.x
			var z: float = (float(j) + StageForest._u(r1 >> 7 ^ r1 * 31)) * c - o.z
			if x < 0.0 or x >= span or z < 0.0 or z >= span:
				continue
			var ed: float = _sample(e, ax, step, x, z)
			if ed < 0.1 or ed > 5.2:
				continue
			var bank: float = _sample(v, ax, step, x, z)
			var wild: float = _patch.get_noise_2d(x + o.x, z + o.z)
			var dens: float = lerpf(0.45, 0.85, smoothstep(0.1, 0.9, ed)) * lerpf(0.6, 1.0, smoothstep(-0.5, 0.2, wild))
			if bank > 0.3:
				if ed > 0.7 and ed < 1.6:
					dens *= 0.15               # the ditch
				elif ed >= 1.6 and ed < 4.0:
					dens *= 0.20               # the cut
			elif ed > 3.4:
				dens *= 0.4
			if _more(r1, 2) > dens:
				continue
			var k: float = _more(r1, 6)
			var tile: int = StageArea.Hillside.GOLD if k < 0.42 else StageArea.Hillside.GRASS
			if ed > 1.7 and k > 0.95:
				tile = StageArea.Hillside.SCRUB if k < 0.985 else StageArea.Hillside.BUSH
			var size: Vector2 = StageArea.Hillside.CARDS[tile] * lerpf(0.75, 1.2, _more(r1, 7))
			if tile < 2:
				size *= lerpf(0.5, 1.0, smoothstep(0.1, 1.1, ed))
			var b := Basis(Vector3.UP, _more(r1, 5) * TAU) * Basis.from_scale(Vector3(size.x, size.y, size.x))
			var val: float = lerpf(0.82, 1.10, _more(r1, 9))
			_put(buf, b, Vector3(x + o.x, _sample(h, ax, step, x, z) - 0.05, z + o.z), Color(val * lerpf(1.0, 1.14, _more(r1, 11)), val, val * 0.9),
					Color(_sun_at(vis, ax - 2, step, x, z), float(tile), _more(r1, 13), 0))
	data["buf"] = buf

func _instances(buf: PackedFloat32Array, mesh: Mesh, o: Vector3, span: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = buf.size() / 20
	mm.buffer = buf
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	return mmi

func settle() -> void:
	## Every tick (StageChunks.update): hang up at most one finished chunk of plants.
	for n in range(_jobs.size()):
		var jb: Dictionary = _jobs[n]
		if not WorkerThreadPool.is_task_completed(jb["task"]):
			continue
		WorkerThreadPool.wait_for_task_completion(jb["task"])
		_jobs.remove_at(n)
		var buf: PackedFloat32Array = jb["data"]["buf"]
		if is_instance_valid(jb["mi"]) and not buf.is_empty():
			var p := _instances(buf, plant_mesh, jb["data"]["o"], jb["data"]["span"])
			p.name = "Plants"
			p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# measured to the middle of the chunk, and a plant may stand in its near corner
			p.visibility_range_end = _fade + float(jb["data"]["span"]) * 0.75
			p.visible = show_plants
			(jb["mi"] as Node).add_child(p)
		return

func _exit_tree() -> void:
	for jb in _jobs:
		WorkerThreadPool.wait_for_task_completion(jb["task"])
	_jobs.clear()

func set_shown(plants: bool, rocks: bool) -> void:
	show_plants = plants
	show_rocks = rocks
	if area.chunks == null:
		return
	for mi in area.chunks.get_children():
		for nm in [["Plants", plants], ["Rocks", rocks]]:
			var n := (mi as Node).get_node_or_null(nm[0]) as Node3D
			if n != null:
				n.visible = nm[1]

# ---------------------------------------------------------------- spectators

func _plan_crowd() -> void:
	## People gather where there is something to see and somewhere to stand: at the start, at the finish and at the
	## tightest bends, on whichever side has the higher ground. The outside of a bend is where a car leaves the
	## road, so a group there stands three metres further back.
	var gen: StageGen = area.gen
	var cl := gen.centreline
	sites.clear()
	clearings.clear()
	var picks: Array = [gen.timed_start_s + 9.0, gen.timed_end_s - 6.0]
	var bends: Array = []
	var s: float = gen.timed_start_s + 120.0
	while s < gen.timed_end_s - 120.0:
		bends.append(Vector2(absf(gen.bank_curvature_at(s)), s))
		s += 4.0
	bends.sort_custom(func(a, b): return a.x > b.x if a.x != b.x else a.y < b.y)
	for b in bends:
		if picks.size() >= 11:
			break
		if picks.all(func(p): return absf(float(p) - b.y) > 300.0):
			picks.append(b.y)
	for p in picks:
		var k: float = gen.bank_curvature_at(p)
		var best := {}
		# on a hillside road there is one place to stand, the shelf on the valley side
		for side in [-1.0, 1.0] if area.hill == null else [-area.hill.bank_side(p)]:
			if area.hill != null and side * k < -0.02:
				continue                      # inside a tight bend is where the cars cut in
			var gap: float = TAPE_GAP + (3.0 if side * k > 0.0015 else 0.0) if area.hill == null else 1.7
			var lo := 1e9
			var hi := -1e9
			for ds in [-8.0, 0.0, 8.0]:
				for back in [0.5, 4.0] if area.hill == null else [0.5, 1.8]:
					var at := _beside(p + ds, side, gap + back)
					var rise: float = at.y - (cl.point_at(p + ds)["pos"] as Vector3).y
					lo = minf(lo, rise)
					hi = maxf(hi, rise)
			if lo > -1.2 and hi < 4.0 and (best.is_empty() or lo > float(best["lo"])):
				best = {"s": p, "side": side, "gap": gap, "lo": lo}
		if best.is_empty():
			continue                          # a cutting or a drop on both sides: nobody stands there
		sites.append(best)
		for ds in [-10.0, -3.5, 3.5, 10.0]:
			var c := _beside(p + ds, best["side"], float(best["gap"]) + 1.0)
			clearings.append(Vector3(c.x, c.z, 6.5))

func _beside(s: float, side: float, out: float) -> Vector3:
	## A point on the ground `out` metres outside the road's edge. `side` has the sign of nearest_point's
	## `lateral`, so side * curvature > 0 is the outside of a bend (see StageArea.sample_at).
	var p: Dictionary = area.gen.centreline.point_at(s)
	var pos: Vector3 = p["pos"]
	var hd: Vector2 = p["heading"]
	var w: float = float(p["width"]) * 0.5 + out + (area.hill.apron_at(s, side) if area.hill != null else 0.0)
	var x: float = pos.x + hd.y * side * w
	var z: float = pos.z - hd.x * side * w
	return Vector3(x, area.height_at(x, z), z)

func build_crowd() -> void:
	_crowd = Node3D.new()
	_crowd.name = "Spectators"
	add_child(_crowd)
	for n in range(sites.size()):
		var site: Dictionary = sites[n]
		var rnd := RandomNumberGenerator.new()
		rnd.seed = _seed * 31 + n
		var mid := _beside(site["s"], site["side"], site["gap"])
		var group := Node3D.new()
		group.position = mid
		_crowd.add_child(group)
		var count: int = rnd.randi_range(11, 17)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = people_mesh
		mm.instance_count = count
		var ds := -8.5
		for i in range(count):
			# knots of two to four with gaps between, a few of them a step or two behind
			ds += rnd.randf_range(0.55, 0.8) if rnd.randf() < 0.68 else rnd.randf_range(1.2, 2.4)
			if ds > 8.5:
				ds -= 17.0
			var at := _beside(float(site["s"]) + ds, site["side"], float(site["gap"]) + (0.55 if rnd.randf() < 0.7 else rnd.randf_range(1.3, 2.6)))
			var tall: float = rnd.randf_range(0.95, 1.05)
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(tall, tall, tall)), at - mid))
			mm.set_instance_custom_data(i, Color(float(rnd.randi() % 2), float(rnd.randi() % 8), rnd.randf(), 0.85 if rnd.randf() < 0.45 else 0.0))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.visibility_range_end = 260.0
		group.add_child(mmi)
		group.add_child(_tape(site, mid))

func _tape(site: Dictionary, mid: Vector3) -> MeshInstance3D:
	## Red and white tape on wooden stakes, one mesh. The colours are in the vertices: no picture, one draw call.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color):
		for p in [a, b, c, a, c, d]:
			st.set_color(col)
			st.set_normal(Vector3.UP)
			st.add_vertex(p - mid)
	var stakes := 7
	var tops: Array = []
	for i in range(stakes):
		var foot := _beside(float(site["s"]) + lerpf(-10.5, 10.5, float(i) / float(stakes - 1)), site["side"], site["gap"])
		tops.append(foot + Vector3(0, 0.98, 0))
		for d in [Vector3(0.03, 0, 0), Vector3(0, 0, 0.03)]:
			quad.call(foot - d - Vector3(0, 0.2, 0), foot + d - Vector3(0, 0.2, 0), foot + d + Vector3(0, 1.08, 0), foot - d + Vector3(0, 1.08, 0), Color(0.42, 0.31, 0.20))
	for i in range(stakes - 1):
		var parts := 10
		for j in range(parts):
			var t0: float = float(j) / float(parts)
			var t1: float = float(j + 1) / float(parts)
			var a: Vector3 = (tops[i] as Vector3).lerp(tops[i + 1], t0) - Vector3(0, 0.34 * t0 * (1.0 - t0), 0)      # it sags
			var b: Vector3 = (tops[i] as Vector3).lerp(tops[i + 1], t1) - Vector3(0, 0.34 * t1 * (1.0 - t1), 0)
			quad.call(a - Vector3(0, 0.08, 0), b - Vector3(0, 0.08, 0), b, a, Color(0.80, 0.07, 0.06) if j % 2 == 0 else Color(0.92, 0.92, 0.90))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.6
	mi.mesh.surface_set_material(0, m)
	mi.visibility_range_end = 160.0
	return mi

# ---------------------------------------------------------------- braking boards

static func heavy(note: Dictionary) -> bool:
	if int(note["sev"]) <= 2:
		return true
	for m in note["mods"]:
		if m in ["tightens to hairpin", "tightens to 1", "tightens to 2"]:
			return true
	return false

func place_boards(notes: Array) -> void:
	## 150, 100 and 50 m of road before each bend the co-driver gives a braking word to (PaceNotes._road_book:
	## a speed profile of THIS car on THIS grip, so the boards are where the braking is, and move with it).
	## A board is left out when it would stand before or inside the previous braking bend, where it would be read
	## as that bend's, and before the start line. Only for a hairpin, a 1 or a 2, or a bend that closes to one (sagi, 2027-01-01:
	## "only for turns like hairpins or heavy braking (1-2 or 3 tightens 1/2)"). On the outside of the bend to come, which is where you look.
	boards.clear()
	var clear_from: float = area.gen.timed_start_s + 4.0
	for c in notes:
		if int(c["dir"]) == 0 or not bool(c.get("stop", false)):
			continue
		if not heavy(c):
			clear_from = float(c["s1"])
			continue
		var s0: float = c["s0"]
		if s0 > area.gen.timed_end_s:
			break
		var probe: float = area.gen.bank_curvature_at((s0 + float(c["s1"])) * 0.5)
		var side: float = 1.0 if probe > 0.0 else -1.0
		for m in [150, 100, 50]:
			if s0 - float(m) > clear_from:
				boards.append({"s": s0 - float(m), "m": m, "side": side, "down": 0.0, "fall": Vector3.ZERO})
		clear_from = float(c["s1"])
	if _boards_node == null:
		_boards_node = MultiMeshInstance3D.new()
		_boards_node.name = "Boards"
		add_child(_boards_node)
	_boards_mm = MultiMesh.new()
	_boards_mm.transform_format = MultiMesh.TRANSFORM_3D
	_boards_mm.use_custom_data = true
	_boards_mm.mesh = board_mesh
	_boards_mm.instance_count = boards.size()
	_boards_node.multimesh = _boards_mm
	for i in range(boards.size()):
		var b: Dictionary = boards[i]
		var out := 2.3                                     # just behind the berm
		if area.hill != null and area.hill.up_at(b["s"]) * float(b["side"]) < 0.3:
			out = 0.8                                      # the valley side: in front of the trees
		var at := _beside(b["s"], b["side"], out)
		var hd: Vector2 = area.gen.centreline.point_at(b["s"])["heading"]
		# facing the car that reads it from 30 m back, not square to the road
		var eye: Vector3 = (area.gen.centreline.point_at(float(b["s"]) - 30.0)["pos"] as Vector3) - at
		var to := Vector3(eye.x, 0.0, eye.z).normalized().lerp(Vector3(-hd.x, 0.0, -hd.y), 0.4).normalized()
		b["xf"] = Transform3D(Basis(Vector3.UP.cross(to), Vector3.UP, to) * Basis.from_scale(Vector3.ONE * BOARD_SIZE), at)
		_boards_mm.set_instance_transform(i, b["xf"])
		_boards_mm.set_instance_custom_data(i, Color({150: 0.0, 100: 1.0, 50: 2.0}[b["m"]], 0, 0, 0))

func _physics_process(delta: float) -> void:
	if car == null:
		return
	if bool(car.stage_plants) != show_plants:
		set_shown(bool(car.stage_plants), show_rocks)
	if _boards_node != null:
		_boards_node.visible = bool(car.stage_boards)
	if _crowd != null:
		_crowd.visible = bool(car.stage_spectators)
	# A board is thin wood: it goes over when the car hits it and does not slow it. It stands again once the car
	# is well away (or back at the start), so the next run finds every board up.
	var p: Vector3 = car.global_position
	for i in range(boards.size()):
		var b: Dictionary = boards[i]
		var at: Vector3 = (b["xf"] as Transform3D).origin
		var d2: float = Vector2(at.x - p.x, at.z - p.z).length_squared()
		var down: float = b["down"]
		if down == 0.0:
			if d2 > 16.0 or absf(at.y - p.y) > 3.0 or not _boards_node.visible:
				continue
			var l: Vector3 = car.global_transform.affine_inverse() * at
			if absf(l.x) > 1.25 or absf(l.z) > 2.3:
				continue
			var v: Vector3 = car.linear_velocity
			v.y = 0.0
			b["fall"] = v.normalized() if v.length() > 0.5 else -car.global_basis.z
		elif d2 > 300.0 * 300.0:
			b["down"] = 0.0
			_boards_mm.set_instance_transform(i, b["xf"])
			continue
		elif down >= 1.0:
			continue
		down = minf(down + delta * 4.0, 1.0)
		b["down"] = down
		var axis: Vector3 = Vector3.UP.cross(b["fall"]).normalized()
		_boards_mm.set_instance_transform(i, Transform3D(Basis(axis, down * down * 1.5) * (b["xf"] as Transform3D).basis, at + Vector3(0, 0.04 * down, 0)))

func warm_up() -> Array:
	## One of each, for world.gd's first-frames shader warm-up: drawn as they will be, through a MultiMesh.
	var out: Array = []
	for m in [plant_mesh, rock_mesh, people_mesh, board_mesh] + ([wall_mesh, wall_solid, arch_mesh, arch_rim] if wall_mesh != null else []):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = m != people_mesh and m != board_mesh
		mm.use_custom_data = true
		mm.mesh = m
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D.IDENTITY)
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		out.append(n)
	return out
