shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;

// A hull screen. It is only seen where something touches it: a hexagon lattice
// lights around the hit, a ripple runs over the shell, and the last hit breaks it.
uniform vec3 tint : source_color = vec3(0.42, 0.72, 1.0);
uniform vec3 toward = vec3(1.0, 0.0, 0.0);
uniform float hit = 0.0;
uniform vec2 extent = vec2(1.0);
uniform float steady = 0.0;
uniform float parry = 0.0;
uniform float broken = 0.0;
uniform float cells = 7.0;
uniform float clock = 0.0;
varying vec3 shell;

void vertex() {
	shell = VERTEX;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// xy: cell id, z: distance to the nearest wall.
vec3 lattice(vec2 p) {
	vec2 s = vec2(1.0, 1.7320508);
	vec4 center = floor(vec4(p, p - vec2(0.5, 1.0)) / s.xyxy) + 0.5;
	vec4 local = vec4(p - center.xy * s, p - (center.zw + 0.5) * s);
	bool first = dot(local.xy, local.xy) < dot(local.zw, local.zw);
	vec2 d = abs(first ? local.xy : local.zw);
	return vec3(first ? center.xy : center.zw + 0.5, 0.5 - max(d.x, dot(d, s * 0.5)));
}

void fragment() {
	vec3 p = normalize(shell);
	// Octahedral unfolding keeps the cells even over the upper shell.
	vec2 flat_map = p.xz / (abs(p.x) + abs(p.y) + abs(p.z));
	vec3 hex = lattice(flat_map * cells);
	float aa = clamp(fwidth(hex.z), .015, .14);
	float wall = 1.0 - smoothstep(.02, .05 + aa, hex.z);
	float grain = hash(hex.xy);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.4);
	float away = acos(clamp(dot(p, normalize(toward)), -1.0, 1.0));
	float patch_glow = exp(-away * away * 2.2) * hit;
	float front = (away - (1.0 - hit) * 2.9) * 5.0;
	float ripple = exp(-front * front) * hit;
	float body = wall * 0.75 + 0.16 + edge * 0.5;
	float glow = body * (patch_glow * 1.5 + ripple * 0.8);
	// Aegis only covers the front 120 degrees. Fade the lattice at
	// the shoulders while keeping ordinary hull screen hits omnidirectional.
	vec2 plane = p.xz * extent;
	float forward = plane.x / max(length(plane), .001);
	float guard = smoothstep(.46, .57, forward) * steady;
	float shoulder = 1. - smoothstep(.01, .07, abs(forward - .53));
	float sweep = fract(flat_map.x * 1.7 - clock * .85 + grain * .07);
	float band = smoothstep(.68, .95, sweep) * (1. - smoothstep(.95, 1., sweep));
	glow += guard * (.055 + edge * .62 + wall * (.31 + band * .34) + band * .09);
	glow += steady * shoulder * (.14 + .32 * wall);
	glow += guard * parry * (.45 * ripple + .28 * wall);
	// Polarized double front and delayed rings around the point of impact.
	float arc = abs(forward-.53);
	float rim = exp(-arc*42.)+.45*exp(-abs(arc-.054)*85.);
	float echo = exp(-abs(away-(1.-hit)*1.64)*26.)*hit;
	glow += steady*rim*(.25+.51*parry)+echo*(.21+.56*wall);
	glow += patch_glow*hit*pow(1.-wall,3.)*.19*grain;
	float ring = exp(-abs(away-.42-.32*(1.-hit))*47.)*hit;
	float cap = exp(-abs(away-.16)*29.)*hit;
	glow += (.32*ring+.17*cap+.26*wall*patch_glow)*hit;
	glow += .11*guard*(1.-wall)*smoothstep(.71,.92,grain);
	float shard = step(grain, broken) * broken * (wall + 0.35 * grain);
	vec3 ink = mix(tint, vec3(1.0), clamp(patch_glow * wall + ripple * 0.3, 0.0, 0.8));
	ink = mix(ink, vec3(.2, .95, 1.), guard * (.35 + .35 * band));
	ink = mix(ink, vec3(1., .84, .36), parry);
	ALBEDO = mix(ink, vec3(1.0, 0.72, 0.55), shard);
	ALPHA = clamp(glow + shard * 0.9, 0.0, 0.95);
}
