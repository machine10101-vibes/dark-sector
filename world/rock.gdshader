shader_type spatial;
#include "res://world/relief.gdshaderinc"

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

float mineral_noise(vec3 p, vec3 w) {
	return dot(w,vec3(texture(grain,p.yz).r,texture(grain,p.zx).r,texture(grain,p.xy).r));
}

// Shallow micrometeorite pits. Limit the offset and radius to stay inside
// each cell, fading unresolved rims before they can sparkle in motion.
float impact(vec2 point) {
	vec2 id = floor(point);
	vec3 h = fract(id.xyx * vec3(.137,.182,.113));
	h += dot(h,h.yzx + 21.8);
	vec3 rnd = fract((h.xxy + h.yzz) * h.zyx);
	vec2 uv = fract(point) - .3 - .4 * rnd.xy;
	float r = .055 + .174 * rnd.z;
	float width = max(.03, length(fwidth(point)));
	float d = length(uv);
	float lip = 1. - smoothstep(0.,width,abs(d - r));
	float pit = 1. - smoothstep(.025,r,d);
	return (lip * .43 - pit) * smoothstep(.23,.89,rnd.z) * (1. - smoothstep(.06,.3,width));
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
	float sediment = 0.;
	if (!distant) {
		vec3 axis = abs(normalize(local));
		axis *= axis;
		float warp = mineral_noise(local * .43, axis);
		float beds = mineral_noise(local * vec3(1.05,1.8,.96) + .21 * warp, axis);
		float chips = mineral_noise(local * 4.3 + beds * .33, axis);
		vec3 p = local * 5.;
		float pits = dot(axis,vec3(impact(p.yz),impact(p.zx),impact(p.xy)));
		joint = 1. - smoothstep(.007,.074,abs(beds - .44 - .125 * warp + .072 * chips));
		relief_height = strata * .28 + beds * .39 + chips * .33 - joint * .16 + pits * .31;
		float crush = smoothstep(.55,.68,chips*.56+beds*.44);
		relief_height += .086*crush;
		stone += vec3(.62,.37,.19)*crush;
		float cleavage = abs(sin(local.y*8.+local.x*4.+warp*3.2+chips*.79));
		float seam = (1.-smoothstep(.016,.14,cleavage))*smoothstep(.32,.64,beds);
		stone = mix(stone,vec3(.41,.24,.105)*(.5+chips),seam);
		stone *= .69+.48*warp+.25*pits;
		relief_height += seam*.073;
		float layer = local.y*21.+local.z*6.+beds*6.+warp*10.;
		sediment = sin(layer)*(1.-smoothstep(.5,2.7,fwidth(layer)));
		relief_height += sediment*.043;
		NORMAL = relief_normal(VERTEX,NORMAL,.022*length(MODEL_MATRIX[1].xyz)*relief_height);
	}
	vec3 basalt = mix(vec3(.024,.035,.045), vec3(.42,.39,.35), smoothstep(.17,.74,relief_height));
	ALBEDO = (basalt * .73 + stone * .18) * (1. - joint * .58) * (distant ? COLOR.rgb : vec3(1.0));
	ALBEDO *= 1.+vec3(.22,.13,.06)*sediment;
	ROUGHNESS = .93 - .22 * relief_height;
	EMISSION = vec3(.11,.23,.32) * edge * (distant ? COLOR.b * .32 : .48);
	if (cut > 0.) {
		float d = distance(normalize(local), contact);
		float hot = 1. - smoothstep(.0, .73 + .49 * cut, d);
		float split = 1. - smoothstep(.006, .037, abs(strata - .33 + .08 * local.y));
		float pulse = 1. - smoothstep(.005, .06, abs(d - 1.65 * cut));
		EMISSION += vec3(1., .26, .035) * hot * (.13 + 1.6 * split + .66 * joint);
		EMISSION += vec3(.07, .7, 1.) * pulse * (.09 + strata * .45);
	}
}
