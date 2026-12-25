shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;

uniform vec3 tint : source_color;
varying float travel;

void vertex() {
	// Cylinder starts at the engine bell (-1) and ends at the tip (+1).
	travel = VERTEX.y * .5 + .5;
}

void fragment() {
	float axis = clamp(dot(NORMAL, VIEW), 0., 1.);
	float hot = 1. - travel;
	// Successive compression cells fade into a soft, coloured outer jet.
	float phase = travel * 18. - .28 * sin(TIME * 17.);
	float cells = pow(max(0., cos(phase)), 3.) * hot;
	float core = axis * axis * (.55 + cells) * hot;
	ALBEDO = mix(tint, vec3(.94, .98, 1.), min(1., core)) * (1. + cells * .6);
	ALPHA = hot * (.08 + .54 * axis + .36 * core);
}
