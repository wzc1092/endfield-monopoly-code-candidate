// R8 opaque water: low-frequency directional light response and real-boundary tone.
shader_type spatial;
render_mode cull_back;

uniform vec4 base_color : source_color = vec4(0.26, 0.50, 0.48, 1.0);
uniform vec4 deep_color : source_color = vec4(0.16, 0.34, 0.34, 1.0);
uniform float ripple_strength : hint_range(0.0, 1.0) = 0.3;
uniform float ripple_speed : hint_range(0.0, 2.0) = 0.22;
uniform float broad_scale : hint_range(0.1, 1.0) = 1.0;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.36;
uniform float specular_value : hint_range(0.0, 1.0) = 0.38;
varying vec2 world_xz;
#include "res://shaders/map_f_water_surface_r8.gdshaderinc"

void vertex() {
    world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
    water_local_xz = VERTEX.xz;
}

void fragment() {
    float t = TIME * max(ripple_speed, 0.0);
    float wave;
    vec2 gradient;
    r8_waves(world_xz, t * 3.0, length(VERTEX), wave, gradient);
    float broad_phase = dot(world_xz, vec2(0.17, 0.11)) * broad_scale + t * 0.08;
    float broad = sin(broad_phase) * (1.0 - smoothstep(0.7, 2.2, fwidth(broad_phase)));
    float edge_distance = r8_shore_distance();
    float shore = 1.0 - smoothstep(0.02, 0.95, edge_distance);
    float contact = 1.0 - smoothstep(0.02, 0.14, edge_distance);
    float tone = 0.50 + broad * 0.18 + wave * clamp(ripple_strength, 0.0, 1.0) * 0.10;
    vec3 color = mix(deep_color.rgb, base_color.rgb, tone);
    color = mix(color, base_color.rgb, shore * 0.72) * (1.0 - contact * 0.07);
    ALBEDO = clamp(color, vec3(0.0), vec3(1.0));
    NORMAL = r8_view_normal(NORMAL, gradient, shore, mat3(INV_VIEW_MATRIX), mat3(VIEW_MATRIX));
    ROUGHNESS = clamp(roughness_value + shore * 0.07 - wave * 0.015, 0.25, 0.75);
    METALLIC = 0.0;
    SPECULAR = clamp(specular_value, 0.0, 0.5);
    // ALPHA is intentionally unwritten: keep the existing opaque pipeline.
}
