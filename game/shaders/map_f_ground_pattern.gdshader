// Generic Kimi CLI output reviewed for VISUAL-05. No gameplay effects.
shader_type spatial;

uniform vec4 base_color : source_color = vec4(0.36, 0.54, 0.28, 1.0);
uniform vec4 dark_color : source_color = vec4(0.18, 0.30, 0.15, 1.0);
uniform float patch_scale : hint_range(0.1, 2.0) = 0.45;
uniform float grain_strength : hint_range(0.0, 0.3) = 0.06;
uniform float paving_strength : hint_range(0.0, 1.0) = 0.0;
uniform float seed : hint_range(0.0, 100.0) = 0.0;

varying vec2 v_world_xz;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233)) + seed) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
	           mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * vnoise(p);
		p *= 2.0;
		a *= 0.5;
	}
	return v;
}

void vertex() {
	v_world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 xz = v_world_xz;
	float ground = fbm(xz * patch_scale);
	float grain = vnoise(xz * 24.0 + seed + 17.3) - 0.5;
	vec3 col = mix(dark_color.rgb, base_color.rgb, ground);
	col += grain * grain_strength;
	// Broad, antialiased paving joints: the former fine dotted grid competed
	// with playable road cells and shimmered at the overview distance.
	vec2 tile = vec2(xz.x / 2.4, xz.y / 1.2);
	tile.x += mod(floor(tile.y), 2.0) * 0.5;
	vec2 edge = min(fract(tile), vec2(1.0) - fract(tile));
	vec2 aa = max(fwidth(tile), vec2(0.001));
	vec2 line = vec2(1.0) - smoothstep(vec2(0.002), vec2(0.002) + aa, edge);
	float seam = max(line.x, line.y);
	col = mix(col, col * (1.0 - seam * 0.3), paving_strength);
	ALBEDO = col;
	ROUGHNESS = 0.95;
	METALLIC = 0.0;
}
