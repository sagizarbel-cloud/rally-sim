shader_type spatial;
render_mode cull_disabled, diffuse_burley;               // both sides: no see-through slopes
// The starting map's ground (stage.gd). The colour is the vertex colour it always was (GroundMap.colour_at); this
// adds each surface's relief and light and dark from the pictures of tools/ground_detail/make.py.
// UV.x = how much of the ground is dirt, UV.y = how much is asphalt, the rest is grass (GroundMap.blend_at).
uniform sampler2D gravel_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;     // 4 m
uniform sampler2D verge_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;      // 4 m
uniform sampler2D asphalt_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;    // 2.5 m
global uniform float ground_detail;   // Tab panel "Ground detail" (world.gd): 0 = plain colours
varying vec2 wxz;
// every picture is read twice, the second time turned and larger, so that the tile does not show as a grid
const mat2 TURN = mat2(vec2(-0.31, -1.0), vec2(1.0, -0.31));

void vertex() {
	// authored in sRGB; converted here, not per pixel, so blends between surfaces run as they always did
	COLOR.rgb = mix(pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
	wxz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

vec2 turn_back(vec2 s) {
	return vec2(-s.x * 0.31 - s.y, s.x - s.y * 0.31);
}

void fragment() {
	vec3 c = COLOR.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.5;
	if (ground_detail > 0.5) {
		vec2 p = wxz;
		vec2 q = TURN * p;
		vec2 px = dFdx(p);
		vec2 py = dFdy(p);
		vec2 qx = TURN * px;
		vec2 qy = TURN * py;
		float dirt = clamp(UV.x, 0.0, 1.0);
		float seal = clamp(UV.y, 0.0, 1.0);
		float grass = clamp(1.0 - dirt - seal, 0.0, 1.0);
		float tone = 0.0;
		vec2 slope = vec2(0.0);
		// a pixel pays only for the surfaces it shows; textureGrad because it is read inside a branch
		if (dirt > 0.004) {
			vec4 a = textureGrad(gravel_tex, p * 0.25, px * 0.25, py * 0.25) - 0.5;
			vec4 b = textureGrad(gravel_tex, q * 0.079, qx * 0.079, qy * 0.079) - 0.5;
			tone += dirt * (a.b * 1.9 + b.b * 0.6);
			slope += dirt * (a.rg * 2.76 + turn_back(b.rg) * 1.5);
		}
		if (grass > 0.004) {
			vec4 a = textureGrad(verge_tex, p * 0.25, px * 0.25, py * 0.25) - 0.5;
			vec4 b = textureGrad(verge_tex, q * 0.061, qx * 0.061, qy * 0.061) - 0.5;
			tone += grass * (a.b * 1.6 + b.b * 1.2);
			slope += grass * (a.rg * 3.3 + turn_back(b.rg) * 1.2);
		}
		if (seal > 0.004) {
			vec4 a = textureGrad(asphalt_tex, p * 0.4, px * 0.4, py * 0.4) - 0.5;
			vec4 b = textureGrad(asphalt_tex, q * 0.116, qx * 0.116, qy * 0.116) - 0.5;
			tone += seal * (a.b * 1.5 + b.b * 1.1);
			slope += seal * (a.rg * 1.2 + turn_back(b.rg) * 0.36);
			ROUGHNESS = 1.0 - seal * (0.1 + a.a * 0.15);      // chipping tops are worn smoother
		}
		c *= 1.0 + tone;
		NORMAL = normalize(NORMAL - (VIEW_MATRIX * vec4(slope.x, 0.0, slope.y, 0.0)).xyz);
	}
	ALBEDO = c;
}
