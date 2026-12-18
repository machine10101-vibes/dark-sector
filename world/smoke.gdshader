shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;

uniform vec3 tint : source_color = vec3(0.2, 0.12, 0.08);
uniform float heat = 1.0;
uniform float age = 0.0;
uniform float seed = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.13 + 1.7) * 0.28 + noise(p * 4.27 + 3.1) * 0.17;
}

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float r = length(uv);
	float n = fbm(uv * 1.6 + vec2(seed * 2.0, age * 0.35));
	float radius = 0.55 + n * 0.38;
	float body = 1.0 - smoothstep(radius * 0.15, radius, r);
	vec3 ash = mix(vec3(0.08, 0.065, 0.06), vec3(0.015, 0.012, 0.012), n);
	ALBEDO = mix(ash, tint * 0.15, heat * 0.25);
	ALPHA = clamp(body * mix(0.45, 0.78, 1.0 - heat) * smoothstep(0.08, 0.28, age) * (1.0 - smoothstep(0.55, 1.0, age)), 0.0, 0.8);
}
