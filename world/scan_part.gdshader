shader_type spatial;
render_mode unshaded, blend_mix, cull_back;
uniform vec3 tint : source_color;
uniform float integrity = 1.0;

void fragment() {
	float edge = pow(1.0 - abs(dot(VIEW,NORMAL)), 3.);
	float key = max(0.,dot(NORMAL,normalize(vec3(-.6,.81,.45))));
	float spec = pow(max(0., dot(NORMAL,normalize(VIEW+vec3(-.6,.81,.45)))), 18.);
	vec3 metal = COLOR.rgb * (.36 + .75*key) + .36*spec;
	vec3 shell = mix(metal,metal*tint,.48) + tint*(.085 + .38*edge);
	vec3 glow = mix(tint*.36,tint*1.48 + vec3(.19),integrity);
	ALBEDO = COLOR.a < .5 ? glow : shell;
	ALPHA = .995;
}
