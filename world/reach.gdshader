shader_type sky;
#include "res://world/deep_space.gdshaderinc"

uniform sampler2D nebula : source_color, filter_linear_mipmap;

uniform sampler2D vapor : filter_linear_mipmap, repeat_enable;


void sky() {
	// Blend three projections to avoid smearing stars at the poles of the orbit.
	vec3 d = EYEDIR;
	vec3 weight = pow(abs(d), vec3(6.0));
	weight /= dot(weight, vec3(1.0));
	vec3 x = texture(nebula, d.zy * vec2(.38, .47) + vec2(.43, .5)).rgb;
	vec3 y = texture(nebula, d.zx * vec2(.42, -.48) + vec2(.55, .49)).rgb;
	vec3 z = texture(nebula, d.xy * vec2(.45, .51) + vec2(.5, .55)).rgb;
	COLOR = (x * weight.x + y * weight.y + z * weight.z);
	vec3 galaxy = galactic_plane(d, vapor);
	// Keep open space dark enough to show the silhouette of sunlit dust.
	COLOR = vec3(.004,.009,.021) + pow(COLOR,vec3(1.48)) * vec3(.25,.31,.39) + galaxy;
	if (!AT_CUBEMAP_PASS) {
		COLOR += starlight(d) * (.62 + galaxy.b * 1.8);
	}
}
