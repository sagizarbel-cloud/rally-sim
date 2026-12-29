shader_type spatial;
render_mode diffuse_burley;            // as the plain materials these replaced were lit
// Round props (scripts/surfaces.gd): trunks, crowns, posts. A colour with relief from a tiling picture made by
// tools/ground_detail/make.py (RG slope, B light and dark), read along the three axes of the mesh's own space.
uniform sampler2D tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform vec3 col : source_color = vec3(0.4);
uniform float per_metre = 0.25;
uniform float slope_max = 0.6;
uniform float relief = 1.0;
uniform float rough = 1.0;
global uniform float ground_detail;   // Tab panel "Ground detail" (world.gd): 0 = plain colours
varying vec3 lp;
varying vec3 ln;

void vertex() {
	// in metres: the distance posts are one unit-high mesh stretched per instance
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	lp = VERTEX * size;
	ln = NORMAL;
}

void fragment() {
	ALBEDO = col * COLOR.rgb;                   // white unless the instances carry their own colour
	ROUGHNESS = rough;
	SPECULAR = 0.5;
	if (ground_detail > 0.5) {
		vec3 w = pow(abs(normalize(ln)), vec3(4.0));
		w /= w.x + w.y + w.z;
		vec3 q = lp * per_metre;
		vec3 tx = texture(tex, q.zy).rgb;
		vec3 ty = texture(tex, q.xz + 0.37).rgb;
		vec3 tz = texture(tex, q.xy + 0.71).rgb;
		ALBEDO *= 1.0 + (tx.b * w.x + ty.b * w.y + tz.b * w.z - 0.5) * 1.6 * relief;
		vec3 slope = vec3(0.0, tx.g - 0.5, tx.r - 0.5) * w.x + vec3(ty.r - 0.5, 0.0, ty.g - 0.5) * w.y
				+ vec3(tz.r - 0.5, tz.g - 0.5, 0.0) * w.z;
		mat3 axes = mat3(normalize(MODEL_MATRIX[0].xyz), normalize(MODEL_MATRIX[1].xyz), normalize(MODEL_MATRIX[2].xyz));
		NORMAL = normalize(NORMAL - (VIEW_MATRIX * vec4(axes * slope * 2.0 * slope_max * relief, 0.0)).xyz);
	}
}
