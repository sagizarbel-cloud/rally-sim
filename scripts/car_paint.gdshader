shader_type spatial;
render_mode cull_disabled;

// CAR PAINT as it is built: a base coat of blue pigment and mica flakes under a clear lacquer.
//   lacquer   a colourless mirror. It reflects little head on and nearly everything at a glancing
//             angle (Fresnel), which is what draws the light line along a real car's shoulder.
//   flakes    small tinted mirrors lying roughly flat: bright toward the light, dark away from it.
//   pigment   plain matt colour underneath.
//   stickers  matt film under the same lacquer, no flakes.
//
// WHAT IT MIRRORS. The engine's sky reflection knows the sky and nothing else, so the flanks of the
// car used to mirror open sky where a real car mirrors ground, hedge and its own shadow. Those are
// worked out here from where the mirrored ray goes: up past the tree tops it is the engine's sky,
// into the trees it is dark green, below the horizon it is the ground, in the car's own shadow where
// the ray toward the sun passes through the car's boxes (the same boxes as StageChunks.CAR_GLSL).
// The trees stand still in the world, so their reflection runs along the body as the car drives.

uniform vec4 paint : source_color = vec4(0.02, 0.24, 0.56, 1.0);
uniform sampler2D sheet : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_transparent;
uniform float flake_share = 0.55;       // how much of the base coat's light comes off flakes
uniform float flake_spread = 0.42;      // roughness of the flake lobe
uniform float flake_gain = 1.5;         // flakes are little mirrors: they send back more of the light than the pigment does
uniform float lacquer_rough = 0.05;
uniform float env = 1.0;                // 1 = mirrors its surroundings, 0 = sky only

// fed by car_paint.gd (linear light, already lit)
uniform vec3 ground_lit = vec3(0.2);    // sunlit ground
uniform vec3 ground_shade = vec3(0.06); // the same ground with the sun taken away
uniform vec3 trees_lit = vec3(0.03, 0.05, 0.02);
uniform vec3 sky_top = vec3(0.1, 0.2, 0.7);
uniform vec3 sky_low = vec3(0.5, 0.6, 0.9);
uniform vec3 sun_toward = vec3(0.0, 1.0, 0.0);
uniform float sky_gain = 0.52;          // the engine scales its sky reflection by this; the rest must match
uniform float tree_h = 1.5;             // m: height of what stands beside the road
uniform float tree_d = 12.0;            // m: how far away it stands
uniform float ground_y = 0.0;           // m, world: the ground under the car

varying vec3 wpos;
varying vec3 flake_col;                 // fragment() -> light()

float hash1(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float noise1(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash1(i), hash1(i + vec2(1.0, 0.0)), f.x), mix(hash1(i + vec2(0.0, 1.0)), hash1(i + vec2(1.0, 1.0)), f.x), f.y);
}
float box_path(vec3 o, vec3 d, vec3 lo, vec3 hi) {
	vec3 inv = 1.0 / (d + vec3(1e-6));
	vec3 a = (lo - o) * inv;
	vec3 b = (hi - o) * inv;
	vec3 n = min(a, b);
	vec3 f = max(a, b);
	return min(min(f.x, f.y), f.z) - max(max(n.x, n.y), max(n.z, 0.0));
}
float ggx(float nh, float a) { float a2 = a * a; float d = nh * nh * (a2 - 1.0) + 1.0; return a2 / (PI * d * d); }

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 s = texture(sheet, UV);
	float film = s.a;
	ALBEDO = mix(paint.rgb * (1.0 - flake_share), s.rgb, film);
	flake_col = paint.rgb * (flake_gain * flake_share * (1.0 - film));
	METALLIC = 0.0;
	ROUGHNESS = lacquer_rough;
	SPECULAR = 0.5;

	vec3 r = normalize((INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz);
	mat3 to_car = transpose(mat3(normalize(MODEL_MATRIX[0].xyz), normalize(MODEL_MATRIX[1].xyz), normalize(MODEL_MATRIX[2].xyz)));

	// ground: where the mirrored ray lands, and whether the car keeps the sun off that spot
	float t = clamp((wpos.y - ground_y) / max(-r.y, 0.02), 0.0, 40.0);
	vec3 hit = wpos + r * t;
	vec3 o = to_car * (hit - MODEL_MATRIX[3].xyz);
	vec3 d = to_car * sun_toward;
	float inside = max(box_path(o, d, vec3(-0.88, -0.25, -2.1), vec3(0.88, 0.32, 2.1)), box_path(o, d, vec3(-0.7, 0.3, -0.65), vec3(0.7, 0.98, 1.3)));
	float shade = smoothstep(-0.10, 0.25, inside);
	float near = length(max(abs(o.xz) - vec2(0.75, 1.95), 0.0));      // the ground right beside the car sees half the sky at most
	vec3 ground = mix(ground_lit, ground_shade, shade) * mix(0.35, 1.0, smoothstep(0.0, 1.2, near));

	// trees: a ragged edge standing still in the world
	float flat_len = max(length(r.xz), 0.05);
	vec2 at = wpos.xz + r.xz / flat_len * tree_d;
	float top = tree_h * (0.45 + 0.75 * noise1(at * 0.45) + 0.25 * noise1(at * 1.7));
	float up = wpos.y - ground_y + r.y / flat_len * tree_d;
	float soft = 0.05 * tree_d + 0.03 * tree_h;
	float is_tree = 1.0 - smoothstep(top - soft, top + soft, up);
	float is_ground = 1.0 - smoothstep(-0.05, 0.03, r.y);
	vec3 low = mix(trees_lit * (0.7 + 0.6 * noise1(at * 0.9 + 7.0)), ground, is_ground);
	float blocked = max(is_tree, is_ground) * env;
	RADIANCE = vec4(low * sky_gain, blocked);

	// flakes mirror the same surroundings, only blurred over a wide cone
	float tree_el = tree_h * 0.8 / tree_d;
	float open = smoothstep(tree_el * env - 0.45, tree_el * env + 0.45, r.y / flat_len * 0.8);
	vec3 wide = mix(mix(ground, trees_lit, smoothstep(-0.35, 0.1, r.y) * env), mix(sky_low, sky_top, clamp(r.y, 0.0, 1.0)), open);
	float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float lacquer = 0.04 + 0.96 * pow(1.0 - nv, 5.0);
	EMISSION = flake_col * wide * ((1.0 - lacquer) * sky_gain);
}

void light() {
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	if (nl > 0.0) {
		vec3 h = normalize(LIGHT + VIEW);
		float nh = clamp(dot(NORMAL, h), 0.0, 1.0);
		float nv = clamp(dot(NORMAL, VIEW), 0.02, 1.0);
		float lh = clamp(dot(LIGHT, h), 0.0, 1.0);
		vec3 e = LIGHT_COLOR * ATTENUATION * nl;
		float f = 0.04 + 0.96 * pow(1.0 - lh, 5.0);
		DIFFUSE_LIGHT += e / PI * (1.0 - f);
		float vis = 0.25 / max(nl * nv, 0.08);
		// the lacquer's own sun: a little wider than the sky mirror, so it does not sparkle between pixels
		float coat = ggx(nh, 0.012 + lacquer_rough * lacquer_rough) * f * vis;
		// flakes are seen through the lacquer twice; the pigment they sit in tints them
		vec3 fl = flake_col * ggx(nh, flake_spread * flake_spread) * vis * (1.0 - f);
		SPECULAR_LIGHT += e * (vec3(min(coat, 60.0)) + fl);
	}
}
