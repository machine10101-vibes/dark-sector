shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled;

varying vec3 local_pos;
uniform vec2 strike;
uniform float heat = 0.;
uniform float radius = 12.0;
uniform float wear : hint_range(0.0, 1.0) = 0.0;
uniform float hit : hint_range(0.0, 1.0) = 0.0;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(i), hash(i + vec3(1.0, 0.0, 0.0)), f.x), mix(hash(i + vec3(0.0, 1.0, 0.0)), hash(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(hash(i + vec3(0.0, 0.0, 1.0)), hash(i + vec3(1.0, 0.0, 1.0)), f.x), mix(hash(i + vec3(0.0, 1.0, 1.0)), hash(i + vec3(1.0, 1.0, 1.0)), f.x), f.y),
		f.z
	);
}

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float n = noise(local_pos * 0.31);
	float near_hit = 1. - smoothstep(.1,1.3,length(local_pos.xz-strike)/radius + .22*n);
	float pulse = hit * near_hit;
	float n2 = noise(local_pos * 0.74 + 3.1);
	float edge = length(local_pos.xz-strike)/radius + .26*(n2-.5);
	float pit = (1. - smoothstep(.17,.45,edge))*smoothstep(0.,.16,heat);
	float slag = pit * smoothstep(.16,.95,heat) * smoothstep(.1,.42,edge) * (.4+.6*n);
	float scorch = smoothstep(0.70 - wear * 0.46, 0.98 - wear * 0.26, n);
	float seam = smoothstep(0.455, 0.5, abs(fract(local_pos.x * 0.37 + n2 * 0.4) - 0.5));
	float crack = seam * smoothstep(0.12, 0.7, wear);
	float hot = crack * (0.45 + wear) + pulse * (.53 + .94 * scorch);
	vec3 ember = mix(vec3(0.62, 0.16, 0.04), vec3(1.0, 0.9, 0.7), clamp(pulse, 0.0, 1.0));
	// Unshaded passes drop EMISSION, so the glow has to go in with the colour.
	float rim = smoothstep(0.12, 0.4, scorch) * (1.0 - smoothstep(0.4, 0.75, scorch)) * wear;
	ALBEDO = mix(vec3(0.07, 0.04, 0.035), vec3(0.012, 0.01, 0.01), scorch)
			+ ember * (hot * (1.1 + pulse) + rim * 0.7);
	ALBEDO = mix(ALBEDO,vec3(.018,.013,.012),pit*(1.-pulse)) + vec3(1.,.27,.025)*slag*2.;
	float bead = exp(-abs(edge-.38)*22.)*smoothstep(.08,.48,heat);
	ALBEDO += bead*mix(vec3(.16,.2,.31),vec3(1.,.37,.06),heat);
	float oxide = smoothstep(.41,.7,noise(local_pos*vec3(.67,1.13,.27)))*wear;
	ALBEDO += vec3(.24,.068,.022)*oxide*(1.-hot);
	ALPHA = clamp(.23*oxide+bead*.76+.93*pit + scorch * (0.55 + wear * 0.34) + crack * 0.6 + pulse * .84, 0.0, 0.94);
}
