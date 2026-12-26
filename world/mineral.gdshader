shader_type spatial;
#include "res://world/relief.gdshaderinc"
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;

uniform vec3 base : source_color;
uniform vec3 vein : source_color;
uniform float gloss;
varying vec3 stone;

void vertex() {
	stone = VERTEX;
}

void fragment() {
	float strata = dot(stone, vec3(.65, 1.4, .49)) + .18 * sin(stone.x * 3.1 + stone.z);
	vec2 q = stone.xz + vec2(.51,.72)*stone.y;
	float bed = texture(grain,q*.57).r;
	float grit = texture(grain,q*4.8).r;
	strata += .46*bed+.12*grit;
	float fissure = 1.0 - smoothstep(.01, .11, abs(fract(strata) - .5));
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0., 1.), 2.5);
	float facet = clamp(dot(NORMAL, normalize(vec3(.52,.63,.59))), 0., 1.);
	float fleck = smoothstep(.56,.79,.71*grit+.29*bed);
	float seam = fissure*(.23+.84*bed);
	float chipped = smoothstep(.38,.68,bed+.22*(grit-.5));
	float light = .044+.12*facet+.48*seam+.25*rim+.18*fleck;
	float glint = pow(max(dot(reflect(-VIEW,NORMAL),normalize(vec3(.45,.56,.73))),0.),13.);
	float band = exp(-abs(fract(strata)-.35)*27.);
	ALBEDO = mix(base*(.31+bed*.31),vein,.16+.34*seam+.28*fleck);
	ALBEDO *= .78+.91*chipped;
	float crystal = texture(grain,q*vec2(8.4,2.8)+.31*bed).r;
	float ore = smoothstep(.54,.76,crystal*.56+bed*.29+grit*.15);
	float fissures = exp(-abs(grit+.13*crystal-.54)*78.)*smoothstep(.41,.69,bed);
	ALBEDO = mix(ALBEDO,vein*.73+base*.64,ore);
	ALBEDO *= 1.-.68*fissures;
	ALBEDO += vec3(.34,.27,.18)*gloss*band;
	ROUGHNESS = clamp(.65-.37*gloss-.21*fleck+.2*(bed-.5),.19,.85);
	METALLIC = .23+.45*gloss+.14*ore;
	NORMAL = relief_normal(VERTEX,NORMAL,(.021*bed-.009*seam+.006*grit+.007*ore-.004*fissures)*length(MODEL_MATRIX[0].xyz));
	EMISSION = vec3(.7,.85,1.)*glint*(.26+.58*gloss)+vein*light+light*light*vec3(.13,.16,.22);
}
