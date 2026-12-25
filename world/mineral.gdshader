shader_type spatial;

uniform vec3 base : source_color;
uniform vec3 vein : source_color;
uniform float gloss;
varying vec3 stone;

void vertex() {
	stone = VERTEX;
}

void fragment() {
	float strata = dot(stone, vec3(.65, 1.4, .49)) + .18 * sin(stone.x * 3.1 + stone.z);
	float fissure = 1.0 - smoothstep(.01, .11, abs(fract(strata) - .5));
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0., 1.), 2.5);
	float facet = clamp(dot(NORMAL, normalize(vec3(.52,.63,.59))), 0., 1.);
	float light = .16 + .42 * facet + .48 * fissure + .57 * rim;
	ALBEDO = mix(base * .28, vein, .27 + .48 * fissure);
	ROUGHNESS = .58 - .42 * gloss;
	METALLIC = .23 + .45 * gloss;
	EMISSION = vein * light + pow(light, 3.) * vec3(.17,.22,.24);
}
