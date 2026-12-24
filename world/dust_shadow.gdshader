shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;

// Local dust shadow in the light shaft, below all playable objects.
void fragment() {
	float along = UV.y;
	float side = abs(UV.x * 2.0 - 1.0);
	float width = .51 + along * .42;
	float shade = 1.0 - smoothstep(width * .44, width, side);
	ALBEDO = vec3(.005,.018,.022);
	ALPHA = shade * smoothstep(0., .085, along) * (1. - smoothstep(.08, 1., along)) * .23;
}
