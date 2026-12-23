shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec3 tint : source_color = vec3(1.0, 0.9, 0.7);
uniform float heat = 1.0;
uniform float seed = 0.0;

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float a = atan(uv.y, uv.x);
	float folds = sin(11.*a + seed) + .6*sin(23.*a) + .38*sin(57.*a + seed);
	float d = abs(length(uv) - .81 - folds*.012);
	float hot = 1. - smoothstep(0., .032, d);
	float haze = 1. - smoothstep(.01, .17, d);
	ALBEDO = mix(tint, vec3(1.,.83,.43), hot*.61);
	ALPHA = (.64 * hot + .28 * haze) * heat * (.79 + .17 * folds);
}
