shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform float phase;
varying vec3 sphere;

void vertex() {
	sphere = NORMAL;
}

float convection(vec3 p, vec3 weights) {
	return dot(weights, vec3(texture(grain,p.yz).r, texture(grain,p.zx).r, texture(grain,p.xy).r));
}

void fragment() {
	vec3 n = normalize(sphere);
	vec3 w = pow(abs(n), vec3(4.));
	w /= dot(w, vec3(1.));
	vec3 drift = vec3(sin(phase),cos(phase),sin(phase * .48)) * .11;
	float region = convection(n * .75 + .16, w);
	float plume = convection(n * 2.4 + region * .34 + drift, w);
	float cells = convection(n * 10. + plume * .44 - drift, w);
	float grain_light = convection(n * 21. + cells * .27 + drift, w);
	float active = smoothstep(.22,.79,.34 * plume + .39 * cells + .27 * grain_light);
	float spot = 1. - smoothstep(.22,.36,.66 * region + .22 * plume + .12 * cells);
	float limb = sqrt(clamp(dot(NORMAL,VIEW),0.,1.));
	vec3 light = mix(vec3(1.,.25,.034), vec3(1.44,1.16,.63), active);
	light += vec3(.54,.44,.23) * smoothstep(.54,.83,region) * plume;
	light *= vec3(.84,.63,.42) + limb * vec3(.29,.45,.69);
	float line = abs(cells+.14*grain_light-.56);
	float filament = exp(-line*43.)*smoothstep(.31,.65,region);
	light = light*(.72+.41*plume)+vec3(.95,.51,.18)*filament;
	float strand = exp(-abs(cells-.58+.19*plume-.09*grain_light)*88.);
	light *= .78+.29*grain_light+.24*active;
	light += vec3(.86,.27,.054)*strand*(.24+region);
	ALBEDO = light * (1. - spot * .79);
}
