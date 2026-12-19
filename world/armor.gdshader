shader_type spatial;

// Rebuild the yard's object-space panel joints, lost on export to glTF.
uniform vec3 paint : source_color;
uniform vec3 trim : source_color;
varying vec3 hull;
varying vec3 facing;

void vertex() {
	hull = VERTEX;
	facing = abs(NORMAL);
}

void fragment() {
	vec2 deck = vec2(hull.x, facing.y > facing.z ? hull.z : hull.y) * vec2(.22, .47);
	deck.x += .45 * mod(floor(deck.y), 2.0);
	vec2 id = floor(deck);
	vec2 cell = abs(fract(deck) - .5);
	float noise = fract(sin(dot(id, vec2(53.3, 99.7))) * 3745.19);
	float seam = smoothstep(.42, .5, max(cell.x, cell.y));
	float grazing = pow(1.0 - max(0.0, dot(NORMAL, VIEW)), 3.0);
	vec3 alloy = paint * (.36 + .24 * noise) * mix(1., .52, seam);
	ALBEDO = alloy + vec3(.012, .022, .042);
	ROUGHNESS = .32 + noise * .29;
	METALLIC = .43;
	float slit = step(.86, noise) * step(.28, cell.x) * (1.0 - smoothstep(.04, .14, cell.y));
	EMISSION = trim * (slit * 1.4 + grazing * .34);
}
