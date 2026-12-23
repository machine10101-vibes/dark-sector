shader_type sky;

uniform sampler2D nebula : source_color, filter_linear_mipmap;

void sky() {
	// Blend three projections to avoid smearing stars at the poles of the orbit.
	vec3 d = EYEDIR;
	vec3 weight = pow(abs(d), vec3(6.0));
	weight /= dot(weight, vec3(1.0));
	vec3 x = texture(nebula, d.zy * vec2(.38, .47) + vec2(.43, .5)).rgb;
	vec3 y = texture(nebula, d.zx * vec2(.42, -.48) + vec2(.55, .49)).rgb;
	vec3 z = texture(nebula, d.xy * vec2(.45, .51) + vec2(.5, .55)).rgb;
	COLOR = (x * weight.x + y * weight.y + z * weight.z);
	// Deepen the gaps and lift the gas, so hulls read against the cloud.
	COLOR = pow(COLOR, vec3(1.16)) * vec3(1.16, 1.19, 1.3);
}
