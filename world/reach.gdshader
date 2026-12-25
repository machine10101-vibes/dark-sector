shader_type sky;

uniform sampler2D nebula : source_color, filter_linear_mipmap;

uniform sampler2D vapor : filter_linear_mipmap, repeat_enable;
uniform bool in_flight;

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
	if (in_flight) {
		// Continuous projection across the horizon as the camera orbits.
		vec2 p = d.xz + d.y * vec2(.34, -.39);
		float n = texture(vapor, p * .35).r;
		float wisp = texture(vapor, p * 1.26 + n * .22).r;
		float veil = smoothstep(.23,.74, .61 * n + .39 * wisp);
		float light = smoothstep(-.8,.38, d.x - d.z * .5);
		vec3 fog = mix(vec3(.039,.09,.145), vec3(.19,.28,.39), light * (.46 + .49 * veil));
		COLOR = COLOR * vec3(.39,.42,.46) + fog * (.57 + .32 * veil);
	}
}
