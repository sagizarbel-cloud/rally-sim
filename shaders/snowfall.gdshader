shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform mat4 car_inv;
uniform vec3 velocity;
uniform float daylight;
varying float brightness;
varying float glint;

// Periodic world volume. Moving the window only wraps flakes at its
// faded boundary. Use the same world positions in the rear-view mirror.
void vertex() {
	vec3 seed = INSTANCE_CUSTOM.xyz;
	vec3 wind = vec3(0.54+seed.x*0.28,-0.85-0.85*seed.y,0.32);
	vec3 span = vec3(50.0,10.0,50.0);
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec3 rel = mod(seed*span+wind*TIME-centre+span*0.5,span)-span*0.5;
	vec3 world = centre+rel;
	vec3 local = (car_inv*vec4(world,1.0)).xyz;
	float z = -local.z-2.185;
	// Twin 22 degree beams, 3.3 degrees toe out, 2.1 down.
	vec2 axis = vec2(abs(local.x)-0.51-z*0.058,local.y-0.203+z*0.037);
	float beam = (1.0-smoothstep(0.08,0.404,length(axis)/max(z,0.001)))*smoothstep(0.0,1.5,z);
	float cabin = step(1.0,max(max(abs(local.x)/1.05,abs(local.z)/2.35),abs(local.y-0.4)/0.91));
	vec3 view = (VIEW_MATRIX*vec4(world,1.0)).xyz;
	float dist = length(view);
	float fade = smoothstep(1.9,4.3,dist)*(1.0-smoothstep(17.0,24.9,dist));
	brightness = fade*cabin*mix(0.022+beam*1.15,0.6,daylight);
	glint = beam*(1.0-daylight);
	vec3 motion = (VIEW_MATRIX*vec4(wind-velocity,0.0)).xyz;
	vec2 tangent = motion.xy-motion.z*view.xy/min(-0.2,view.z);
	float speed = length(tangent);
	vec2 along = tangent/max(0.001,speed);
	float size = (0.018+0.031*seed.z)*clamp(dist/7.0,0.65,1.6);
	// Apparent motion during a short exposure, limited for readability.
	view.xy += vec2(-along.y,along.x)*VERTEX.x*size + along*VERTEX.y*(size+min(0.42,speed*0.021));
	POSITION = PROJECTION_MATRIX*vec4(view,1.0);
}
void fragment() {
	vec2 q = UV*2.0-1.0;
	// Flakes in the beam sit closer to the lamp than the road behind them.
	ALBEDO = vec3(0.90,0.94,1.0)*(1.0+1.3*glint);
	ALPHA = brightness*(1.0-smoothstep(0.08,1.0,dot(q,q)));
}
