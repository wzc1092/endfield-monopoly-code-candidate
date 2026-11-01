shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
uniform bool surface_mode = true;
uniform vec3 water_tint : source_color = vec3(0.16, 0.34, 0.32);
uniform float flow_rate = 1.8;
varying vec3 world_point;
#include "res://shaders/map_f_water_surface_r8.gdshaderinc"

void vertex() {
    world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    water_local_xz = VERTEX.xz;
}

void fragment() {
    float phase = TIME * flow_rate;
    if (surface_mode) {
        float wave;
        vec2 gradient;
        r8_waves(world_point.xz, phase, length(VERTEX), wave, gradient);
        float broad_phase = dot(world_point.xz, vec2(0.17, 0.11)) + phase * 0.08;
        float broad = sin(broad_phase) * (1.0 - smoothstep(0.7, 2.2, fwidth(broad_phase)));
        float edge_distance = r8_shore_distance();
        float shore = 1.0 - smoothstep(0.02, 0.95, edge_distance);
        float contact = 1.0 - smoothstep(0.02, 0.14, edge_distance);
        vec3 deep = water_tint * vec3(0.72, 0.82, 0.86);
        vec3 shallow = mix(water_tint, vec3(0.40, 0.58, 0.49), 0.22);
        vec3 color = mix(deep, water_tint, 0.50 + broad * 0.16 + wave * 0.025);
        color = mix(color, shallow, shore * 0.65) * (1.0 - contact * 0.07);
        ALBEDO = clamp(color, vec3(0.0), vec3(1.0));
        // Direct view-space NORMAL works when ArrayMesh has no TANGENT array.
        NORMAL = r8_view_normal(NORMAL, gradient, shore, mat3(INV_VIEW_MATRIX), mat3(VIEW_MATRIX));
        ROUGHNESS = 0.34 + shore * 0.07 - wave * 0.015;
        METALLIC = 0.0;
        SPECULAR = 0.38;
    } else {
        // Existing falling-water/jet shading retained verbatim.
        float strand = sin(world_point.y * 44.0 + phase * 3.0);
        ALBEDO = mix(water_tint, vec3(0.85, 0.92, 0.91), 0.48 + 0.32 * strand);
        ROUGHNESS = 0.20;
        METALLIC = 0.03;
        EMISSION = ALBEDO * 0.04;
    }
}
