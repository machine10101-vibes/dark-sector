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
	float visibility = 1.-smoothstep(.09,.45,length(fwidth(wall)));
	float frame = smoothstep(.017,.049,abs(cell.x-.62));
	float rib = 1.-smoothstep(.03,.11,cell.x);
	float cap = step(extent.y - 7., block.y);
	float variation = fract(seed * .618);
	vec3 light = mix(vec3(.2,.7,1.), vec3(1.,.55,.15), step(.67, variation));
	vec3 steel = mix(vec3(.055,.1,.16), vec3(.42,.48,.54), variation);
	if (face.y > .5) {
		vec2 edge = min(block.xz, extent.xz - block.xz);
		float rim = min(edge.x, edge.y);
		vec2 hvac = fract(block.xz/17.);
		float roof_detail = 1.-smoothstep(.45,2.1,length(fwidth(block.xz)));
		float grille = step(.43,hvac.x)*step(.28,hvac.y)*step(4.,rim);
		float fan = smoothstep(.26,.6,fract(hvac.y*7.));
		ALBEDO = steel*(.42+.31*step(3.,rim)-roof_detail*grille*(.18+.27*fan));
		EMISSION = light * (1. - smoothstep(0., 1.2, abs(rim - 2.))) * .55;
	} else {
		float blend = smoothstep(.4, 1.6, length(fwidth(wall)));
		window *= mix(1.,frame,visibility);
		float base = smoothstep(0.,.28,block.y/max(1.,extent.y));
		ALBEDO = steel*(.48+.22*base+.3*cap+visibility*(.21*rib-.32*window));
		EMISSION = light * (mix(window*(.54+.68*n), .19, blend) * 1.19 + .24 * cap);
	}
	float ledge = (1.-smoothstep(.009,.042,abs(cell.y-.29)))*visibility*(1.-face.y);
	ALBEDO *= 1.-.66*ledge;
	EMISSION += light*visibility*cap*step(.83,n)*rib*1.38;
	METALLIC = .43;
	ROUGHNESS = .36;
}
