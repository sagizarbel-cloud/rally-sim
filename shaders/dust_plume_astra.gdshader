// DIRT/DUST PLUMES - GPT-6.3 Astra's draft, kept VERBATIM below this header for the 2026-12-21 A/B
// test ([K] in game switches the plume between this and effects.gd's StandardMaterial3D).
// Known differences from the game's material: samples the atlas WITHOUT mipmaps (filter_linear),
// and fog_disabled, so far plumes ignore the scene's aerial fog. Not adopted - a test only.
// Godot 4.4 | GPUParticles3D | centered XY QuadMesh | perspective Camera3D
// Puff opacity in A. Leave a transparent border inside each of the four cells.
shader_type spatial;
render_mode unshaded, fog_disabled, blend_mix, depth_draw_never, skip_vertex_transform;

uniform sampler2D puff_atlas : filter_linear, repeat_disable;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 sun_tint : source_color = vec3(1.0);
uniform float fade_m : hint_range(0.01, 2.0, 0.01) = 0.4;

varying flat vec4 puff_color;
varying flat vec3 depth_params;

void vertex() {
    // Build the quad in view space. Preserve XY scale and particle spin.
    vec2 size_xy = vec2(length(MODELVIEW_MATRIX[0].xyz), length(MODELVIEW_MATRIX[1].xyz));
    float c = cos(INSTANCE_CUSTOM.x);
    float s = sin(INSTANCE_CUSTOM.x);
    vec2 offset = mat2(vec2(c, s), vec2(-s, c)) * (VERTEX.xy * size_xy);
    VERTEX = MODELVIEW_MATRIX[3].xyz + vec3(offset, 0.0);

    // Normalized non-looping frame. At 1.0 stay on bottom right.
    float frame = clamp(floor(INSTANCE_CUSTOM.z * 4.0), 0.0, 3.0);
    vec2 cell = vec2(mod(frame, 2.0), floor(frame * 0.5));
    UV = (UV + cell) * 0.5;
    puff_color = vec4(COLOR.rgb * sun_tint, COLOR.a);

    // For perspective, 1 / positive scene distance = ab.x * sampled_depth + ab.y.
    vec2 ab = vec2(INV_PROJECTION_MATRIX[2].w, INV_PROJECTION_MATRIX[3].w);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
    ab = vec2(2.0 * ab.x, ab.y - ab.x); // NDC z = 2 * sampled_depth - 1
#endif
    // Fold the fade width into both terms. All corners share the same view Z.
    float width_m = max(fade_m, 0.001);
    depth_params = vec3(ab * width_m, VERTEX.z / width_m);
}

void fragment() {
    float d = textureLod(scene_depth, SCREEN_UV, 0.0).r; // One nearest depth sample.
    float mask = texture(puff_atlas, UV).a;             // One bilinear atlas sample.
    float w = d * depth_params.x + depth_params.y;       // One multiply and add.
    float fade = clamp(1.0 / w + depth_params.z, 0.0, 1.0); // Reciprocal, add, clamp.
    ALBEDO = puff_color.rgb;                            // Copy, no RGB arithmetic.
    ALPHA = mask * puff_color.a * fade;                 // Two multiplies, then blending.
}
