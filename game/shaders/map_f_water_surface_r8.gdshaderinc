// Shared opaque-water fragment helpers. No tangent basis or depth sampling.
uniform float normal_strength : hint_range(0.0, 0.25) = 0.10;
uniform bool shore_enabled = false;
uniform sampler2D shore_distance : filter_linear, repeat_disable;
uniform vec4 shore_domain = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec2 shore_texture_size = vec2(160.0);
varying vec2 water_local_xz;

// Red is the nearest ACTUAL polygon-edge distance / the authored shore width.
// The rectangle only maps local coordinates into the cached distance image.
float r8_shore_distance() {
    if (!shore_enabled) { return 1.0; }
    vec2 uv = clamp((water_local_xz - shore_domain.xy) / shore_domain.zw,
                    vec2(0.0), vec2(1.0));
    uv = (uv * (shore_texture_size - vec2(1.0)) + vec2(0.5)) / shore_texture_size;
    return texture(shore_distance, uv).r;
}

// Analytical gradient of the same two low-frequency waves used for the tone.
// Per-wave fwidth attenuation prevents unresolved waves becoming bright dots.
void r8_waves(vec2 p, float time_phase, float view_distance,
              out float wave, out vec2 gradient) {
    vec2 direction_a = normalize(vec2(0.94, 0.34));
    vec2 direction_b = normalize(vec2(-0.45, 0.89));
    float phase_a = dot(p, direction_a) * 1.15 - time_phase * 0.32;
    float phase_b = dot(p, direction_b) * 1.75 + time_phase * 0.21;
    float distance_fade = 1.0 - smoothstep(45.0, 180.0, view_distance);
    float fade_a = (1.0 - smoothstep(0.7, 2.2, fwidth(phase_a))) * distance_fade;
    float fade_b = (1.0 - smoothstep(0.7, 2.2, fwidth(phase_b))) * distance_fade;
    wave = 0.62 * sin(phase_a) * fade_a + 0.38 * sin(phase_b) * fade_b;
    gradient = 0.62 * 1.15 * direction_a * cos(phase_a) * fade_a
             + 0.38 * 1.75 * direction_b * cos(phase_b) * fade_b;
}

vec3 r8_view_normal(vec3 original_view_normal, vec2 gradient, float shore,
                    mat3 inverse_view, mat3 view) {
    vec3 original_world = normalize(inverse_view * original_view_normal);
    // Closed volumes retain their vertical side and bottom normals.
    float top_face = smoothstep(0.45, 0.92, original_world.y);
    float amplitude = normal_strength * top_face * mix(1.0, 0.42, shore);
    vec3 perturbed_world = normalize(original_world - vec3(gradient.x, 0.0, gradient.y) * amplitude);
    return normalize(view * perturbed_world);
}
