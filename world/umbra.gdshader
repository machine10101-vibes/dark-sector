shader_type sky;

uniform sampler2D nebula : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 drift;

vec3 hash3(vec2 id) {
	vec3 h = fract(id.xyx * vec3(.1031, .1030, .0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.xxy + h.yzz) * h.zyx);
}

float dust(vec2 p) {
	vec3 r = hash3(floor(p));
	vec2 d = fract(p) - (r.xy * .82 + .09);
	return smoothstep(.67, .97, r.z) * exp(-dot(d, d) * 330.);
}

float haze(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.), vec2(1.), fract(p));
	return mix(mix(hash3(i).x, hash3(i+vec2(1.,0.)).x, f.x),
			mix(hash3(i+vec2(0.,1.)).x, hash3(i+1.).x, f.x), f.y);
}

void sky() {
	vec2 plane = EYEDIR.xz / max(-EYEDIR.y, .12);
	vec2 p = plane * .48 + drift * .0006;
	vec2 skew = vec2(p.x + .48*p.y, p.y - .4*p.x);
	float billows = haze(skew*2.2) * .55 + haze(p*5.6) * .3 + haze(p*13.) * .15;
	float shafts = haze(skew*vec2(8.,1.3) + billows*.8);
	vec2 uv = .5 + EYEDIR.xz * vec2(.43, .47);
	vec3 mist = texture(nebula, uv + billows*.05).rgb;
	vec3 deep = texture(nebula, uv*.62 + vec2(.19, .11) + drift*.0000045).rgb;
	float gas = smoothstep(.16, .92, billows*.7 + shafts*.28 + mist.g*.32);
	vec3 fog = mix(vec3(.028,.063,.082), vec3(.235,.36,.36), gas);
	float specks = dust(plane * 25. + drift * .016);
	float grit = dust(plane * 42. + drift * .05);
	COLOR = fog * (1. - grit * .85) + mist * .32 + deep * vec3(.14,.18,.26) + vec3(.41,.68,.75) * specks * .36;
}
