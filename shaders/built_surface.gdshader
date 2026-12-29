shader_type spatial;
render_mode diffuse_burley;            // as the plain materials these replaced were lit
// The tunnel and the pad in front of it (area_manager.gd), the drag strip (stage.gd): one flat colour, with relief from a tiling
// picture made by tools/ground_detail/make.py. RG slope (the normal map), B light and dark, A height.
// Placed by the mesh's own metres, on the two axes the face lies along, so boxes need no UVs or tangents.
uniform sampler2D tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform vec3 col : source_color = vec3(0.4);
uniform float per_metre = 0.25;      // 1 / the metres one tile of the picture covers
uniform float rough = 0.95;
uniform float slope_max = 0.6;       // the steepest slope the picture holds (the last number of its save() in make.py)
uniform float wide = 1.0;            // the second, wider reading: 1 for asphalt, 0 for concrete (it would turn the joints askew)
global uniform float ground_detail;   // Tab panel "Ground detail" (world.gd): 0 = plain colours
varying vec3 lp;
varying flat vec3 au;                // the face's two axes, in the mesh's own space
varying flat vec3 av;

void vertex() {
	lp = VERTEX;
	vec3 n = abs(NORMAL);
	au = vec3(1.0, 0.0, 0.0);
	av = vec3(0.0, 0.0, 1.0);                                // floor and ceiling
	if (n.x > n.y && n.x > n.z) { au = vec3(0.0, 0.0, 1.0); av = vec3(0.0, 1.0, 0.0); }   // side walls
	else if (n.z > n.y) { av = vec3(0.0, 1.0, 0.0); }        // the face over the mouth
}

void fragment() {
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.5;
	if (ground_detail > 0.5) {
		vec2 p = vec2(dot(lp, au), dot(lp, av));
		vec4 a = texture(tex, p * per_metre);
		// a second reading, turned and 3.5 times larger, so that the tile does not show as a grid
		vec4 b = vec4(0.5);
		if (wide > 0.0) {
			b = texture(tex, vec2(p.y - p.x * 0.31, -p.x - p.y * 0.31) * per_metre * 0.29);
		}
		ALBEDO *= 1.0 + (a.b - 0.5) * 1.5 + (b.b - 0.5) * 1.1;
		vec2 s2 = b.rg - 0.5;
		vec2 slope = ((a.rg - 0.5) * 2.0 + vec2(-s2.x * 0.31 - s2.y, s2.x - s2.y * 0.31) * 0.6) * slope_max;
		NORMAL = normalize(NORMAL - (VIEW_MATRIX * MODEL_MATRIX * vec4(au * slope.x + av * slope.y, 0.0)).xyz);
		ROUGHNESS = rough + (0.5 - a.a) * 0.15;
	}
}
