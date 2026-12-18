shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec3 tint : source_color = vec3(1.0, 0.42, 0.1);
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
	return noise(p) * 0.5 + noise(p * 2.2 + 1.7) * 0.3 + noise(p * 4.4 + 3.1) * 0.2;
}

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float r = length(uv);
	float n = fbm(uv * 3.4 + vec2(seed, age * 2.1));
	float tongue = fbm(vec2(atan(uv.y, uv.x) * 1.4 + seed, r * 3.0 - age * 1.5));
	float radius = 0.22 + n * 0.48 + tongue * 0.22;
	float body = 1.0 - smoothstep(radius * 0.12, radius, r);
	float broken = mix(0.55, 1.0, smoothstep(0.2, 0.75, tongue));
	float hot_core = (1.0 - smoothstep(0.0, 0.18, r)) * (0.25 + tongue * 0.5);
	vec3 hot = mix(tint * vec3(0.55, 0.2, 0.08), tint, clamp(body, 0.0, 1.0));
	hot = mix(hot, vec3(1.0, 0.86, 0.55), hot_core);
	float fade = heat * (1.0 - smoothstep(0.25, 1.0, age));
	ALBEDO = hot;
	ALPHA = clamp((body * broken * 0.9 + hot_core * 0.28) * fade, 0.0, 0.9);
}
