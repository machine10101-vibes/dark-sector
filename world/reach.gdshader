shader_type sky;

uniform sampler2D nebula : source_color, filter_linear_mipmap;

void sky() {
	// Blend three projections to avoid smearing stars at the poles of the orbit.
	vec3 d = EYEDIR;
	vec3 weight = pow(abs(d), vec3(6.0));
	weight /= dot(weight, vec3(1.0));
	vec2 scale = vec2(0.42, 0.54);
	vec3 x = texture(nebula, d.zy * scale + vec2(0.5, 0.66)).rgb;
	vec3 y = texture(nebula, d.xz * scale + vec2(0.49, 0.77)).rgb;
	vec3 z = texture(nebula, d.xy * scale + vec2(0.5, 0.64)).rgb;
	COLOR = (x * weight.x + y * weight.y + z * weight.z) * 0.92;
}
