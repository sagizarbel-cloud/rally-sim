shader_type spatial;
render_mode blend_mix, diffuse_burley;
// The worn line on the rally loop (wear.gd): dark packed dirt laid over the road. The loose stones are swept off it,
// so it shows the road's own picture at the same place, at a third of its height.
uniform sampler2D gravel_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
global uniform float ground_detail;   // Tab panel "Ground detail" (world.gd): 0 = plain colours
varying vec2 wxz;

void vertex() {
	wxz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a;
	ROUGHNESS = 1.0;
	if (ground_detail > 0.5) {
		vec3 a = texture(gravel_tex, wxz * 0.25).rgb - 0.5;
		ALBEDO *= 1.0 + a.b * 0.7;
		NORMAL = normalize(NORMAL - (VIEW_MATRIX * vec4(a.r, 0.0, a.g, 0.0)).xyz);
	}
}
