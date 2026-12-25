shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_front, shadows_disabled;

uniform vec3 sunlight;
uniform vec3 atmosphere : source_color;

void fragment() {
	// Evaluate sunlight at the tangent of the ray, not the far shell.
	vec3 outward = normalize(VERTEX - (VIEW_MATRIX * MODEL_MATRIX)[3].xyz);
	float cosine = dot(outward, VIEW);
	vec3 tangent = outward - VIEW * cosine;
	float height = max(0., 1.06 * length(tangent) - 1.);
	vec3 sun = mat3(VIEW_MATRIX) * sunlight;
	float day = smoothstep(-.21, .52, dot(normalize(tangent),sun));
	float forward = pow(max(0.,dot(-VIEW,sun)), 6.);
	vec3 scatter = mix(atmosphere, vec3(.91,.97,1.), .67 * exp(-height * 302.));
	ALBEDO = scatter * (.045 + day + .32 * forward);
	ALPHA = (.72 * exp(-height * 116.) + .26 * exp(-height * 52.)) * (1. - smoothstep(.04,.06,height));
}
