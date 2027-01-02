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
	vec2 grid = local.xz*vec2(18.,13.);
	vec2 lines = 1.-smoothstep(vec2(.012),vec2(.012)+max(fwidth(grid),vec2(.001)),abs(fract(grid+.5)-.5));
	float frame = max(lines.x,.58*lines.y);
	float stripe = 1.-smoothstep(.001,.011,abs(abs(local.x)-.21));
	// Bright transverse ribs, staggered service lights and a raised keel.
	float rib = 1.-smoothstep(.008,.026+fwidth(local.x),abs(fract(local.x*6.+.5)-.5));
	float spine = 1.-smoothstep(.009,.018,abs(local.z));
	float portholes = step(.4,fract(local.x*39.))*step(.096,abs(local.z));
	float rails = 1.-smoothstep(.001,.009,abs(abs(local.z)-.118));
	float dashes = rails*portholes;
	float frost = edge+.46*frame+.51*rib;
	ALBEDO = tint*(.17+.31*key+.74*frost)+vec3(.65,.86,1.)*(stripe+.41*spine)
		+vec3(1.,.46,.06)*dashes;
	ALPHA = clamp(.16+.40*frost+.4*stripe+.52*dashes+.26*spine,.13,.93);
}
