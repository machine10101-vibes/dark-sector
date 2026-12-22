shader_type spatial;

// Instanced blocks share metre-scale floors even when the footprints differ.
varying vec3 block;
varying vec3 extent;
varying vec3 face;
varying float seed;

void vertex() {
	extent = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	block = (VERTEX + .5) * extent;
	face = abs(NORMAL);
	seed = float(INSTANCE_ID);
}

void fragment() {
	vec2 wall = (face.x > .5 ? block.zy : block.xy) / vec2(6., 8.);
	vec2 cell = fract(wall);
	float n = fract(sin(dot(floor(wall), vec2(14.12, 78.27)) + seed) * 643.5);
	float window = step(.26, cell.x) * step(.38, cell.y) * step(cell.y, .85) * step(.38, n);
	float cap = step(extent.y - 7., block.y);
	float variation = fract(seed * .618);
	vec3 light = mix(vec3(.2,.7,1.), vec3(1.,.55,.15), step(.67, variation));
	vec3 steel = mix(vec3(.055,.1,.16), vec3(.42,.48,.54), variation);
	if (face.y > .5) {
		vec2 edge = min(block.xz, extent.xz - block.xz);
		float rim = min(edge.x, edge.y);
		ALBEDO = steel * (.4 + .36 * step(3., rim));
		EMISSION = light * (1. - smoothstep(0., 1.2, abs(rim - 2.))) * .55;
	} else {
		float blend = smoothstep(.4, 1.6, length(fwidth(wall)));
		ALBEDO = steel * (.65 + .35 * cap);
		EMISSION = light * (mix(window, .19, blend) * 1.4 + .38 * cap);
	}
	METALLIC = .43;
	ROUGHNESS = .36;
}
