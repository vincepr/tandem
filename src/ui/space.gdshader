shader_type canvas_item;
// Stars in three depths and a slow, thin nebula. Cheap enough for old phones.
uniform vec2 size = vec2(1280.0, 720.0);
uniform vec2 way = vec2(0.0); // How far the view has flown.
uniform vec3 deep : source_color = vec3(0.043, 0.055, 0.102);
uniform vec3 haze : source_color = vec3(0.16, 0.11, 0.26);
uniform vec3 glow : source_color = vec3(0.08, 0.20, 0.27);

// No sin() here: its rounding differs from cell to cell and leaves hard edges.
float hash(vec2 p) { vec3 q = fract(p.xyx * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float stars(vec2 p, float cell, float chance) {
	vec2 i = floor(p / cell); vec2 f = fract(p / cell) - 0.5;
	float h = hash(i);
	vec2 off = (vec2(hash(i + 7.0), hash(i + 13.0)) - 0.5) * 0.7;
	return step(1.0 - chance, h) * (1.0 - smoothstep(0.0, 2.2 / cell, length(f - off))) * (0.6 + 0.4 * sin(TIME * 2.0 * h + h * 40.0));
}
void fragment() {
	vec2 p = UV * size;
	vec2 q = p / 420.0 + way * 0.0003 + vec2(TIME * 0.004, 0.0);
	float n = noise(q) * 0.6 + noise(q * 2.3 + 4.0) * 0.4;
	vec3 c = mix(deep, haze, smoothstep(0.45, 0.95, n) * 0.75);
	c = mix(c, glow, smoothstep(0.55, 1.0, noise(q * 1.4 + 9.0)) * 0.6);
	c += stars(p + way * 0.06 + vec2(TIME * 2.0, 0.0), 46.0, 0.30) * 0.35;
	c += stars(p + way * 0.16 + vec2(TIME * 4.0, 0.0), 90.0, 0.35) * 0.6;
	c += stars(p + way * 0.34 + vec2(TIME * 8.0, 0.0), 170.0, 0.30) * vec3(0.9, 0.95, 1.0);
	COLOR = vec4(c, 1.0);
}
