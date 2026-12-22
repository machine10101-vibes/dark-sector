shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 tint : source_color;
uniform float power = 1.0;

void vertex() {
	// Face the eye, preserving the hull's scale and the depth of the nozzle.
	vec3 origin = MODELVIEW_MATRIX[3].xyz;
	VERTEX = origin + VERTEX * length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX = mat4(1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float core = exp(-r*r * 120.0);
	float streak = exp(-abs(p.y) * 66.0 - abs(p.x) * 3.5);
	ALBEDO = mix(tint, vec3(1.0), core);
	ALPHA = (core + .85 * exp(-r * 5.0) + .38 * streak) * power * (1.0 - smoothstep(.72, 1.0, r));
}
