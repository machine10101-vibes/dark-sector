shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec3 tint : source_color = vec3(1.0, 0.9, 0.7);
uniform float heat = 1.0;
uniform float seed = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float r = length(uv);
	float ang = atan(uv.y, uv.x);
	float band = hash(vec2(floor(ang * 3.4 + seed * 6.0), seed));
	float rim = smoothstep(0.76, 0.88, r) * (1.0 - smoothstep(0.88, 0.98, r));
	float arc = smoothstep(0.22, 0.58, band);
	ALBEDO = mix(tint, vec3(1.0, 0.96, 0.88), arc);
	ALPHA = rim * arc * heat;
}
