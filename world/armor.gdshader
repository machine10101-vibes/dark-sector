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
	// Filter narrow grooves before they collapse to subpixel black lines.
	float blur = min(.12, footprint * .45);
	float seam = (1.0 - smoothstep(.006 - blur, .043 + blur, edge)) * close;
	float lip = (1. - smoothstep(.006, .027 + blur, abs(edge - .057))) * close;
	float grazing = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	// At distance the grille reads as a recess instead of a noisy stripe.
	float recess = step(.84, noise) * step(.24, cell.x) * step(cell.x, .76)
			* step(.24, cell.y) * step(cell.y, .68);
	float vents = recess * smoothstep(.33, .64, fract(cell.x * 12.));
	float panel = mix(.70, .51 + .36 * noise, close);
	panel *= 1. - seam * .64 - mix(.27 * recess, .62 * vents, fine) * close;
	vec3 alloy = paint * panel + vec3(.13, .16, .19) * lip;
	// Fasteners inset at the corners fade before their heads alias.
	vec2 stud = d - vec2(.135, .127);
	float rivet = (1. - smoothstep(.012, .043, length(stud))) * fine;
	alloy = mix(alloy, vec3(.22, .24, .26), rivet);
	float light_strip = step(.7, noise) * step(.10, cell.x) * step(cell.x, .31)
			* (1.0 - smoothstep(.016, .067, abs(cell.y - .84)));
	// Recessed bands of cabin lights along vertical hull panels.
	float windows = (1. - smoothstep(.05, .105, abs(cell.y - .45))) *
			step(.16, cell.x) * step(cell.x, .84) * step(.59, noise) *
			smoothstep(.24, .36, fract(cell.x * 6.)) * (1. - facing.y) * close;
	float reflection = smoothstep(.36, .58, abs(reflect(-VIEW, NORMAL).y));
	ALBEDO = glass ? paint * .25 : alloy;
	ROUGHNESS = glass ? .12 : mix(.48, .34 + noise * .23, close) + .18 * seam - .14 * lip;
	METALLIC = glass ? .64 : metal;
	EMISSION = trim * (glass ? .10 + .34 * reflection + .44 * grazing : light_strip * close * 1.15 + grazing * .18);
	EMISSION += vec3(1., .67, .29) * windows * .86;
}
