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
	// Advect rough eddies away from the ignition point while the core cools.
	vec2 gas = uv * (1.52 - .6*age);
	float n = fbm(gas * 3.4 + vec2(seed, age * 2.1));
	vec2 plume = uv / max(r, .025);
	float tongue = fbm(plume * (2.8 + r * 1.6 - age) + seed);
	vec2 warp = gas + .17 * vec2(n-.5,tongue-.5);
	float detail = fbm(warp * 12. + n * 4.0 - age * 3. + seed);
	float lace = noise(warp * 39. + detail*4. + seed);
	float radius = .14 + n * .46 + tongue * .2 + detail * .19;
	float body = 1.0 - smoothstep(radius * .49, radius, r);
	float fuel = clamp(n * .62 + tongue * .38 + (detail - .48) * .85, 0., 1.);
	float temperature = fuel + .17 * body - .65 * age + .22*(lace-.5);
	float crust = smoothstep(.41,.7, detail + .22 * tongue + .09 * lace);
	vec3 coal = mix(vec3(.50,.046,.004), tint, smoothstep(.20,.66,temperature));
	ALBEDO = mix(coal, vec3(1., .86, .41), smoothstep(.69, 1.04, temperature));
	ALPHA = clamp(body * heat * (.23 + .77 * crust) * smoothstep(.10, .67, temperature), 0., .95);
}
