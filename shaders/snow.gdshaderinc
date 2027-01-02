uniform sampler2DArray worked : filter_linear, repeat_disable;
uniform vec2 page_centre;
float offset_at(vec2 p) {
	vec2 d = abs(p-page_centre);
	float fade = 1.0-smoothstep(39.0,50.0,max(d.x,d.y));
	if (fade <= 0.0) return 0.0;
	vec2 t = p/6.4;
	vec2 k = mod(floor(t),16.0);
	return textureLod(worked,vec3((fract(t)*128.0+1.0)/130.0,k.x+16.0*k.y),0.0).r*fade;
}
uniform sampler2D snow_tex : filter_linear_mipmap, repeat_enable;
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
	vec3 tex = texture(snow_tex,p*0.19).rgb;
	float grain = tex.r*0.7 + 0.30*tex.b;
	float d = (abs(line_d)-track_pos)/(track_w+0.18*bank);
	float traffic = exp(-d*d)*(1.0-mix_t);
	float r = line_d + 0.06*vnoise(p*0.16);
	float lines = (sin(r*45.0)+sin(r*72.0)+sin(r*105.0))*0.035*(1.0-smoothstep(0.03,0.13,fwidth(r)));
	float wear = (1.0-mix_t)*(1.0-smoothstep(1.6,3.4,abs(line_d)));
	float cut = offset_at(p);
	float relief = 0.36*cut - 0.022*traffic + lines*wear*0.025 + (tex.r-0.5)*(0.004+edge_d*0.044);
	vec3 u = dFdx(VERTEX);
	vec3 v = dFdy(VERTEX);
	vec3 a = cross(v,NORMAL);
	vec3 b = cross(NORMAL,u);
	float det = dot(u,a);
	NORMAL = normalize(NORMAL-sign(det)*(a*dFdx(relief)+b*dFdy(relief))/max(abs(det),0.00000001));
	ALBEDO = vec3(0.63,0.70,0.80)*(0.94 + clamp(cut*4.0,-0.24,0.08) + 0.12*grain - 0.25*traffic + lines*wear);
	float near_eye = 1.0-smoothstep(4.0,15.0,length(VERTEX));
	ALBEDO += vec3(smoothstep(0.92,1.0,tex.b)*near_eye*0.32);
	ROUGHNESS = 0.93-0.19*traffic;
	SPECULAR = 0.35;
}
