shader_type sky;

uniform sampler2D nebula : source_color, filter_linear_mipmap, repeat_disable;

// A distant star field. Keep the projection independent of the moving
// dust and rocks so that stars stay sharp, even near the horizon.
void sky() {
	vec3 d = EYEDIR;
	vec2 ray = vec2(d.x, dot(d, vec3(0., .78, -.626)));
	// Compress the outer rays so an oblique view cannot cross a texture edge.
	vec2 uv = vec2(.50, .51) + ray * vec2(.56, -.65) / (1. + vec2(.16, .36) * ray * ray);
	vec3 stars = texture(nebula, uv).rgb;
	vec3 far_cloud = texture(nebula, vec2(.81, .88) - uv.yx * vec2(.68, .84)).rgb;
	float ridge = ray.y - ray.x * .38 + far_cloud.b * .23;
	float band = exp(-abs(ridge) * 5.);
	float veil = smoothstep(.06, .5, stars.b + far_cloud.g * .38);
	vec3 gas = mix(vec3(.055, .18, .30), vec3(.46, .18, .095),
			smoothstep(.02, .28, ridge)) * band * veil;
	COLOR = vec3(.007, .011, .029) + stars * vec3(.58, .46, .55)
			+ gas * .56 + far_cloud * vec3(.16, .13, .24);
}
