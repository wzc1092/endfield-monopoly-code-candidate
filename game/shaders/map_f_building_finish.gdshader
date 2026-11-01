// POLISH-01: low-cost, opaque surface finish for imported ASSET9 buildings.
// The caller supplies the original material colour and selects roof or glass.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 base_color : source_color = vec4(0.45, 0.62, 0.50, 1.0);
uniform int finish_mode = 0; // 0 = A9_green roof; 1 = A9_glass

varying vec3 local_position;
varying vec3 local_normal;
varying vec3 world_position;

float broad_seam(float coordinate, float density, float width) {
	float phase = abs(fract(coordinate * density) - 0.5);
	float aa = max(fwidth(coordinate * density), 0.006);
	return 1.0 - smoothstep(width, width + aa, phase);
}

void vertex() {
	local_position = VERTEX;
	local_normal = normalize(NORMAL);
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 color = base_color.rgb;
	if (finish_mode == 0) {
		// Keep walls unchanged. The imported building roots are upright, so local
		// Y is sufficient for identifying the roof's upward-facing surfaces.
		// Commerce roofs span about 2.06 x 1.95 local units. These broad
		// courses resolve to roughly 6.5 ridges and 3.5 cross rows there.
		float roof = smoothstep(0.62, 0.88, local_normal.y);
		float ridges = broad_seam(local_position.x, 3.15, 0.060);
		float cross_rows = broad_seam(local_position.z, 1.82, 0.080);
		float tiles = max(ridges, cross_rows * 0.55);
		float distance_fade = 1.0 - smoothstep(11.0, 30.0, distance(CAMERA_POSITION_WORLD, world_position));
		float finish = roof * distance_fade;
		color = mix(color, color * 0.64, finish * tiles * 0.48);
		color = mix(color, min(vec3(1.0), color * 1.055), finish * (1.0 - tiles) * 0.045);
		ROUGHNESS = 0.72;
		SPECULAR = 0.30;
	} else {
		// Opaque glass: a vertical tint and one wide diagonal reflection, rather
		// than transparency, screen sampling or animated narrow highlights.
		float vertical = clamp(fract(world_position.y * 0.24 + 0.42), 0.0, 1.0);
		float diagonal = fract(world_position.x * 0.17 - world_position.y * 0.11);
		float reflection = 1.0 - smoothstep(0.16, 0.34, abs(diagonal - 0.5));
		vec3 cool = mix(color * 0.70, color * 1.08 + vec3(0.035, 0.055, 0.065), vertical);
		color = mix(cool, min(vec3(1.0), cool + vec3(0.16, 0.20, 0.22)), reflection * 0.22);
		ROUGHNESS = 0.25;
		SPECULAR = 0.62;
	}
	ALBEDO = clamp(color, vec3(0.0), vec3(1.0));
	METALLIC = 0.0;
}
