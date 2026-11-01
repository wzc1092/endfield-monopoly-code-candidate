// Authored CC0 rubberduck hand-painted maps; regional masks preserve road verges.
shader_type spatial;
uniform sampler2D ground_distance_mask : filter_linear, repeat_disable;
uniform vec2 mask_world_min = vec2(0.0);
uniform vec2 mask_world_size = vec2(1.0);
uniform sampler2D soil_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D soil_roughness : filter_linear_mipmap, repeat_enable;
uniform sampler2D stone_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D stone_roughness : filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_roughness : filter_linear_mipmap, repeat_enable;
uniform sampler2D earth_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D earth_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D earth_roughness : filter_linear_mipmap, repeat_enable;
varying vec2 world_xz;
void vertex() { world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }

vec3 blended_detail_normal(vec3 encoded_a, vec3 encoded_b, float weight) {
	vec3 a = encoded_a * 2.0 - 1.0;
	vec3 b = encoded_b * 2.0 - 1.0;
	// UV_b = R(37 degrees) * UV_a + offset. Bring its tangent direction
	// back to the original basis with R-transpose before mixing normals.
	b.xy = vec2(0.79863551 * b.x + 0.60181502 * b.y,
		-0.60181502 * b.x + 0.79863551 * b.y);
	return normalize(mix(a, b, weight));
}


float plaza_hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float plaza_edge(vec2 p) {
    vec2 q=abs(p-vec2(-1.25,-0.1));
    return max(max(q.x-3.85,q.y-4.0),(q.x+q.y-7.1)*0.70710678);
}

