shader_type sky;

uniform sampler2D nebula : source_color, filter_linear_mipmap;

void sky() {
	// Mirror at the seam; rotate with the eye rather than the flight plane.
	vec2 uv = vec2(abs(fract(SKY_COORDS.x * 2.0 + 0.24) * 2.0 - 1.0), SKY_COORDS.y);
	float poles = smoothstep(0.0, 0.14, min(uv.y, 1.0 - uv.y));
	COLOR = mix(vec3(0.014, 0.022, 0.061), texture(nebula, uv).rgb * 0.84, poles);
}
