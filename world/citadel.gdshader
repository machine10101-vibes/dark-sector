shader_type spatial;
render_mode unshaded, blend_mix, depth_prepass_alpha;
uniform vec3 tint : source_color;
uniform float hull_scale = 1.0;
varying vec3 local;
void vertex() {
	local = VERTEX * hull_scale;
}
void fragment() {
	float edge = pow(1.0-abs(dot(NORMAL, VIEW)), 2.0);
	float key = max(0.,dot(NORMAL, normalize(vec3(-.5,.7,.6))));
	// Use keel lengths so the transverse frames stay legible across hulls.
	vec2 grid = local.xz*vec2(14.,9.);
	vec2 lines = 1.-smoothstep(vec2(.012),vec2(.012)+max(fwidth(grid),vec2(.001)),abs(fract(grid+.5)-.5));
	float frame = max(lines.x,.58*lines.y);
	float stripe = 1.-smoothstep(.001,.011,abs(abs(local.x)-.21));
	ALBEDO = tint*(.12+.38*key+.73*edge+.49*frame) + vec3(.48,.76,.97)*stripe;
	ALPHA = .16+.41*edge+.19*frame+.32*stripe;
}
