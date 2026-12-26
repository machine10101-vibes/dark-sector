shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 focus;
uniform float clock;
uniform vec3 flow;
uniform vec3 tint : source_color;
varying float strength;

void vertex() {
	// Instance centres wrap through a 32 m volume, matching origin rebases.
	vec3 q = MODEL_MATRIX[3].xyz;
	float seed = q.x+q.z;
	q += flow*clock*(.74+.24*sin(seed));
	q.x += .57*sin(clock*1.4+seed);
	q.z += .48*cos(clock*1.13+q.y);
	vec3 offset = mod(q-focus+vec3(16.,5.,16.),vec3(32.,10.,32.))-vec3(16.,5.,16.);
	strength = (1.-smoothstep(9.,15.,length(offset.xz)))*(1.-smoothstep(3.4,5.,abs(offset.y)));
	vec3 view = (VIEW_MATRIX*vec4(focus+offset,1.)).xyz;
	strength *= smoothstep(1.,4.,-view.z);
	POSITION = PROJECTION_MATRIX*vec4(view+VERTEX*(.7+.36*cos(seed)),1.);
}
void fragment() {
	float r = length(UV-.5)*2.;
	ALBEDO = tint*1.45;
	ALPHA = strength*(1.-smoothstep(.18,1.,r))*.81;
}
