shader_type spatial;

// Rebuild the yard's object-space panel joints, lost on export to glTF.
uniform vec3 paint : source_color;
uniform vec3 trim : source_color;
uniform float panel_scale = 1.0;
uniform float metal = 0.4;
uniform bool glass;
varying vec3 hull;
varying vec3 facing;

void vertex() {
	hull = VERTEX;
	facing = abs(NORMAL);
}

void fragment() {
	// Project onto the dominant face, including bow and engine bulkheads.
	vec2 plane = facing.y > facing.z ? hull.xz : hull.xy;
	if (facing.x > max(facing.y, facing.z)) {
		plane = hull.zy;
	}
	vec2 deck = plane * vec2(.23, .49) * panel_scale;
	float footprint = max(length(dFdx(deck)), length(dFdy(deck)));
	float close = 1.0 - smoothstep(.12, .48, footprint);
	// Louvres are twelve to a panel: drop them long before they alias to specks.
	float fine = 1.0 - smoothstep(.015, .055, footprint);
	deck.x += .37 * mod(floor(deck.y), 3.0);
	vec2 id = floor(deck);
	vec3 h = fract(id.xyx * vec3(.1031, .1030, .0973));
	h += dot(h, h.yzx + 33.33);
	float noise = fract((h.x + h.y) * h.z);
	vec2 cell = fract(deck);
	vec2 d = min(cell, 1.0 - cell) * vec2(2.0, 1.0);
	float edge = min(d.x, d.y);
	float seam = 1.0 - smoothstep(.006, .043, edge);
	float lip = smoothstep(.022, .042, edge) * (1.0 - smoothstep(.042, .065, edge));
	float grazing = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float vents = step(.84, noise) * step(.24, cell.x) * step(cell.x, .76)
			* step(.24, cell.y) * step(cell.y, .68) * smoothstep(.33, .64, fract(cell.x * 12.));
	float panel = mix(.77, (.61 + .30 * noise) * (1. - seam * .72 - vents * .56 * fine - vents * .2 * (1. - fine)) + lip * .13, close);
	vec3 alloy = paint * panel;
	float light_strip = step(.7, noise) * step(.10, cell.x) * step(cell.x, .31)
			* (1.0 - smoothstep(.016, .067, abs(cell.y - .84)));
	ALBEDO = glass ? paint * .25 : alloy;
	ROUGHNESS = glass ? .13 : .31 + noise * .24 + .13 * seam;
	METALLIC = glass ? .64 : metal;
	EMISSION = trim * (glass ? .25 + .45 * grazing : light_strip * close * 1.25 + grazing * .24);
}
