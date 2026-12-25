shader_type spatial;

uniform sampler2D relief : source_color, filter_linear_mipmap;
uniform bool distant;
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
	vec3 basalt = mix(vec3(.064, .079, .115), vec3(.44, .4, .39), smoothstep(.05, .8, strata));
	float fault = 1. - smoothstep(.008, .033, abs(strata - .28));
	ALBEDO = (basalt + stone * .18) * (1. - fault * .27) * (distant ? COLOR.rgb : vec3(1.0));
	ROUGHNESS = .94 - .29 * strata;
	EMISSION = vec3(.06, .13, .22) * edge * (distant ? COLOR.b * .32 : .62);
	if (cut > 0.) {
		vec3 local = (rock_pos - .5) / .215;
		float d = distance(normalize(local), contact);
		float hot = 1. - smoothstep(.0, .73 + .49 * cut, d);
		float split = 1. - smoothstep(.006, .037, abs(strata - .33 + .08 * local.y));
		float pulse = 1. - smoothstep(.005, .06, abs(d - 1.65 * cut));
		EMISSION += vec3(1., .26, .035) * hot * (.44 + 2.1 * split);
		EMISSION += vec3(.07, .7, 1.) * pulse * (.22 + strata);
	}
}
