shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec3 tint : source_color = vec3(1.0, 0.85, 0.55);
uniform float heat = 1.0;

void fragment() {
	float core = pow(max(dot(NORMAL, VIEW), 0.0), 0.65);
	float plasma = smoothstep(.49,.98,core);
	float corona = exp(-abs(core-.48)*10.);
	float ripple = .5+.5*sin(37.7*UV.y-23.*TIME);
	ALBEDO = mix(tint,vec3(1.,.96,.88),plasma*.87);
	ALBEDO += tint*(.35*corona+.3*ripple*plasma);
	ALPHA = min(1.,(.09+.69*core+.21*plasma+.13*corona)*heat);
}
