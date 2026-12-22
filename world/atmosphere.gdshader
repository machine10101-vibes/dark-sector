shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_front, shadows_disabled;

uniform vec3 sunlight;
uniform vec3 atmosphere : source_color;

void fragment() {
	// The opaque planet masks the far side of a 6% larger shell. Compute the
	// ray's closest radius so the falloff also holds up at low altitude.
	float cosine = dot(normalize(NORMAL), VIEW);
	float height = max(0.0, 1.06 * sqrt(max(0.0, 1.0 - cosine * cosine)) - 1.0);
	vec3 sun = mat3(VIEW_MATRIX) * sunlight;
	float daylight = smoothstep(-0.3, 0.95, dot(NORMAL, sun));
	ALBEDO = mix(atmosphere, vec3(0.85, 0.95, 1.0), exp(-height * 300.0) * 0.7);
	ALPHA = (0.07 + 0.93 * daylight) * exp(-height * 82.0) * smoothstep(0.0, 0.15, abs(cosine));
}
