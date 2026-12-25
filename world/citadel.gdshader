shader_type spatial;
render_mode unshaded, blend_mix, depth_prepass_alpha;
uniform vec3 tint : source_color;
varying vec3 local;
void vertex() {
	local = VERTEX;
}
void fragment() {
	float edge = pow(1.0-abs(dot(NORMAL, VIEW)), 2.0);
	float scan = pow(max(0., cos(local.x * .72)), 22.);
	float light = max(0.,dot(NORMAL, normalize(vec3(-.5,.7,.6))));
	ALBEDO = tint * (.16 + .39*light + .46*edge + .19*scan);
	ALPHA = .24 + .4*edge + .13*scan;
}
