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
	float light = .08+.23*facet+.68*seam+.36*rim+.17*fleck;
	ALBEDO = mix(base*(.31+bed*.31),vein,.16+.34*seam+.28*fleck);
	ROUGHNESS = clamp(.65-.37*gloss-.21*fleck+.2*(bed-.5),.19,.85);
	METALLIC = .23+.45*gloss;
	NORMAL = relief_normal(VERTEX,NORMAL,(.021*bed-.009*seam+.006*grit)*length(MODEL_MATRIX[0].xyz));
	EMISSION = vein*light+light*light*vec3(.13,.16,.22);
}
