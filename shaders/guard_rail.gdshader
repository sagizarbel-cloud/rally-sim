shader_type spatial;
render_mode diffuse_burley;            // as the plain materials these replaced were lit
// The guard rail's beam (stage.gd): a flat box, lit as the pressed W of a real one. The profile is a formula, not a
// picture, because it only changes up the beam.
uniform vec3 col : source_color = vec3(0.72, 0.74, 0.76);
global uniform float ground_detail;   // Tab panel "Ground detail" (world.gd): 0 = plain colours
varying float up;                     // -0.5 at the bottom edge, 0.5 at the top
varying float face;                      // 1 on the two long faces

void vertex() {
	up = VERTEX.y;
	face = step(0.5, abs(NORMAL.z));
}

void fragment() {
	ALBEDO = col;
	METALLIC = 0.6;
	ROUGHNESS = 0.4;
	if (ground_detail > 0.5 && face > 0.5) {
		// two waves over the beam's height, 8 cm deep on 31 cm: steepest slope about 1.5, eased for a box with no real depth
		float slope = 0.9 * sin(up * 12.566);
		NORMAL = normalize(NORMAL - normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz) * slope);
	}
}
