shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

// A pressure front: a thin bright lip with a soft wake behind it.
uniform vec3 tint : source_color = vec3(1.0, 0.9, 0.7);
uniform float heat = 1.0;
uniform float seed = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float r = length(uv);
	// Sample around the circle, so the front has no seam and no segments.
	vec2 around = uv / max(r, 0.001);
	float torn = noise(around * 2.6 + seed * 7.0) * 0.65 + noise(around * 6.5 + seed) * 0.35;
	float lip = (r - 0.87 - torn * 0.035) / 0.026;
	float rim = exp(-lip * lip);
	float wake = smoothstep(0.30, 0.88, r) * (1.0 - smoothstep(0.86, 0.93, r));
	ALBEDO = mix(tint, vec3(1.0, 0.87, 0.59), rim * 0.6);
	ALPHA = clamp((rim * (0.3 + torn * 0.8) + wake * wake * 0.22 * (0.4 + torn)) * heat, 0.0, 1.0);
}
