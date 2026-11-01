shader_type spatial;
uniform sampler2D rock_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_roughness : filter_linear_mipmap, repeat_enable;
varying vec3 world_position;
varying vec3 world_normal;
void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec3 weight = pow(abs(world_normal), vec3(4.0));
	weight /= max(dot(weight, vec3(1.0)), 0.0001);
	vec3 p = world_position * 0.32;
	vec3 rock = texture(rock_color, p.zy).rgb * weight.x + texture(rock_color, p.xz).rgb * weight.y + texture(rock_color, p.xy).rgb * weight.z;
	ALBEDO = rock * vec3(0.85, 0.89, 0.91);
	ROUGHNESS = texture(rock_roughness, p.zy).r * weight.x + texture(rock_roughness, p.xz).r * weight.y + texture(rock_roughness, p.xy).r * weight.z;
}
