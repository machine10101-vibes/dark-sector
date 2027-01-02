shader_type spatial;
render_mode unshaded, fog_disabled, cull_front, depth_draw_never, shadows_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 haze : source_color;
uniform vec3 zenith : source_color;
uniform vec3 rock : source_color;
uniform vec3 sunlight : source_color;
uniform int world;
uniform vec4 habitat;
varying vec3 ray;

void vertex() {
	// Centre the shell on the lens even during long journeys and origin changes.
	ray = VERTEX;
	POSITION = PROJECTION_MATRIX*vec4(mat3(VIEW_MATRIX)*VERTEX,1.);
}

void fragment() {
	vec3 d = normalize(ray);
	vec2 arc = normalize(d.xz + vec2(.00001));
	vec3 sun = normalize(vec3(-.46,.108,-1.));
	float dist = distance(sun,d);
	float up = max(0.,d.y);
	float angle = 1.-smoothstep(.02,.59,dist);
	vec3 sky = mix(haze,zenith,1.-exp(-up*5.2));
	sky += sunlight*(.34*angle+.39*exp(-dist*23.));
	vec2 deck = d.xz*.103/(up+.068)+vec2(TIME*.0021,0.);
	float billow = texture(grain,deck*.32).r;
	float wisps = texture(grain,deck+vec2(0.,billow*.18)).r;
	float cloud = smoothstep(.45,.73,billow*.6+wisps*.4);
	sky = mix(sky, mix(rock,haze,.47+.48*wisps)+sunlight*angle*.31,cloud*.79);
	sky += sunlight*(1.-smoothstep(.023,.026,dist))*(1.-cloud*.67);
	if (world==2) {
		float fold = texture(grain,arc*.47+TIME*.002).r;
		float filament = texture(grain,arc*2.9+vec2(.013*TIME,.1*up)).r;
		float curtain = up-.029-.135*fold;
		sky += mix(vec3(.04,.64,.48),vec3(.38,.13,.61),smoothstep(0.,.14,curtain))*
			smoothstep(-.015,.008,curtain)*exp(-max(0.,curtain)*10.)*filament*(.62+.69*habitat.a);
	}
	// Project a distant banded planet and inclined ring through the same sky ray.
	vec3 orbit = normalize(vec3(.315,.221,-1.));
	vec3 east = normalize(cross(orbit,vec3(0.,1.,0.)));
	vec2 uv = vec2(dot(d,east),dot(d,cross(east,orbit)))/.113;
	float r = length(uv);
	if(dot(d,orbit)>.95 && r<2.27){
		vec2 plane = mat2(vec2(.944,-.33),vec2(.33,.944))*uv;
		float orbit_r = length(plane*vec2(1.,4.2));
		float rings = smoothstep(1.22,1.26,orbit_r)*(1.-smoothstep(2.02,2.11,orbit_r));
		rings *= .54+.34*sin(orbit_r*84.)+.12*sin(orbit_r*205.);
		rings *= smoothstep(.012,.048,abs(orbit_r-1.72));
		float z = sqrt(max(0.,1.-r*r));
		float light = max(0.,dot(vec3(uv,z),normalize(vec3(-1.,.43,.21))));
		float noise = texture(grain,uv*vec2(.53,1.6)).r;
		float bands = sin(plane.y*33.+noise*3.)*.12 + noise*.38;
		vec3 body = mix(zenith, mix(haze,sunlight,.38),(.43+bands)*light);
		body += sunlight*.48*pow(1.-z,3.)*(.18+light);
		float atmosphere = (.89-.46*cloud)*smoothstep(.04,.19,up);
		sky = mix(sky,body,atmosphere*(1.-smoothstep(.985,1.,r)));
		if(plane.y<0. || r>1.) sky = mix(sky,sunlight,rings*atmosphere);
		sky += sunlight*.095*exp(-abs(r-1.)*32.)*atmosphere;
	}
	// Wrap both ridgelines around the compass. Their character follows local climate.
	float coarse = texture(grain,arc*.63+vec2(.11,.28)).r;
	float crest = texture(grain,arc*2.62).r;
	float sharp = texture(grain,arc*10.5).r;
	float relief = world==0 ? dot(habitat,vec4(.27,.122,.191,.15)) :
		(world==1 ? dot(habitat,vec4(.15,.11,.235,.135)) : dot(habitat,vec4(.21,.154,.16,.34)));
	float peaks = (.75*coarse+.29*crest+.15*sharp-.22)*relief;
	float front = (.56*(1.-coarse)+.32*crest+.19*sharp-.29)*relief*.81;
	float strata = texture(grain,arc*2.1+vec2(1.38,2.49)*d.y).r;
	vec3 ridge = mix(rock,haze,.22+strata*.47+sharp*.11);
	if (world==2) {
		ridge += vec3(.29,.37,.42)*smoothstep(.043,.118,d.y+sharp*.074-crest*.065);
	}
	sky = mix(sky,ridge+sunlight*angle*.17,smoothstep(-.001,.001,peaks-d.y));
	sky = mix(sky,mix(rock,haze,.12+strata*.31+sharp*.12),smoothstep(-.001,.001,front-d.y));
	ALBEDO = mix(haze,sky,smoothstep(-.026,.064,d.y));
}
