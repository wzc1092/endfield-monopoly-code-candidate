// Original presentation shader. Opaque scenic geometry except a local pawn window.
shader_type spatial;
uniform vec4 tint : source_color = vec4(1.0);
uniform float roughness_value = 0.8;
uniform float metallic_value = 0.0;
uniform vec2 focus_uv = vec2(-2.0);
uniform vec2 radius_uv = vec2(0.025, 0.06);
uniform vec3 eye_position = vec3(0.0);
uniform float actor_distance = 0.0;
uniform vec2 ground_focus_uv = vec2(-2.0);
uniform vec2 ground_radius_uv = vec2(0.001);
uniform float ground_distance = 0.0;
varying vec3 surface_world;
void vertex() { surface_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 delta = (SCREEN_UV - focus_uv) / max(radius_uv,vec2(0.0001));
	if (dot(delta,delta) < 1.0 && surface_world.y > 0.30
		&& distance(surface_world,eye_position) < actor_distance - 0.20) {
		discard;
	}
	vec2 ground_delta = (SCREEN_UV - ground_focus_uv) / max(ground_radius_uv,vec2(0.0001));
	if (ground_distance > 0.0 && dot(ground_delta,ground_delta) < 1.0
		&& surface_world.y > 0.30
		&& distance(surface_world,eye_position) < ground_distance - 0.12) {
		discard;
	}
	ALBEDO = tint.rgb;
	ROUGHNESS = roughness_value;
	METALLIC = metallic_value;
}
