shader_type spatial;
#include "res://world/relief.gdshaderinc"

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 dust : source_color;
uniform vec3 mineral : source_color;
uniform bool hot;
uniform bool wet;
varying vec3 p;

void vertex() {
	p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
	// All periods divide the 32 m rebase step. Warp the small fields by
	// the larger ones to break up tiling without sliding during travel.
	vec2 q = p.xz;
	// Vertex weights interpolate climate boundaries across tile edges.
	vec4 zone = COLOR / max(.001,dot(COLOR,vec4(1.)));
	float bed = texture(grain,q/32.).r;
	float wash = texture(grain,q*3./32. + .17*bed).r;
	float shale = texture(grain,q*.25 + vec2(.16*wash,.2*bed)).r;
	float grit = texture(grain,q*1.25).r;
	float silt = texture(grain,q*vec2(.5,2.75) + shale*.05).r;
	float ridge = abs(shale-.51+.075*(grit-.5));
	float split = 1.-smoothstep(.002,.024+fwidth(ridge)*.55,ridge);
	float high = smoothstep(.28,.71,bed*.56+wash*.32+shale*.12);
	float height = shale*.084 + grit*.032 + silt*.012;
	SPECULAR = .28;
	if (hot) {
		float magma = smoothstep(.58,.81,high+.25*(grit-.5));
		vec3 basalt = mix(vec3(.033,.026,.036),dust,.08+.73*wash);
		ALBEDO = basalt*(.33+grit*.86+silt*.28)*(1.-split*.74);
		ROUGHNESS = .93-.29*shale;
		EMISSION = magma*(mineral*exp(-ridge*31.)*.51+vec3(1.,.24,.018)*split*1.6);
		float sand = zone.g;
		float ripple = sin((q.x+q.y)*12.56637+16.*bed+8.*wash+2.8*shale);
		ripple *= smoothstep(.22,.64,shale)*(1.-smoothstep(.04,.15,length(fwidth(q))));
		ALBEDO = mix(ALBEDO,vec3(.55,.235,.084)*(.43+.35*grit+.32*wash+.07*ripple),sand);
		ALBEDO += vec3(.42,.32,.038)*zone.b*high + vec3(.12,.018,.051)*zone.a*wash;
		EMISSION *= zone.r+.48*zone.b;
		height = mix(height-.044*split,.027*grit+.006*ripple,sand);
	} else if (wet) {
		float water = 1.-smoothstep(.30,.39,bed*.67+wash*.24+shale*.09+.09*p.y-.23*zone.g+.18*zone.b+.24*zone.a);
		float moss = smoothstep(.44,.65,high*.58+shale*.24+grit*.18);
		vec3 earth = mix(vec3(.049,.028,.019),dust,shale);
		earth = mix(earth,mix(vec3(.048,.105,.035),vec3(.26,.32,.065),silt),moss);
		ALBEDO = mix(earth*(.28+grit*1.12+silt*.19),vec3(.016,.078,.079),water);
		ALBEDO = mix(ALBEDO,vec3(.025,.14,.21)*(.63+.5*wash),zone.g*water);
		ALBEDO *= 1.-zone.b*vec3(.46,.22,.14);
		ALBEDO += zone.a*vec3(.21,.093,.009)*grit;
		float wave = texture(grain,q*vec2(.25,1.5)+vec2(.03*wash,.014*TIME)).r;
		height = mix(height+.046*moss,.004*wave,water);
		ROUGHNESS = mix(.69+.20*moss,.32+.13*wave,water);
		SPECULAR = .20+.16*water;
		EMISSION = mineral*water*(.025+.085*wave);
	} else {
		float snow = smoothstep(.33,.57,high*.57+wash*.29+silt*.14-.36*zone.g-.12*zone.a);
		vec3 ice = mix(vec3(.019,.084,.16),vec3(.22,.48,.62),shale);
		ALBEDO = mix(ice*(1.-.62*split),dust*(.51+.27*grit+.12*silt),snow);
		ALBEDO = mix(ALBEDO,vec3(.13,.28,.21)*(.59+.47*silt),zone.b*(1.-.67*snow));
		ALBEDO = mix(ALBEDO,vec3(.29,.21,.44)*(.56+.41*shale),zone.a*.64);
		ROUGHNESS = mix(.36,.88,snow);
		height = mix(.04*shale-.028*split,.025*grit+.045*silt,snow)+.088*snow;
		EMISSION = mineral*(1.-snow)*(.09+.15*split);
	}
	NORMAL = relief_normal(VERTEX,NORMAL,height);
}
