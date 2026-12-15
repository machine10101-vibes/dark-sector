shader_type spatial;
render_mode unshaded;

uniform sampler2D surface_map : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 sunlight;
uniform vec3 atmosphere : source_color;
uniform vec3 glow : source_color;

void fragment() {
	vec4 terrain = texture(surface_map, UV);
	vec3 sun = mat3(VIEW_MATRIX) * sunlight;
	float incidence = dot(NORMAL, sun);
	float lit = smoothstep(-0.16, 0.92, incidence);
	float limb = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.0);
	vec3 haze = atmosphere * limb * (0.27 + 1.5 * lit);
	vec3 night = vec3(0.024, 0.033, 0.074);
	ALBEDO = night + terrain.rgb * (0.12 + 1.12 * sqrt(lit))
			+ glow * max(terrain.a - 0.02, 0.0) * 1.7 + haze;
}
