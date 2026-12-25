shader_type spatial;

uniform sampler2D relief : source_color, filter_linear_mipmap;
uniform bool distant;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec3 contact;
uniform float cut = 0.0;
varying vec3 rock_pos;
varying vec3 weights;

void vertex() {
	rock_pos = VERTEX * 0.215 + 0.5;
	weights = pow(abs(NORMAL), vec3(4.0));
}

void fragment() {
	vec3 w = weights / max(dot(weights, vec3(1.0)), 0.0001);
	vec3 stone = texture(relief, rock_pos.zy).rgb * w.x
			+ texture(relief, rock_pos.xz).rgb * w.y
			+ texture(relief, rock_pos.xy).rgb * w.z;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0., 1.), 3.);
	float strata = dot(stone, vec3(.3, .5, .2));
	vec3 local = (rock_pos - .5) / .215;
	// World-independent stone grain. The same fissures affect the surface
	// normal, shadow and reflectance so ridges catch passing muzzle flashes.
	float relief_height = strata;
	float joint = 0.;
	if (!distant) {
		vec2 p = local.xz + vec2(.49, -.76) * local.y;
		float warp = texture(grain, p * .31).r;
		float beds = texture(grain, p * vec2(.66,1.17) + .19 * warp).r;
		float chips = texture(grain, p * 3.14 + beds * .2).r;
		joint = 1. - smoothstep(.005,.087,abs(beds - .48 + .085 * chips));
		relief_height = strata * .45 + beds * .31 + chips * .24 - joint * .16;
		vec3 dx = dFdx(VERTEX);
		vec3 dy = dFdy(VERTEX);
		vec3 u = cross(dy, NORMAL);
		vec3 v = cross(NORMAL, dx);
		float det = dot(dx, u);
		vec3 slope = dFdx(relief_height) * u + dFdy(relief_height) * v;
		float radius = length(MODEL_MATRIX[1].xyz);
		NORMAL = normalize(NORMAL - sign(det) * .048 * radius * slope / max(abs(det), .00001));
	}
	vec3 basalt = mix(vec3(.024,.035,.045), vec3(.34,.36,.37), smoothstep(.12,.73,relief_height));
	ALBEDO = (basalt + stone * .055) * (1. - joint * .58) * (distant ? COLOR.rgb : vec3(1.0));
	ROUGHNESS = .93 - .22 * relief_height;
	EMISSION = vec3(.09,.17,.22) * edge * (distant ? COLOR.b * .32 : .48);
	if (cut > 0.) {
		float d = distance(normalize(local), contact);
		float hot = 1. - smoothstep(.0, .73 + .49 * cut, d);
		float split = 1. - smoothstep(.006, .037, abs(strata - .33 + .08 * local.y));
		float pulse = 1. - smoothstep(.005, .06, abs(d - 1.65 * cut));
		EMISSION += vec3(1., .26, .035) * hot * (.13 + 1.6 * split + .66 * joint);
		EMISSION += vec3(.07, .7, 1.) * pulse * (.09 + strata * .45);
	}
}
