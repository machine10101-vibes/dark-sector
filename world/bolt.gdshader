shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec3 tint : source_color = vec3(1.0, 0.85, 0.55);
uniform float heat = 1.0;

void fragment() {
	float core = pow(max(dot(NORMAL, VIEW), 0.0), 0.65);
	ALBEDO = mix(tint, vec3(1.0, 0.96, 0.88), core * 0.42);
	ALPHA = (0.25 + core * 0.75) * heat;
}
