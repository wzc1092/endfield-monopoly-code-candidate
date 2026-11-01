shader_type spatial;
render_mode cull_back;

uniform vec4 base_color : source_color = vec4(0.70, 0.72, 0.66, 1.0);
uniform sampler2D source_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_source_albedo = false;
uniform sampler2D source_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_source_normal = false;
uniform float source_normal_scale = 1.0;
uniform vec2 source_uv_scale = vec2(1.0);
uniform vec2 source_uv_offset = vec2(0.0);
uniform float base_roughness : hint_range(0.0, 1.0) = 0.92;
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
uniform float paving_grid : hint_range(0.0, 1.0) = 1.0;
uniform vec2 slab_metres = vec2(0.58, 0.40);
varying vec3 world_position;
varying vec3 world_normal;

float hash21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise21(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f*f*(3.0-2.0*f);
	return mix(mix(hash21(i), hash21(i+vec2(1.0,0.0)), u.x),
		mix(hash21(i+vec2(0.0,1.0)), hash21(i+vec2(1.0)), u.x), u.y);
}
void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	// World metre projection survives scenery MultiMesh batching and root scale.
	vec3 n = abs(normalize(world_normal));
	vec2 p = world_position.xz;
	if (n.x > n.y && n.x > n.z) { p = world_position.zy; }
	else if (n.z > n.y) { p = world_position.xy; }
	float broad = noise21(p*0.47 + vec2(19.2, 7.8));
	float grain = noise21(p*23.0) * 0.62 + noise21(p*61.0 + vec2(4.1)) * 0.38;
	float fine_fade = 1.0-smoothstep(0.25, 1.0, max(length(dFdx(p)), length(dFdy(p)))*61.0);
	grain = mix(0.5, grain, fine_fade);
	// Running bond, restrained per-slab value shift, no alternating palette.
	vec2 q = p / slab_metres;
	float row = floor(q.y); q.x += mod(row, 2.0)*0.5;
	vec2 cell = floor(q); vec2 f = fract(q);
	vec2 edge = min(f, 1.0-f) * slab_metres;
	float distance_to_joint = min(edge.x, edge.y);
	float aa = max(fwidth(distance_to_joint), 0.0008);
	float joint = (1.0-smoothstep(0.002-aa, 0.002+aa, distance_to_joint)) * paving_grid;
	float bevel = (1.0-smoothstep(0.003, 0.010, distance_to_joint)) * paving_grid;
	float slab_tone = (hash21(cell)-0.5)*0.065*paving_grid;
	float damp = clamp(wetness * (0.55 + broad*0.65), 0.0, 0.8);
	vec3 stone = base_color.rgb;
	if (has_source_albedo) { stone *= texture(source_albedo, UV*source_uv_scale+source_uv_offset).rgb; }
	// Take the chalky upper values down to dressed limestone; keep authored hue.
	float value = dot(stone, vec3(0.2126,0.7152,0.0722));
	stone *= mix(1.0, 0.76, smoothstep(0.48,0.90,value));
	stone *= 0.97 + (broad-0.5)*0.12 + (grain-0.5)*0.06 + slab_tone;
	stone = mix(stone, stone*0.67, joint);
	stone += vec3(0.016,0.015,0.012)*bevel*(1.0-joint);
	ALBEDO = stone * (1.0-damp*0.12);
	ROUGHNESS = clamp(base_roughness+(grain-0.5)*0.07-damp*0.24+joint*0.04, 0.52, 1.0);
	METALLIC = 0.0;
	AO = 1.0-joint*0.10;
	// Derivative surface gradient: shading only, no vertex displacement or depth write.
	float height = (grain-0.5)*0.00032 - bevel*0.0007;
	vec3 dx = dFdx(VERTEX); vec3 dy = dFdy(VERTEX);
	vec3 rx = cross(dy, NORMAL); vec3 ry = cross(NORMAL, dx);
	float determinant = dot(dx, rx);
	vec3 gradient = (dFdx(height)*rx + dFdy(height)*ry) * sign(determinant) / max(abs(determinant), 0.0000001);
	NORMAL = normalize(NORMAL-gradient);
	// Keep the authored tangent-space normal and its engine depth/strength.
	// Godot applies NORMAL_MAP through the mesh tangent basis to this micro-normal.
	NORMAL_MAP = vec3(0.5, 0.5, 1.0);
	NORMAL_MAP_DEPTH = 1.0;
	if (has_source_normal) {
		NORMAL_MAP = texture(source_normal, UV*source_uv_scale+source_uv_offset).rgb;
		NORMAL_MAP_DEPTH = source_normal_scale;
	}
}
