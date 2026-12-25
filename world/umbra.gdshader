shader_type sky;
#include "res://world/deep_space.gdshaderinc"

uniform sampler2D nebula : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D vapor : filter_linear_mipmap, repeat_enable;
uniform bool ember;

// Incoming starlight grazes layered dust. The folds and the thin rays share
// a direction with the shadows projected from the nearby rock shelf.
void sky() {
	vec3 d = EYEDIR;
	vec2 ray = vec2(d.x, dot(d, vec3(0., .78, -.626)));
	vec2 uv = vec2(.50, .51) + ray * vec2(.56, -.65) / (1. + vec2(.16, .36) * ray * ray);
	vec3 stars = texture(nebula, uv).rgb;
	vec2 p = vec2(ray.x + ray.y, ray.x - ray.y);
	float fold = texture(vapor, p * vec2(.27,.52) + .38).r;
	float lace = texture(vapor, p * 1.52 + fold * .24).r;
	float cloud = smoothstep(.19,.87, fold * .62 + lace * .38);
	float lamp = smoothstep(-.49, .94, p.x + cloud * .27);
	float shaft = texture(vapor, p * vec2(.10,1.67) + .4).r;
	float depth = lamp * (.35 + .20 * cloud + .19 * shaft * shaft);
	vec3 deep = ember ? vec3(.046,.012,.023) : vec3(.007,.018,.036);
	vec3 haze = ember ? vec3(.79,.39,.28) : vec3(.27,.44,.43);
	vec3 dust = mix(deep, haze, depth) + cloud * vec3(.017,.032,.048);
	vec3 behind = stars * vec3(.14,.18,.2) + galactic_plane(d, vapor) * .55;
	if (!AT_CUBEMAP_PASS) {
		behind += starlight(d) * .59;
	}
	COLOR = dust + behind * (1. - .72 * lamp);
}
