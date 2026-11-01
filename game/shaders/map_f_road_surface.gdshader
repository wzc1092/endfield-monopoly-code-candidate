// POLISH01. Kimi generic draft reviewed: local coordinates must be passed
// from vertex(); fragment VERTEX/NORMAL are view-space. No one-way arrows.
shader_type spatial;

uniform vec4 stone_color : source_color = vec4(0.30, 0.34, 0.35, 1.0);
uniform vec4 edge_color : source_color = vec4(0.17, 0.22, 0.24, 1.0);
uniform vec4 marking_color : source_color = vec4(0.82, 0.87, 0.82, 1.0);
uniform vec4 exits = vec4(1.0); // west, east, north, south
varying float top_face;
varying vec2 tile_uv;

float capsule(vec2 p, vec2 a, vec2 b, float radius) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h) - radius;
}

float dash(vec2 p, vec2 direction) {
	float d = capsule(p, direction * 0.24, direction * 0.345, 0.07);
	float aa = max(fwidth(d), 0.002);
	return 1.0 - smoothstep(-aa, aa, d);
}

void vertex() {
	top_face = max(NORMAL.y, 0.0);
	// BoxMesh uses a face atlas; local coordinates keep every road's full
	// square pattern independent of that atlas and of cardinal orientation.
	tile_uv = VERTEX.xz / 1.2125 + vec2(0.5);
}

void fragment() {
	vec2 p = tile_uv;
	float edge_dist = min(min(p.x, 1.0 - p.x), min(p.y, 1.0 - p.y));
	float aa = max(fwidth(edge_dist), 0.002);
	float inset = smoothstep(0.022 - aa, 0.022 + aa, edge_dist);
	float bevel = inset - smoothstep(0.055 - aa, 0.055 + aa, edge_dist);
	float variation = 0.98 + 0.035 * sin(p.x * 3.14159) * sin(p.y * 3.14159);
	vec3 col = mix(edge_color.rgb, stone_color.rgb * variation, inset);
	col += vec3(bevel * 0.045);
	vec2 c = p - vec2(0.5);
	float marks = max(max(dash(c, vec2(-1.0,0.0)) * exits.x, dash(c, vec2(1.0,0.0)) * exits.y),
		max(dash(c, vec2(0.0,-1.0)) * exits.z, dash(c, vec2(0.0,1.0)) * exits.w));
	col = mix(col, marking_color.rgb, clamp(marks, 0.0, 1.0) * 0.95);
	ALBEDO = mix(edge_color.rgb * 0.85, col, step(0.9, top_face));
	ROUGHNESS = 0.89;
	METALLIC = 0.0;
}
