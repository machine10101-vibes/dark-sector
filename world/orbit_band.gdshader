shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// In units of planet radii. The mesh is an annulus in the equatorial plane.
uniform vec3 sunlight;
uniform vec3 dust : source_color;
varying vec3 offset;

void vertex() {
	offset = mat3(MODEL_MATRIX) * VERTEX / length(MODEL_MATRIX[0].xyz);
}

float band(float r, float lo, float hi, float aa) {
	return smoothstep(lo - aa, lo + aa, r) * (1.0 - smoothstep(hi - aa, hi + aa, r));
}

void fragment() {
	float r = length(offset);
	float aa = max(.001, fwidth(r) * .55);
	float lanes = .26 * band(r, 1.18, 1.36, aa) + .72 * band(r, 1.37, 1.66, aa)
			+ .52 * band(r, 1.71, 1.93, aa) + .17 * band(r, 1.96, 2.08, aa);
	lanes *= 1.0 - .82 * band(r, 1.814, 1.837, aa);
	float fine = (1.0 - smoothstep(.002, .009, aa)) * sin(r * 526.0 + 2.1 * sin(r * 37.0));
	float density = .71 + .12 * sin(77.0 * r) + .09 * sin(r * 179.) + .08 * fine;
	// A spoke of shadow on the anti-solar side, with a soft penumbra.
	float along = min(0., dot(offset, sunlight));
	float lit = smoothstep(.96, 1.04, length(offset - sunlight * along));
	vec3 pigment = mix(dust, vec3(.93, .96, 1.), .13 + .32 * sin(r * 15.) * sin(r * 15.));
	ALBEDO = mix(vec3(.035,.057,.10), pigment * density, lit);
	ALPHA = lanes * density;
}
