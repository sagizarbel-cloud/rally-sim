// DIRT/GRAVEL PARTICLES (2026-12-28): stones and grit, drawn on small cards.
//
// The old ones used the dust plume's soft puff at 7 cm: round, see-through, all one size, so a spray of
// stones read as beads. Here each card is either ONE STONE (a few flat cuts, lit on the sun's side) or a
// PINCH OF GRIT (a dozen specks). Sizes follow broken rock: many small, few large.
// The card is turned along the flight path by the emitter (Y to velocity) and lengthened by how far a stone
// flies while the eye's shutter is open, which is what makes thrown stones look fast rather than floating.
// Unshaded, like every particle here: effects.gd puts the light and the ground's colour into COLOR.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform float streak = 0.1;                    // m: flight during the shutter time, set by effects.gd
uniform float grit_share = 0.42;               // share of the cards that are pinches of grit
uniform vec3 sun_toward = vec3(0.0, 1.0, 0.0);

varying flat vec3 seed;
varying flat vec2 card;                        // width and length in metres
varying flat float turn;
varying flat vec2 sun2;                        // the sun as seen on the card

float h1(float n) { return fract(sin(n * 78.233) * 43758.5453); }

void vertex() {
	float r = fract(INSTANCE_CUSTOM.z);        // the emitter's per-particle random number
	seed = vec3(r, h1(r + 0.13), h1(r + 0.57));
	bool grit = seed.y < grit_share;
	float scale = length(MODEL_MATRIX[0].xyz);
	float d = grit ? scale * mix(2.4, 6.0, seed.z) : scale * mix(0.22, 1.05, pow(seed.z, 2.2));
	card = vec2(d, d + streak * (grit ? 0.0 : 1.0));
	turn = INSTANCE_CUSTOM.x + r * 40.0;
	vec3 x = normalize(MODEL_MATRIX[0].xyz);
	vec3 y = normalize(MODEL_MATRIX[1].xyz);
	sun2 = vec2(dot(sun_toward, x), dot(sun_toward, y));
	VERTEX.xy *= card / scale;
}

void fragment() {
	vec2 q = (UV - 0.5) * card;                // metres on the card
	q.y = -q.y;
	float a = 0.0;
	float light = 1.0;
	if (seed.y < grit_share) {
		// specks in a jittered grid, each row shifted by its own amount so no columns show
		vec2 g = q / card.x * 9.0;
		g.x += 5.0 * h1(floor(g.y) + seed.x * 17.0);
		vec2 c = floor(g);
		float k = h1(dot(c, vec2(7.13, 3.71)) + seed.x * 31.0);
		vec2 o = fract(g) - 0.5 - (vec2(h1(k + 0.3), h1(k + 0.7)) - 0.5) * 0.7;
		float rim = length(UV - 0.5) * 2.0;                               // thinner toward the outside
		float size = 0.05 + 0.13 * h1(k + 0.5);
		float w = fwidth(g.y) * 0.8 + 0.02;
		a = step(0.35 + 0.6 * rim * rim, k) * (1.0 - smoothstep(size - w, size + w, length(o * vec2(1.0, 0.6))));
		light = 0.6 + 0.8 * h1(k + 0.9);
	} else {
		// distance to the path the stone swept while the shutter was open
		float half_path = (card.y - card.x) * 0.5;
		float rad = card.x * 0.5;
		vec2 s = vec2(q.x, q.y - clamp(q.y, -half_path, half_path)) / rad;
		float an = atan(s.y, s.x) + turn;
		float cut = 6.2831853 / (5.0 + floor(seed.z * 3.0));
		float edge = 0.86 / max(cos(mod(an, cut) - cut * 0.5), 0.5) * (0.82 + 0.18 * h1(floor(an / cut) + seed.x * 9.0));
		float r = length(s) / edge;
		float w = max(fwidth(r), 0.02);
		a = 1.0 - smoothstep(1.0 - w, 1.0 + w, r);
		// the share of the shutter time the stone covers this spot: solid in the middle, thin at the ends
		float chord = sqrt(max(rad * rad - q.x * q.x, 0.0));
		float covered = min(q.y + chord, half_path) - max(q.y - chord, -half_path);
		a *= mix(1.0, clamp(covered / max(2.0 * half_path, 1e-4), 0.0, 1.0), smoothstep(0.1, 0.6, half_path / card.x));
		light = 0.72 + 0.5 * dot(s, sun2) + 0.25 * (h1(floor(an / cut) + seed.x) - 0.5);
	}
	// a road's stones are not all one colour, and freshly dug earth is darker than the dry crust
	light *= mix(0.42, 1.25, h1(seed.x * 57.0 + 2.1));
	ALBEDO = COLOR.rgb * clamp(light, 0.16, 1.6);
	ALPHA = a * COLOR.a;
}
