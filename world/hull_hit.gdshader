shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;

uniform vec3 impact;
uniform float radius;
uniform float life;
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float d = distance(world_pos, impact) / radius;
	float wave = 1.0 - smoothstep(0.0, 0.23, abs(d - (1.0 - life) * 1.7));
	float burn = 1.0 - smoothstep(0.15, 1.4, d);
	float rim = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 2.0);
	ALBEDO = mix(vec3(1.0, 0.12, 0.02), vec3(1.0, 0.87, 0.56), burn * life);
	ALPHA = life * (burn * 0.6 + wave * 0.55 + rim * 0.3);
}
