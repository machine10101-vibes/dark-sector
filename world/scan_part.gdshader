shader_type spatial;
render_mode unshaded, blend_mix, cull_back;
uniform vec3 tint : source_color;
varying vec3 local;
void vertex() { local = VERTEX; }
void fragment() {
	float edge = pow(1.0 - abs(dot(VIEW,NORMAL)), 2.);
	float key = max(0.,dot(NORMAL,normalize(vec3(-.6,.81,.45))));
	float stripes = smoothstep(.83,.97,cos(local.x*2.8+local.z*.4));
	ALBEDO = tint * (.20 + .52*key + .19*stripes + .63*edge) + vec3(.04,.06,.09) * key;
	ALPHA = .93;
}
