shader_type spatial;
render_mode unshaded, blend_mix, cull_back;
uniform vec3 tint : source_color;
uniform float integrity = 1.0;

void fragment() {
	float edge = pow(1.0 - abs(dot(VIEW,NORMAL)), 3.);
	float key = max(0.,dot(NORMAL,normalize(vec3(-.6,.81,.45))));
	float spec = pow(max(0., dot(NORMAL,normalize(VIEW+vec3(-.6,.81,.45)))), 18.);
	vec3 reflection = reflect(-VIEW,NORMAL);
	float softbox = exp(-22.*abs(reflection.y-.43)) + .65*exp(-32.*abs(reflection.y+.08));
	float rim = smoothstep(.64,.99,abs(reflection.x));
	vec3 metal = COLOR.rgb*(.22+.81*key)+vec3(.64,.82,1.)*(.22*spec+.32*softbox+.09*rim);
	vec3 shell = mix(metal,metal*tint,.19) + tint*(.028 + .28*edge);
	vec3 glow = mix(vec3(.19,.015,.003),tint*1.10+vec3(.11),integrity);
	ALBEDO = COLOR.a < .5 ? glow : shell*(.44+.56*integrity);
	ALPHA = .995;
}
