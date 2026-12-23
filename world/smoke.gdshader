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
	float n = fbm(uv * vec2(4.8, 2.4) + vec2(seed * 2., age * 1.9));
	float detail = fbm(uv * 9.6 + n * 4. - age * 3.);
	float radius = .21 + n * .52 + detail * .3;
	float body = 1. - smoothstep(.31 * radius, radius, r);
	vec3 soot = mix(vec3(.009,.013,.016), vec3(.15,.16,.17), n * detail);
	float fire = smoothstep(.52, .87, detail + n * .24) * pow(heat, 3.);
	ALBEDO = mix(soot, tint, fire);
	ALPHA = body * smoothstep(.05, .26, age) * (1. - smoothstep(.61, 1., age)) * .95;
}
