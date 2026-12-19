shader_type sky;

uniform sampler2D nebula : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 drift;

// Dust at two depths slides past the eye rather than rotating with the keel.
float dust(vec2 p) {
	vec2 id = floor(p);
	vec3 h = fract(id.xyx * vec3(.1031, .1030, .0973));
	h += dot(h, h.yzx + 33.33);
	vec3 r = fract((h.xxy + h.yzz) * h.zyx);
	vec2 d = fract(p) - (r.xy * .82 + .09);
	return smoothstep(.89, 1., r.z) * exp(-dot(d, d) * 430.);
}

void sky() {
	vec2 plane = EYEDIR.xz / max(-EYEDIR.y, .12);
	vec2 uv = plane * .26 + drift * .00006;
	vec3 mist = texture(nebula, uv + vec2(.53, .34)).rgb;
	float cloud = dot(mist, vec3(.2, .42, .38));
	float stars = dust(plane * 27. + drift * .014) + dust(plane * 47. + drift * .055) * .65;
	COLOR = vec3(.014, .034, .059) + vec3(.065, .135, .17) * cloud
		+ vec3(.26, .59, .77) * stars * .42 + mist * .054;
}
