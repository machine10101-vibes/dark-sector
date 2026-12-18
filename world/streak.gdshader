shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec3 tint : source_color = vec3(1.0, 0.55, 0.2);
uniform float heat = 1.0;

void fragment() {
	float along = clamp(UV.y, 0.0, 1.0);
	float head = smoothstep(0.05, 0.92, along);
	vec3 col = mix(tint * 0.28, mix(tint, vec3(1.0, 0.93, 0.72), 0.55), head);
	ALBEDO = col;
	ALPHA = heat * (0.08 + head * 0.82) * (1.0 - smoothstep(0.82, 1.0, along) * 0.35);
}
