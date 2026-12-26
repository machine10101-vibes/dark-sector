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
	float eddy = sin(32.*UV.x + TIME*6. + travel*9.)*sin(57.*UV.x-TIME*4.3);
	float phase = travel * (26.-5.*travel) - .28*sin(TIME*17.) + .32*eddy;
	float cells = pow(max(0., cos(phase)), 3.) * hot;
	float sheath = exp(-abs(axis-.39-.07*eddy)*12.);
	float core = axis*axis*(.55+cells+.12*eddy)*hot;
	ALBEDO = mix(tint, vec3(.94, .98, 1.), min(1., core)) * (1. + cells * .6);
	ALPHA = hot * (.045 + .46 * axis + .43 * core + .18*sheath);
}
