// Radius is in units of the host planet. Share the major gaps between
// the translucent ring and its projected shadow, including at low LOD.
float lane(float r, float lo, float hi, float aa) {
	return smoothstep(lo - aa, lo + aa, r) * (1. - smoothstep(hi - aa, hi + aa, r));
}

float ring_density(float r, float aa) {
	float bands = .22 * lane(r, 1.18, 1.36, aa) + .87 * lane(r, 1.363, 1.677, aa)
			+ .59 * lane(r, 1.73, 1.957, aa) + .16 * lane(r, 1.965, 2.087, aa);
	bands *= 1. - .86 * lane(r, 1.842, 1.856, aa);
	float fine = (1. - smoothstep(.001,.006,aa)) * sin(r * 643. + sin(r * 92.) * 2.);
	float ripple = sin(r * 137. + 4. * cos(r * 22.)) * (1. - smoothstep(.006,.02,aa));
	return bands * (.81 + .08 * sin(36. * r) + .11 * ripple + .09 * fine);
}
