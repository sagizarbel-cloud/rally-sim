// DIRT/DUST PLUMES - the game's own plume material as a shader (2026-12-22).
//
// It draws exactly what effects.gd's StandardMaterial3D drew (unshaded, particle billboard with
// keep-scale, 2x2 non-looping atlas frames, vertex colour x atlas, alpha blend, 0.5 m soft ground
// fade - the same lines Godot 4.4 generates for that material), with ONE change: the FOG.
//
// Why. The M1 plume bench (CHANGELOG 2026-12-21) found the big plumes cost +10.0 ms on the
// StandardMaterial3D and +4.4 ms on GPT-6.3 Astra's shader, and that the whole gap was fog: Godot
// runs its fog for EVERY PIXEL of every puff - a blurred sky-cubemap read for aerial perspective, a
// loop over the lights for sun scatter, an exp() - and a 10x puff is up to 20 m across. Astra's
// shader got its speed by switching fog off, which leaves far plumes un-hazed.
//
// Here the same fog sum is worked out ONCE PER PUFF, at its centre, in vertex(), and handed to the
// engine through FOG. With the scene's density (0.0011 /m) the haze changes by under 2% across a
// 20 m puff, so per pixel and per puff look the same while the per-pixel cost is gone. The sky
// cubemap is not readable from a material, so aerial perspective mixes toward `sky_col`, which
// effects.gd sets from the sky's own top/horizon colours - the fog reads the most-blurred cubemap
// mips at plume distances anyway, which is close to that average.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

uniform sampler2D puff_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_texture : hint_depth_texture, filter_linear_mipmap, repeat_disable;
uniform float proximity_fade_distance = 0.5;
// Fog, mirrored from the Environment and the sun by effects.gd every frame.
uniform float fog_density = 0.0;            // 0 = the scene has fog off
uniform float fog_begin = 0.0;              // depth fog (close_fog.gd): starts here...
uniform float fog_end = 0.0;                // ...full here; 0 = exponential fog
uniform vec3 fog_light = vec3(0.0);         // fog_light_color * fog_light_energy
uniform float fog_aerial = 0.0;             // fog_aerial_perspective
uniform vec3 sky_col = vec3(0.0);           // stands in for the blurred sky cubemap (see above)
uniform float fog_scatter = 0.0;            // fog_sun_scatter
uniform vec3 sun_toward = vec3(0.0, 1.0, 0.0);  // world direction TO the sun
uniform vec3 sun_light = vec3(0.0);         // light_color * light_energy
// Chase camera facing forward only (effects.gd sets chase_trim; every other view leaves it 0): the
// widest a puff may be drawn, by its distance ahead of the camera. The car drives away from its dust,
// so the camera 4 m behind it flies through puffs that are already up to 13 m wide; each fills the
// whole screen. Capped at near_share x distance, a 13 m puff is back to full size 9 m ahead.
uniform float chase_trim = 0.0;             // 0 = full size, 1 = capped
uniform float near_share = 1.4;

varying vec4 puff_fog;

void vertex() {
	// Billboard Mode: Particles (Godot 4.4's generated code)
	mat4 mat_world = mat4(
			normalize(INV_VIEW_MATRIX[0]),
			normalize(INV_VIEW_MATRIX[1]),
			normalize(INV_VIEW_MATRIX[2]),
			MODEL_MATRIX[3]);
	mat_world = mat_world * mat4(
			vec4(cos(INSTANCE_CUSTOM.x), -sin(INSTANCE_CUSTOM.x), 0.0, 0.0),
			vec4(sin(INSTANCE_CUSTOM.x), cos(INSTANCE_CUSTOM.x), 0.0, 0.0),
			vec4(0.0, 0.0, 1.0, 0.0),
			vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat_world;
	float ahead = -(VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).z;
	float cap = near_share * max(ahead, 0.0);
	float width = length(MODEL_MATRIX[0].xyz);
	VERTEX *= mix(1.0, min(1.0, cap / max(width, 0.001)), chase_trim);
	// Billboard Keep Scale: Enabled
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
			vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
			vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
			vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	// 2x2 atlas, not looping: INSTANCE_CUSTOM.z is the particle's random anim_offset
	float particle_frame = clamp(floor(INSTANCE_CUSTOM.z * 4.0), 0.0, 3.0);
	UV /= vec2(2.0, 2.0);
	UV += vec2(mod(particle_frame, 2.0) / 2.0, floor((particle_frame + 0.5) / 2.0) / 2.0);

	// Godot's fog_process(), once, at the puff's centre.
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec3 to_puff = centre - CAMERA_POSITION_WORLD;
	float dist = length(to_puff);
	vec3 col = mix(fog_light, sky_col, fog_aerial);
	col += sun_light * pow(max(dot(to_puff / max(dist, 0.001), sun_toward), 0.0), 8.0) * fog_scatter;
	float amount = 1.0 - exp(min(0.0, -dist * fog_density));
	if (fog_end > 0.0) {
		amount = smoothstep(fog_begin, fog_end, dist) * fog_density;
	}
	puff_fog = vec4(col, amount);
}

void fragment() {
	vec4 albedo_tex = texture(puff_atlas, UV) * COLOR;
	ALBEDO = albedo_tex.rgb;
	ALPHA = albedo_tex.a;
	// Proximity Fade: Enabled (Godot 4.4's generated code)
	float proximity_depth_tex = textureLod(depth_texture, SCREEN_UV, 0.0).r;
	vec4 proximity_view_pos = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, proximity_depth_tex, 1.0);
	proximity_view_pos.xyz /= proximity_view_pos.w;
	ALPHA *= clamp(1.0 - smoothstep(proximity_view_pos.z + proximity_fade_distance, proximity_view_pos.z, VERTEX.z), 0.0, 1.0);
	FOG = puff_fog;
}
