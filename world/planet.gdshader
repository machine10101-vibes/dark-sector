shader_type spatial;
render_mode unshaded;

uniform sampler2D surface_map : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 sunlight;
uniform vec3 atmosphere : source_color;
uniform vec3 glow : source_color;

void fragment() {
	vec4 terrain = texture(surface_map, UV);
	vec3 sun = mat3(VIEW_MATRIX) * sunlight;
	float incidence = dot(normalize(NORMAL), sun);
	float lit = smoothstep(-0.09, 0.84, incidence);
	float horizon = 1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float scatter = smoothstep(-0.35, 0.64, incidence);
	vec3 haze = atmosphere * (pow(horizon, 3.2) * 0.56 + pow(horizon, 13.0)) * (0.06 + scatter);
	vec3 ice = vec3(0.70, 0.89, 1.0);
	haze += ice * pow(horizon, 19.0) * scatter * 0.8;
	// Alpha holds lava/city lights, not opacity. Let the dark side stay dark.
	vec3 night = vec3(0.009, 0.018, 0.044);
	vec3 ground = terrain.rgb * (0.046 + 0.92 * sqrt(lit));
	float fissure = smoothstep(0.075, 0.94, terrain.a);
	ALBEDO = night + ground + glow * fissure * (0.8 - lit * 0.35) + haze;
}
