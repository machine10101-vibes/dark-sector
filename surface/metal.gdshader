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
	if (UV2.y>.5 && UV2.x<.5) {
		// Hide, chitin and winter fur. UVs stay attached to the animated limb.
		vec2 skin = UV*vec2(23.,14.);
		skin.x += .5*mod(floor(skin.y),2.);
		float close = 1.-smoothstep(.34,1.,length(fwidth(UV)*vec2(23.,14.)));
		float scale = (1.-smoothstep(.31,.49,length(fract(skin)-.5)))*close;
		float stripe = smoothstep(.24,.86,sin(local.z*19.+6.*dirt)+.42*chip);
		float hair = texture(grain,vec2(4.*UV.x,.19*UV.y+.035*dirt)).r;
		if (UV2.y<1.5) {
			ALBEDO *= .63+.48*scale+.37*chip-.35*stripe;
			EMISSION += vec3(.22,.041,.004)*wear*(1.-scale);
			height = .007*scale+.015*chip;
			ROUGHNESS = .79-.25*chip;
		} else if (UV2.y<2.5) {
			ALBEDO *= .55+.41*scale+.43*dirt+.31*stripe;
			EMISSION += vec3(.034,.38,.26)*grazing*(.23+stripe);
			ROUGHNESS = .21+.27*dirt;
			height = .003*scale+.003*stripe;
		} else {
			ALBEDO *= .49+.76*hair+.41*chip-.25*stripe;
			EMISSION += COLOR.rgb*vec3(.32,.48,.76)*grazing;
			ROUGHNESS = .94;
			height = .013*hair+.006*chip;
		}
		EMISSION *= .62;
	} else if (organic && UV2.x < .5) {
		float fiber = texture(grain,vec2(UV.x*3.,.41*local.y+.15*dirt)).r;
		float furrow = abs(fiber-.42);
		ALBEDO *= .39+.68*fiber+.69*smoothstep(.02,.17,furrow);
		height = .038*furrow+.009*chip;
		ROUGHNESS = .86;
	} else if (UV2.x < .5) {
		ALBEDO = mix(ALBEDO,vec3(.47),wear*.65);
		ROUGHNESS = clamp(.23+.58*dirt+.16*chip-wear*.3,.22,.88);
		if (UV2.y<-.5) {
			// BoxMesh uses a three by two atlas. Filter the lip at a distance.
			vec2 face = UV*vec2(3.,2.);
			vec2 edge = .5-abs(fract(face)-.5);
			float near = 1.-smoothstep(.026,.24,length(fwidth(face)));
			float bevel = (1.-smoothstep(.001,.047,min(edge.x,edge.y)))*near;
			float bolt = (1.-smoothstep(.017,.031,length(edge-vec2(.088))))*near;
			ALBEDO = mix(ALBEDO,vec3(.38,.45,.54),.55*bevel+.57*bolt);
			height += .002*bolt-.004*bevel;
			ROUGHNESS -= .125*bevel;
		}
		// Fine ceramic grain and exposed, brushed metal on the wear faces.
		float brushed = texture(grain,p*vec2(1.7,24.)).r;
		float flake = smoothstep(.53,.79,.6*chip+.4*brushed);
		ALBEDO *= .92+.22*brushed-.16*flake;
		METALLIC = .34+.39*flake;
		ROUGHNESS = clamp(ROUGHNESS-.14*brushed+.13*flake,.21,.89);
		height += .00054*brushed;
		vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
		float sky = exp(-abs(ray.y-.38)*13.);
		EMISSION += vec3(.11,.16,.22)*sky*(.18+grazing);
		EMISSION += COLOR.rgb*grazing*.24;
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
		float spots = smoothstep(.64,.79,.7*chip+.3*dirt);
		ALBEDO *= mix(vec3(1.),vec3(1.19,.59,.36),spots);
		EMISSION += COLOR.rgb*vec3(.56,.81,.29)*smoothstep(.34,.49,side)*UV.y;
		ROUGHNESS = .49+.17*dirt;
		height = midrib*.004+chip*.002+veins*.001;
	} else {
		float band = texture(grain,vec2(p.x*.54,local.y*1.67+.1*chip)).r;
		float fault = 1.-smoothstep(.0,.046,abs(band-.46));
		ALBEDO *= .24+.67*UV.y+.22*band;
		EMISSION *= .11+.68*UV.y+.32*fault;
		EMISSION += COLOR.rgb*(.37*grazing+.12*fault);
		float bevel = 1.-smoothstep(.0,.088+fwidth(UV.x)*3.,abs(fract(6.*UV.x+.5)-.5));
		float inclusion = smoothstep(.58,.78,dirt*.54+chip*.46);
		EMISSION += COLOR.rgb*(bevel*.45+.43*inclusion)+vec3(.052,.08,.112)*bevel*UV.y;
		ALBEDO *= .81+.41*band+.38*bevel;
		ROUGHNESS = .13+.22*dirt;
		height = fault*.002;
	}
	NORMAL = relief_normal(VERTEX,NORMAL,height);
}
