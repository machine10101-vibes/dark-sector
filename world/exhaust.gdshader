shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never;

uniform vec3 tint : source_color;
varying float intensity;

void vertex() {
	// The local cylinder runs from the engine seat at -1 to the tip at +1.
	intensity = 0.5 - VERTEX.y * 0.5;
}

void fragment() {
	float core = max(dot(NORMAL, VIEW), 0.0);
	ALBEDO = mix(tint, vec3(1.0), smoothstep(0.5, 1.0, intensity) * core) * (1.0 + intensity * 0.7);
	ALPHA = intensity * intensity * (0.18 + core * 0.82);
}
