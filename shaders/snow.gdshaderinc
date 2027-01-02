uniform sampler2DArray worked : filter_linear, repeat_disable;
uniform vec2 page_centre;
float offset_at(vec2 p) {
	vec2 d = abs(p-page_centre);
	float fade = 1.0-smoothstep(39.0,50.0,max(d.x,d.y));
	if (fade <= 0.0) return 0.0;
	vec2 t = p/6.4;
	vec2 k = mod(floor(t),16.0);
	return textureLod(worked,vec3(fract(t),k.x+16.0*k.y),0.0).r*fade;
}
uniform vec3 depths = vec3(0.035,0.20,0.54);
void vertex() {
	edge_d = UV.x;
	mix_t = UV.y;
	line_d = UV2.x;
	bank = UV2.y;
	up_n = NORMAL;
	float h = mix(depths.x, depths.y, mix_t);
	VERTEX.y += mix(h, depths.z * edge_d, smoothstep(0.0,0.9,edge_d));
	VERTEX.y += offset_at((MODEL_MATRIX*vec4(VERTEX,1.0)).xz);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 p = wpos.xz;
	float grain = vnoise(p*4.7);
	float d = (abs(line_d)-track_pos)/(track_w+0.18*bank);
	float traffic = exp(-d*d)*(1.0-mix_t);
	float r = line_d + 0.06*vnoise(p*0.16);
	float lines = (sin(r*45.0)+sin(r*72.0)+sin(r*105.0))*0.022*(1.0-smoothstep(0.03,0.13,fwidth(r)));
	float wear = (1.0-mix_t)*(1.0-smoothstep(1.6,3.4,abs(line_d)));
	float cut = offset_at(p);
	float relief = cut + -0.022*traffic + lines*wear*0.025 + (grain-0.5)*(0.003+edge_d*0.046);
	vec3 u = dFdx(VERTEX);
	vec3 v = dFdy(VERTEX);
	vec3 a = cross(v,NORMAL);
	vec3 b = cross(NORMAL,u);
	float det = dot(u,a);
	NORMAL = normalize(NORMAL-sign(det)*(a*dFdx(relief)+b*dFdy(relief))/max(abs(det),0.00000001));
	ALBEDO = vec3(0.75,0.81,0.89)*(0.94 + clamp(cut*4.0,-0.24,0.08) + 0.09*grain - 0.18*traffic + lines*wear);
	ROUGHNESS = 0.93-0.19*traffic;
	SPECULAR = 0.35;
}
