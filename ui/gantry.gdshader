shader_type spatial;
#include "res://world/relief.gdshaderinc"

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec3 enamel : source_color;
uniform bool lamp;
varying vec2 plane;
varying vec2 margin;
varying vec2 extent;

void vertex() {
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	vec3 p = VERTEX*size;
	vec3 n = abs(NORMAL);
	plane = n.y>.5 ? p.xz : (n.x>.5 ? p.zy : p.xy);
	extent = n.y>.5 ? size.xz : (n.x>.5 ? size.zy : size.xy);
	margin = plane;
	plane += MODEL_MATRIX[3].xz;
}

void fragment() {
	vec2 d = extent*.5-abs(margin);
	float edge = min(d.x,d.y);
	float px = max(.001,length(fwidth(plane)));
	float close = 1.-smoothstep(.032,.15,px);
	float wear = (1.-smoothstep(.005,.036+px,edge))*close;
	float grime = texture(grain,plane*.28).r;
	float cut = texture(grain,plane*vec2(.8,3.9)).r;
	float chip = smoothstep(.43,.75,cut)*wear;
	float socket = (1.-smoothstep(.024,.041+px,length(d-.093)))*close;
	float bolt = (1.-smoothstep(.009,.024+px,length(d-.093)))*close;
	vec3 coat = enamel*(.38+.86*grime+.34*cut);
	coat *= 1.-.78*socket;
	ALBEDO = mix(coat,vec3(.41,.42,.44),min(.8,chip*.81+bolt*.63));
	METALLIC = .52;
	ROUGHNESS = clamp(.83-.32*grime-.23*chip-.16*bolt,.3,.89);
	SPECULAR = .28;
	NORMAL = relief_normal(VERTEX,NORMAL,.009*cut-.014*wear-.016*socket+.012*bolt);
	if (lamp) {
		EMISSION = enamel*(.81+.56*smoothstep(.0,.076,edge));
	}
}
