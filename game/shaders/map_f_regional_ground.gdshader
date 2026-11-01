// VISUAL-17: broad regional ground treatment for the Map F overview.
shader_type spatial;

uniform sampler2D ground_distance_mask : filter_linear, repeat_disable;
uniform vec2 mask_world_min = vec2(0.0);
uniform vec2 mask_world_size = vec2(1.0);
uniform vec4 valley_soil : source_color = vec4(0.57, 0.51, 0.39, 1.0);
uniform vec4 valley_grass : source_color = vec4(0.39, 0.48, 0.28, 1.0);
// Warm courtyard stone separates non-walkable scenery from cool slate roads.
uniform vec4 wuling_stone : source_color = vec4(0.65, 0.66, 0.55, 1.0);
uniform vec4 wuling_grass : source_color = vec4(0.29, 0.45, 0.29, 1.0);

varying vec2 world_xz;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x),
		mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0)), f.x), f.y);
}

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 p = world_xz;
	float broad = vnoise(p * 0.13);
	float patch = vnoise(p * 0.63 + vec2(8.0, 3.0));
	float grain = vnoise(p * 3.2 + vec2(2.0, 11.0));
	vec2 mask_uv = (p - mask_world_min) / max(mask_world_size, vec2(0.001));
	float distance_value = texture(ground_distance_mask, clamp(mask_uv, vec2(0.0), vec2(1.0))).r;
	float clear_verge = smoothstep(0.04, 0.20, distance_value);
	float left_green = smoothstep(0.42, 0.61, broad * 0.92 + patch * 0.08) * clear_verge;
	float right_green = smoothstep(0.22, 0.48, distance_value + (broad - 0.5) * 0.32 + (patch - 0.5) * 0.025);
	vec3 valley = mix(valley_soil.rgb, valley_grass.rgb, left_green * 0.88);
	vec3 wuling = mix(wuling_stone.rgb, wuling_grass.rgb, right_green * 0.86);
	float region_aa = max(fwidth(p.x), 0.001);
	float region = smoothstep(-1.0 - region_aa, 1.0 + region_aa, p.x);
	vec3 color = mix(valley, wuling, region);
	float detail_fade = 1.0 - smoothstep(0.3, 1.0, max(fwidth(p.x), fwidth(p.y)) * 3.2);
	float small_stones = smoothstep(0.71, 0.85, grain) * (1.0 - left_green) * (1.0 - region);
	color *= 0.97 + broad * 0.045 + (grain - 0.5) * 0.012 * detail_fade;
	color += vec3(0.004) * small_stones * detail_fade;
	vec2 tile = p / vec2(2.8, 1.4);
	tile.x += mod(floor(tile.y), 2.0) * 0.5;
	vec2 tile_edge = min(fract(tile), 1.0 - fract(tile));
	vec2 tile_aa = max(fwidth(p / vec2(2.8, 1.4)), vec2(0.001));
	vec2 seam_line = 1.0 - smoothstep(vec2(0.012), vec2(0.012) + tile_aa, tile_edge);
	float seam = max(seam_line.x, seam_line.y);
	float seam_fade = 1.0 - smoothstep(0.08, 0.22, max(tile_aa.x, tile_aa.y));
	float paving_mask = region * (1.0 - right_green);
	// Suppress decorative tile seams at the road verge: only playable cells
	// keep a strong grid and white travel marks.
	float verge_seam = smoothstep(0.04, 0.18, distance_value);
	color = mix(color, color * 0.92, seam * seam_fade * paving_mask * verge_seam);
	// A quiet street apron ties roads and empty property lawns into a district.
	// It is painted only on the terrain under/around existing board footprints;
	// the walkable road and the green, buildable lots retain their own materials.
	float apron = smoothstep(0.04, 0.13, distance_value) *
		(1.0 - smoothstep(0.27, 0.42, distance_value));
	vec3 apron_tone = mix(vec3(0.63, 0.57, 0.46), vec3(0.59, 0.66, 0.58), region);
	color = mix(color, apron_tone, apron * 0.27);
	color *= 1.0 - seam * seam_fade * apron * 0.055;
	float wear = 1.0 - smoothstep(0.0, 0.30, distance_value);
	vec3 worn_tone = mix(valley_soil.rgb, wuling_stone.rgb, region);
	color = mix(color, mix(color, worn_tone, 0.62), wear * 0.52);
	ALBEDO = color;
	ROUGHNESS = 0.93;
	METALLIC = 0.0;
}
