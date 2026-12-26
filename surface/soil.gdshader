shader_type spatial;
#include "res://world/relief.gdshaderinc"

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 dust : source_color;
uniform vec3 mineral : source_color;
uniform bool hot;
uniform bool wet;
uniform bool survey = false;
uniform vec4 tracks[8];
uniform vec2 walker;
uniform float clock;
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
	// Stamp the actual relief instead of floating a second mesh over the slope.
	float print_depth = 0.;
	float wake = 0.;
	if (length(q-walker)<10.) {
		for (int i=0; i<8; i++) {
			vec4 stamp = tracks[i];
			float age = clock-stamp.z;
			vec2 delta = q-stamp.xy;
			float radius = length(delta);
			if (age<4. && radius<1.32) {
				vec2 axis = vec2(cos(stamp.w),sin(stamp.w));
				vec2 boot = vec2(dot(delta,axis),dot(delta,vec2(-axis.y,axis.x)));
				float heel = length((boot+vec2(.105,0.))*vec2(12.,11.));
				float toe = length((boot-vec2(.068,0.))*vec2(7.9,10.));
				print_depth = max(print_depth,(1.-smoothstep(.71,1.07,min(heel,toe)))*(1.-smoothstep(.9,4.,age)));
				float ring = radius-age*1.32;
				wake += cos(38.*ring)*exp(-abs(ring)*8.)*(1.-smoothstep(.1,.89,age));
			}
		}
	}
	SPECULAR = .28;
	if (hot) {
		float magma = smoothstep(.58,.81,high+.25*(grit-.5));
		magma *= .88+.12*sin(3.4*wash+clock*1.7+bed*8.);
		vec3 basalt = mix(vec3(.033,.026,.036),dust,.08+.73*wash);
		ALBEDO = basalt*(.33+grit*.86+silt*.28)*(1.-split*.74);
		ROUGHNESS = .93-.29*shale;
		EMISSION = magma*(mineral*exp(-ridge*31.)*.51+vec3(1.,.24,.018)*split*1.6);
		float sand = zone.g;
		float ripple = sin((q.x+q.y)*12.56637+16.*bed+8.*wash+2.8*shale);
		ripple *= smoothstep(.22,.64,shale)*(1.-smoothstep(.04,.15,length(fwidth(q))));
		ALBEDO = mix(ALBEDO,vec3(.55,.235,.084)*(.43+.35*grit+.32*wash+.07*ripple),sand);
		ALBEDO += vec3(.42,.32,.038)*zone.b*high + vec3(.12,.018,.051)*zone.a*wash;
		// Lava channels cool from the outside inward. Use the same wrapped
		// coordinates as the dust so origin shifts never move a vent.
		float channel = abs(wash-.46+.13*(shale-.5)+.034*(grit-.5));
		float flow = (1.-smoothstep(.004,.041,channel))*smoothstep(.29,.64,bed);
		float clinker = smoothstep(.37,.66,shale*.63+grit*.37);
		ALBEDO *= 1.-.54*clinker*(zone.r+.81*zone.a);
		ALBEDO += vec3(.37,.22,.046)*zone.b*clinker+vec3(.086,.033,.01)*ripple*sand;
		EMISSION += vec3(1.,.17,.009)*flow*(.32+1.64*split+.79*clinker);
		EMISSION *= zone.r+.48*zone.b;
		EMISSION += vec3(.42,.058,.007)*zone.a*flow;
		float melt = exp(-channel*130.)*smoothstep(.44,.68,bed);
		EMISSION += vec3(1.,.49,.084)*melt*(zone.r+.29*zone.b);
		ALBEDO *= 1.-.44*flow;
		ROUGHNESS = mix(ROUGHNESS,.23,clinker*zone.g);
		height += .096*clinker-.08*flow;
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
		float glint = texture(grain,q*vec2(.5,1.25)+vec2(.025*clock,.08*wave)).r;
		float shore = water*(1.-water)*4.;
		ALBEDO += shore*vec3(.085,.14,.061)*glint;
		ALBEDO += water*(vec3(.11,.23,.25)*smoothstep(.56,.78,glint*.6+wave*.4)+vec3(.16,.24,.24)*max(0.,wake));
		height = mix(height+.046*moss,.009*wave+.011*glint+.021*wake,water);
		print_depth *= 1.-water;
		ROUGHNESS = mix(.69+.20*moss,.32+.13*wave,water);
		SPECULAR = .20+.16*water;
		float fresnel = pow(1.-clamp(dot(VIEW,NORMAL),0.,1.),3.);
		float foam = shore*smoothstep(.35,.68,wave*.48+glint*.52);
		ALBEDO += foam*vec3(.26,.36,.28);
		ALBEDO *= 1.-.36*zone.b*grit;
		EMISSION = mineral*water*(.025+.085*wave);
		EMISSION += water*fresnel*mix(vec3(.09,.18,.2),vec3(.34,.56,.57),glint);
		EMISSION += zone.b*vec3(.08,.33,.27)*smoothstep(.66,.78,grit)*moss;
		float ripple_edge = smoothstep(.63,.81,wave+.21*(glint-.5));
		EMISSION += mix(vec3(.048,.126,.15),vec3(.45,.67,.75),ripple_edge)*water*(.18+.82*fresnel);
		height += .012*foam+.006*ripple_edge*water;
	} else {
		float snow = smoothstep(.33,.57,high*.57+wash*.29+silt*.14-.36*zone.g-.12*zone.a);
		vec3 ice = mix(vec3(.019,.084,.16),vec3(.22,.48,.62),shale);
		ALBEDO = mix(ice*(1.-.62*split),dust*(.51+.27*grit+.12*silt),snow);
		ALBEDO = mix(ALBEDO,vec3(.13,.28,.21)*(.59+.47*silt),zone.b*(1.-.67*snow));
		ALBEDO = mix(ALBEDO,vec3(.29,.21,.44)*(.56+.41*shale),zone.a*.64);
		ROUGHNESS = mix(.36,.88,snow);
		height = mix(.04*shale-.028*split,.025*grit+.045*silt,snow)+.088*snow;
		float lens = abs(wash-.43+.14*(shale-.5));
		float vein = exp(-lens*48.)*(1.-snow);
		float flake = smoothstep(.66,.81,silt)*smoothstep(.47,.67,grit);
		ALBEDO *= 1.-vein*vec3(.84,.43,.25);
		ALBEDO += vec3(.29,.34,.42)*flake*snow;
		float drift = sin(q.y*12.56637+bed*8.+wash*4.+shale*.71)*(1.-smoothstep(.035,.19,length(fwidth(q))));
		ALBEDO += snow*vec3(.065,.07,.076)*drift;
		EMISSION += (1.-snow)*vec3(.034,.13,.18)*pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.);
		height += .013*drift*snow;
		height -= vein*.067;
		EMISSION = mineral*(1.-snow)*(.09+.15*split);
		EMISSION += mix(vec3(.032,.26,.39),vec3(.32,.12,.55),zone.a)*vein;
		EMISSION += vec3(.25,.45,.38)*flake*zone.b;
	}
	if (survey) {
		// At survey altitude, bring out hills instead of sub-pixel grit.
		float broad = smoothstep(.045,.55,length(fwidth(q)));
		float slope = clamp(.5+p.y*.068,.12,.92);
		ALBEDO *= mix(1.,.54+.94*slope,broad);
		height *= .58*(1.-broad);
		if (hot) {
			ALBEDO *= 1.-zone.b*.46;
			EMISSION *= .62;
		}
	}
	ALBEDO *= 1.-print_depth*.39;
	height -= .028*print_depth;
	NORMAL = relief_normal(VERTEX,NORMAL,height);
}
