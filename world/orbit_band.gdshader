shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://world/ring_density.gdshaderinc"

uniform vec3 sunlight;
uniform vec3 dust : source_color;
varying vec3 offset;

void vertex() {
	offset = mat3(MODEL_MATRIX) * VERTEX / length(MODEL_MATRIX[0].xyz);
}

void fragment() {
	float r = length(offset);
	float aa = max(.001, fwidth(r) * .56);
	float density = ring_density(r, aa);
	// Trace the light ray past the planet. Keep a penumbra along its limb.
	float along = min(0., dot(offset, sunlight));
	float lit = smoothstep(.966,1.034,length(offset - sunlight * along));
	float grazing = 1. - abs(dot(NORMAL,VIEW));
	vec3 pigment = mix(dust, vec3(.98,.915,.815), .56 + .21 * sin(r * 21.));
	float lanes = (.16*sin(436.*r)+.11*sin(219.*r+.7*sin(17.*r)))*(1.-smoothstep(.002,.009,aa));
	pigment *= vec3(.76,.84,.98)+vec3(.26,.17,.068)*sin(39.*r)+lanes;
	density *= 1.+.56*lanes;
	ALBEDO = mix(vec3(.016,.024,.038), pigment * (.53 + .47 * density), lit);
	ALPHA = clamp(density * (1. + .39 * grazing), 0., .98);
}
