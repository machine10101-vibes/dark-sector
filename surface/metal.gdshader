shader_type spatial;
#include "res://world/relief.gdshaderinc"

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform bool wild = false;
uniform bool organic = false;
uniform bool protect_view = false;
uniform vec3 pilot;
varying vec3 world_position;
varying vec3 local;
void vertex() {
	world_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	local = VERTEX;
	if (UV2.x > 1.5 && UV2.x < 2.5) {
		VERTEX.xz += vec2(.039,.022)*sin(TIME*1.64+dot(world_position.xz,vec2(.785398,.981748)))*UV.y*UV.y;
	}
}
void fragment() {
	if (wild && protect_view) {
		// Cut a narrow sightline through foreground foliage only.
		vec3 axis = pilot-CAMERA_POSITION_WORLD;
		vec3 offset = world_position-CAMERA_POSITION_WORLD;
		float t = dot(offset,axis)/max(dot(axis,axis),.01);
		if (t<1. && length(offset-axis*t)<.7+.42*t) discard;
	}
	vec2 p = local.xz + local.y * vec2(.44,.93);
	float dirt = texture(grain,p*.34).r;
	float chip = texture(grain,p*3.4).r;
	float wear = smoothstep(.64,.76,chip*.68+dirt*.32);
	float grazing = pow(1.-clamp(dot(VIEW,NORMAL),0.,1.),3.);
	float height = .003*chip;
	ALBEDO = COLOR.rgb*(.52+.62*dirt+.25*chip);
	EMISSION = COLOR.rgb * (1.-COLOR.a) * 2.1;
	ROUGHNESS = .74;
	if (organic && UV2.x < .5) {
		float fiber = texture(grain,vec2(UV.x*3.,.41*local.y+.15*dirt)).r;
		float furrow = abs(fiber-.42);
		ALBEDO *= .39+.68*fiber+.69*smoothstep(.02,.17,furrow);
		height = .038*furrow+.009*chip;
		ROUGHNESS = .86;
	} else if (UV2.x < .5) {
		ALBEDO = mix(ALBEDO,vec3(.47),wear*.65);
		ROUGHNESS = clamp(.23+.58*dirt+.16*chip-wear*.3,.22,.88);
		METALLIC = .32;
	} else if (UV2.x < 1.5) {
		float band = texture(grain,vec2(p.x*.86,local.y*3.1+.22*dirt)).r;
		height = .066*dirt+.015*chip+.011*band;
		ALBEDO *= (.33+band*.96+chip*.37);
		ROUGHNESS = .94-.22*dirt;
	} else if (UV2.x < 2.5) {
		float side = abs(UV.x-.5);
		float midrib = 1.-smoothstep(.0,.045+fwidth(side),side);
		float veins = sin((UV.y-.19*side)*88.)*(1.-smoothstep(.015,.07,fwidth(UV.y)));
		ALBEDO *= (.36+.85*UV.y+.31*dirt+.09*veins);
		ALBEDO += vec3(.18,.22,.037)*(midrib*.73+smoothstep(.38,.5,side)*.47);
		EMISSION += COLOR.rgb*(.12+grazing*.32)*UV.y;
		ROUGHNESS = .49+.17*dirt;
		height = midrib*.004+chip*.002+veins*.001;
	} else {
		float band = texture(grain,vec2(p.x*.54,local.y*1.67+.1*chip)).r;
		float fault = 1.-smoothstep(.0,.046,abs(band-.46));
		ALBEDO *= .24+.67*UV.y+.22*band;
		EMISSION *= .11+.68*UV.y+.32*fault;
		EMISSION += COLOR.rgb*(.37*grazing+.12*fault);
		ROUGHNESS = .23+.18*dirt;
		height = fault*.002;
	}
	NORMAL = relief_normal(VERTEX,NORMAL,height);
}
