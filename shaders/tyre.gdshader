shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// The wheel's rubber. An intact tyre is drawn exactly as modelled. A tyre that has lost air is
// pressed flat by the ROAD: the tread stops at the real ground plane, the sidewall between tread and
// rim keeps its length, so whatever height it loses it has to push out sideways as a bulge.
// Nothing here is animated: the wheel turns, the ground plane is handed over in the wheel's own frame
// every tick, so the flat stays at the bottom while the rubber rolls through it.
//
// Wheel frame: axle along Y, centre at the origin (car_model_import.gd wheel_mesh).

instance uniform vec4 tyre_ground = vec4(0.0, 0.0, 0.0, 10.0);  // xyz road normal, w height of the wheel centre over the road
instance uniform float tyre_shift = 0.0;                        // m the tread is dragged along the axle by cornering

uniform vec3 tint : source_color = vec3(1.0);
uniform bool vertex_colour = true;
uniform float roughness = 0.71;
uniform float radius = 0.34;       // tread
uniform float bead = 0.231;        // where the rubber leaves the rim
uniform float half_width = 0.13;

const float EDGE = 0.014;          // m, how softly the belt bends into the flat

vec3 press(vec3 p) {
	float r = length(p.xz);
	if (r <= bead) {
		return p;
	}
	vec2 dir = p.xz / r;
	float down = -dot(dir, tyre_ground.xz);              // 1 straight at the road, 0 level with the hub
	if (down < 0.05) {
		return p;
	}
	// distance from the axle to the road along this spoke, then a soft minimum with the round tyre
	float road = (tyre_ground.w + p.y * tyre_ground.y) / down;
	float lost = radius - road;
	float squash = 0.5 * (lost + sqrt(lost * lost + 4.0 * EDGE * EDGE));
	// the soft minimum has a small tail far from the patch: fade it out so the crown stays round
	squash *= smoothstep(-0.10, -0.01, lost);
	float height = radius - bead;
	squash = min(squash, height * 0.95);
	float t = (r - bead) / height;                       // 0 at the rim, 1 at the tread
	float left = 1.0 - squash / height;                  // share of the sidewall's height that remains
	// a sidewall of fixed length squeezed to `left` of its height bows out like a shallow arch
	float bow = 0.75 * height * sqrt(max(1.0 - left * left, 0.0));
	float side = smoothstep(0.35, 0.85, abs(p.y) / half_width) * sign(p.y);
	vec3 q = p;
	q.xz = dir * (r - squash * t);
	q.y += side * bow * sin(PI * clamp(pow(t, 1.3), 0.0, 1.0)) + tyre_shift * t * (squash / height);
	return q;
}

void vertex() {
	if (tyre_ground.w < radius) {
		vec3 n = NORMAL;
		vec3 a = normalize(abs(n.y) < 0.9 ? cross(n, vec3(0.0, 1.0, 0.0)) : cross(n, vec3(1.0, 0.0, 0.0)));
		vec3 b = cross(n, a);
		vec3 p = press(VERTEX);
		vec3 pa = press(VERTEX + a * 0.004) - p;
		vec3 pb = press(VERTEX + b * 0.004) - p;
		vec3 nn = cross(pa, pb);
		if (dot(nn, nn) > 1e-14) {
			NORMAL = normalize(nn);
		}
		VERTEX = p;
	}
}

void fragment() {
	ALBEDO = vertex_colour ? COLOR.rgb * tint : tint;
	ROUGHNESS = roughness;
	METALLIC = 0.0;
}
