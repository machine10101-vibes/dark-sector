shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 tint : source_color;
uniform float phase;
void fragment() {
	vec2 p = UV*2.0-1.0;
	float radius = length(p);
	float disturbance = texture(grain,p*.39+vec2(.4,.2)).r;
	vec2 wind = p / max(radius,.04);
	float flow = texture(grain,p*.68-wind*phase*2.4).r;
	float envelope = smoothstep(.19,.46,phase)*(1.-smoothstep(.56,.84,phase));
	float front = 1.-smoothstep(.12,.41,abs(radius-(phase-.19)*1.55+.18*(disturbance-.5)));
	ALBEDO = tint*(.87+.34*flow);
	ALPHA = envelope * (front*.58+.27) * smoothstep(.16,.74,flow) * (1.-smoothstep(.61,.98,radius));
}
