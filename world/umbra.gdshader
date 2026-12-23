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
	vec2 uv = .5 + EYEDIR.xz * vec2(.43, .47);
	vec3 mist = texture(nebula, uv).rgb;
	float cloud = dot(mist, vec3(.2, .42, .38));
	float stars = dust(plane * 27. + drift * .014) + dust(plane * 47. + drift * .055) * .65;
	// Far nebula drifts slower than the dust, and warms toward the rim fight.
	vec3 deep = texture(nebula, uv * .62 + vec2(.19, .11) + drift * .0000045).rgb;
	vec3 gas = pow(mist, vec3(1.2)) * .68 + pow(deep, vec3(1.35)) * vec3(.55, .62, .95);
	COLOR = vec3(.006, .012, .027) + vec3(.01, .06, .12) * cloud
		+ vec3(.56, .79, 1.) * stars * .6 + gas;
}