void fragment() {
	vec2 p = world_xz;
	vec2 uv = p * 0.19;
	vec2 mask_uv = (p - mask_world_min) / max(mask_world_size, vec2(0.001));
	float distance_value = texture(ground_distance_mask, clamp(mask_uv, vec2(0.0), vec2(1.0))).r;
	float region = 1.0 - smoothstep(-1.0, 1.0, p.x);
	float organic = texture(soil_color, p * 0.047).g;
	float grass_mask = smoothstep(0.15, 0.43, distance_value + (organic - 0.5) * 0.14);
	// LM28: a quiet garden district around the two approved northern landmarks.
	// The existing distance mask leaves the road and property edges clear.
	float north_garden = (1.0 - smoothstep(10.0, 11.5, abs(p.x + 18.5)))
		* (1.0 - smoothstep(4.0, 5.5, abs(p.y + 10.5)));
	float garden_grass = smoothstep(0.055, 0.18, distance_value + (organic - 0.5) * 0.06);
	grass_mask = mix(grass_mask, garden_grass, north_garden);
	vec2 secondary_uv = vec2(0.79863551 * uv.x - 0.60181502 * uv.y,
		0.60181502 * uv.x + 0.79863551 * uv.y) + vec2(0.37, 0.61);
	// Smooth world-space variation; no cells, discontinuous hash or wave product.
	float sample_weight = 0.5 + 0.24 * sin(dot(p, vec2(0.071, 0.043)) + 1.1)
		+ 0.16 * sin(dot(p, vec2(-0.031, 0.057)) - 0.7);
	vec3 soil = mix(texture(soil_color, uv).rgb, texture(soil_color, secondary_uv).rgb, sample_weight);
	vec3 stone = mix(texture(stone_color, uv).rgb, texture(stone_color, secondary_uv).rgb, sample_weight);
	vec3 earth = mix(texture(earth_color, uv).rgb, texture(earth_color, secondary_uv).rgb, sample_weight);
	vec3 grass = mix(texture(grass_color, uv * 0.85).rgb, texture(grass_color, secondary_uv * 0.85).rgb, sample_weight);
	float gray_grass = dot(grass, vec3(0.2126, 0.7152, 0.0722));
	grass = mix(vec3(gray_grass), grass, mix(0.58, 0.66, north_garden))
		* mix(vec3(0.66, 0.76, 0.66), vec3(0.64, 0.76, 0.57), north_garden);
	vec3 valley = mix(soil, earth, 0.25) * vec3(0.91, 0.94, 0.96);
	vec3 wuling = mix(soil, stone, 0.62) * vec3(1.04, 1.04, 0.99);
	wuling *= mix(vec3(1.0), vec3(0.92, 0.97, 0.90), north_garden);
	ALBEDO = mix(mix(valley, wuling, region), grass, grass_mask * 0.88);
	vec3 soil_n = blended_detail_normal(texture(soil_normal, uv).rgb, texture(soil_normal, secondary_uv).rgb, sample_weight);
	vec3 earth_n = blended_detail_normal(texture(earth_normal, uv).rgb, texture(earth_normal, secondary_uv).rgb, sample_weight);
	vec3 stone_n = blended_detail_normal(texture(stone_normal, uv).rgb, texture(stone_normal, secondary_uv).rgb, sample_weight);
	vec3 grass_n = blended_detail_normal(texture(grass_normal, uv * 0.85).rgb, texture(grass_normal, secondary_uv * 0.85).rgb, sample_weight);
	vec3 n = normalize(mix(soil_n, earth_n, 0.25));
	n = normalize(mix(n, stone_n, region * 0.62));
	NORMAL_MAP = normalize(mix(n, grass_n, grass_mask * 0.88)) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = mix(0.35, 0.25, north_garden);
	float soil_r = mix(texture(soil_roughness, uv).r, texture(soil_roughness, secondary_uv).r, sample_weight);
	float earth_r = mix(texture(earth_roughness, uv).r, texture(earth_roughness, secondary_uv).r, sample_weight);
	float stone_r = mix(texture(stone_roughness, uv).r, texture(stone_roughness, secondary_uv).r, sample_weight);
	float grass_r = mix(texture(grass_roughness, uv * 0.85).r, texture(grass_roughness, secondary_uv * 0.85).r, sample_weight);
	float r = mix(soil_r, earth_r, 0.25);
	r = mix(r, stone_r, region * 0.62);
	ROUGHNESS = clamp(mix(r, grass_r, grass_mask), 0.68, 1.0);

    // R7 central civic square: metre-scale slabs, cut corners and quiet border.
    // Existing terrain, road/property heights and interaction geometry are unchanged.
    float pe=plaza_edge(p);
    float plaza=1.0-smoothstep(-0.01,0.01,pe);
    float tree_well=1.0;
    tree_well*=smoothstep(0.42,0.48,length(p-vec2(-3.4,2.5)));
    tree_well*=smoothstep(0.42,0.48,length(p-vec2(1.0,3.0)));
    tree_well*=smoothstep(0.34,0.40,length(p-vec2(-3.4,-0.7)));
    tree_well*=smoothstep(0.34,0.40,length(p-vec2(1.1,0.5)));
    plaza*=tree_well;
    vec2 sq=(p-vec2(-1.25,-0.1))/vec2(0.85,0.60);
    sq.x+=mod(floor(sq.y),2.0)*0.5;
    vec2 sf=fract(sq);vec2 se=min(sf,1.0-sf)*vec2(0.85,0.60);
    float sd=min(se.x,se.y);
    float saa=max(fwidth(sd),0.0005);
    float seam=1.0-smoothstep(0.003-saa,0.003+saa,sd);
    float bevel=1.0-smoothstep(0.003,0.016,sd);
    float border=smoothstep(-0.20,-0.18,pe);
    float inner_line=(1.0-smoothstep(0.008,0.014,abs(pe+0.31)));
    float tile_value=(plaza_hash(floor(sq))-0.5)*0.16;
    float grain=plaza_hash(floor(p*320.0));
    float grain_fade=1.0-smoothstep(0.4,1.2,max(length(dFdx(p)),length(dFdy(p)))*320.0);
    vec3 paving=vec3(0.44,0.46,0.42)*(0.90+dot(stone,vec3(0.2126,0.7152,0.0722))*0.22+tile_value+(grain-0.5)*0.025*grain_fade);
    paving=mix(paving,paving*0.66,seam);
    paving+=vec3(0.013)*bevel*(1.0-seam);
    paving=mix(paving,vec3(0.28,0.33,0.30),max(border*0.70,inner_line*0.75));
    vec2 mc=abs(p-vec2(-1.25,0.0));
    float medallion=max(max(mc.x,mc.y),(mc.x+mc.y)*0.70710678);
    float medallion_band=1.0-smoothstep(0.012,0.024,abs(medallion-1.15));
    paving=mix(paving,vec3(0.25,0.30,0.28),medallion_band*0.60);
    ALBEDO=mix(ALBEDO,paving,plaza);
    ROUGHNESS=mix(ROUGHNESS,clamp(0.84+tile_value*0.4+seam*0.10,0.72,1.0),plaza);
    NORMAL_MAP=mix(NORMAL_MAP,stone_n*0.5+0.5,plaza);
    NORMAL_MAP_DEPTH=mix(NORMAL_MAP_DEPTH,0.16,plaza);
    AO=1.0-plaza*seam*0.12;

	METALLIC = 0.0;
}
