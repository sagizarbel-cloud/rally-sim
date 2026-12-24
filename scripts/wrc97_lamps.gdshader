shader_type spatial;
render_mode cull_disabled;

// Only the WRC97 Lights surface uses this material. The mesh is in car space.
// Classify at vertices so the marker and badge never borrow a lamp's glow.
uniform float night = 0.0;
uniform float stop_light = 0.0;
varying vec3 lamp;

void vertex() {
    lamp = vec3(0.0);
    if (VERTEX.z < -1.85 && abs(VERTEX.x) > 0.30 && COLOR.b > COLOR.r) {
        lamp.x = (VERTEX.y < 0.09 ? 0.88 : 1.0) * (0.32 + COLOR.g);
    }
    if (VERTEX.z > 1.84 && COLOR.r > 0.12 && COLOR.g < 0.04 && COLOR.b < 0.05) {
        lamp.y = COLOR.r;
        lamp.z = VERTEX.y > 0.285 ? COLOR.r : 0.0;
    }
}

void fragment() {
    ALBEDO = COLOR.rgb;
    METALLIC = 0.29;
    ROUGHNESS = 0.195;
    vec3 head = vec3(1.0, 0.875, 0.675) * (night * lamp.x * 3.2);
    vec3 tail = vec3(1.0, 0.008, 0.002) * (night * lamp.y * 1.55 + stop_light * lamp.z * 6.5);
    EMISSION = head + tail;
}
