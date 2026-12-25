// Fixed celestial coordinates. Fade each projection before it can stretch
// stars along the horizon. No screen or time input, even during an orbit.
vec3 star_plane(vec2 uv, float scale, float seed) {
	vec2 cell = floor(uv * scale);
	vec3 h = fract(vec3(cell.xyx) * vec3(.1031, .11369, .13787) + seed);
	h += dot(h, h.yzx + 19.19);
	vec3 rnd = fract((h.xxy + h.yzz) * h.zyx);
	vec2 delta = (fract(uv * scale) - .2 - .6 * rnd.xy) / scale;
	float r2 = dot(delta, delta);
	float mag = pow(rnd.z, 6.);
	float giant = smoothstep(.985, 1., rnd.z);
	float core = exp(-r2 * (1950000. - 1400000. * mag));
	float scatter = exp(-r2 * 44000.) * giant;
	vec3 color = mix(vec3(.61,.77,1.), vec3(1.,.83,.61), smoothstep(.42,.91,rnd.y));
	return color * (core * mag * (1. + .57 * giant) + scatter * .13);
}

vec3 starlight(vec3 d) {
	vec3 w = pow(abs(d), vec3(5.));
	w /= dot(w, vec3(1.));
	// Use a different patch of sky in opposing hemispheres.
	vec3 stars = star_plane(d.yz + sign(d.x), 46., .31) * w.x
			+ star_plane(d.xz + sign(d.y), 53., .25) * w.y
			+ star_plane(d.xy + sign(d.z), 50., .74) * w.z;
	return stars;
}

// Faint stellar clouds divided by a filament of cold foreground dust.
// Using the full direction keeps both poles continuous.
float cloud_layer(sampler2D field, vec3 p, vec3 weight) {
	return dot(weight, vec3(texture(field,p.yz).r,texture(field,p.zx).r,texture(field,p.xy).r));
}

vec3 galactic_plane(vec3 d, sampler2D field) {
	vec3 pole = normalize(vec3(-.39,.78,-.52));
	float lat = dot(d, pole);
	vec3 w = pow(abs(d),vec3(4.));
	w /= dot(w,vec3(1.));
	vec3 p = d + vec3(.82,.21,-.41) * lat * .42;
	float billow = cloud_layer(field,p * .71, w);
	float lanes = cloud_layer(field,p * 1.9 + billow * .26,w);
	float grit = cloud_layer(field,p * 6.4 + lanes * .31,w);
	float warp = lat + .25 * (billow - .5) + .12 * (lanes - .5);
	float belt = exp(-abs(warp) * 6.5);
	float cloud = smoothstep(.21,.76, billow * .25 + lanes * .49 + grit * .26);
	float absorption = exp(-abs(warp + .026 * (grit - .5)) * 28.);
	vec3 gas = mix(vec3(.15,.31,.51), vec3(.63,.42,.31), smoothstep(.28,.84,billow + .25 * d.x));
	return gas * belt * (.035 + .8 * cloud) * (1. - .94 * absorption);
}
