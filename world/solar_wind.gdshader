shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_draw_never, shadows_disabled;

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform float phase;
uniform float shell;

void fragment() {
	// Project each ray onto the plane through the star. This keeps the limb
	// matched to the photosphere even at the edge of a wide camera.
	vec3 n = normalize(VERTEX - (VIEW_MATRIX * MODEL_MATRIX)[3].xyz);
	vec3 tangent = n - VIEW * dot(n, VIEW);
	float h = max(0., length(tangent) * shell - 1.);
	vec3 dir = mat3(INV_VIEW_MATRIX) * tangent / max(length(tangent),.0001);
	vec2 p = dir.xy + dir.z * vec2(.73,-.56);
	float filament = texture(grain,p * .83 + .04 * sin(phase) - .19 * h).r;
	float plume = texture(grain,p * 3.8 - .41 * h + .24 * filament).r;
	float wisps = smoothstep(.24,.82,.59 * filament + .41 * plume);
	float rays = exp(-h * (12. - 8. * wisps)) * (.26 + .58 * wisps);
	float arc = abs(h - .25 * max(0.,filament - .42) - .026 * plume);
	float loop = (1. - smoothstep(.002,.021,arc)) * smoothstep(.46,.74,plume);
	vec3 heat = vec3(1.,.72,.33) * exp(-h * 46.) * .86;
	heat += vec3(1.,.45,.092) * (rays + .62 * loop + exp(-h * 2.9) * .22);
	ALBEDO = heat * (1. - smoothstep(.98,shell - 1.,h));
	ALPHA = 1.;
}
