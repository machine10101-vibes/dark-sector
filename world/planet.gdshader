shader_type spatial;
render_mode unshaded;
#include "res://world/ring_density.gdshaderinc"
#include "res://world/relief.gdshaderinc"

uniform sampler2D habitats : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D surface_map : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec3 sunlight;
uniform vec3 atmosphere : source_color;
uniform vec3 glow : source_color;
uniform vec3 ring_axis = vec3(0.);
uniform bool wet;
uniform bool volcanic;
uniform bool airless;
uniform float weather = 0.;
// Only set on the isolated compass model. Flight keeps its normal weather.
uniform float survey_detail = 0.;
uniform float survey_radius = 0.;
varying vec3 land;
varying vec3 up;

void vertex() {
	land = NORMAL;
	up = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

// Map weather by direction rather than longitude to avoid polar pinching.
float field(vec3 p, vec3 w) {
	return dot(w, vec3(texture(grain, p.yz).r, texture(grain, p.zx).r, texture(grain, p.xy).r));
}

void fragment() {
	vec3 local = normalize(land);
	vec3 w = pow(abs(local), vec3(4.));
	w /= dot(w, vec3(1.));
	vec3 n = normalize(up);
	vec3 eye = mat3(INV_VIEW_MATRIX) * VIEW;
	float mu = clamp(dot(n, eye),0.,1.);
	float sun = dot(n, sunlight);
	float sunset = smoothstep(-.13,.38,sun);
	float rim = 1. - mu;
	// Cap the latitude map with a planar sample before texels at the
	// pole stretch into long streaks across the crust.
	vec4 terrain = texture(surface_map, UV);
	vec4 pole = texture(surface_map, local.xz * .38 + .5);
	terrain = mix(terrain,pole,smoothstep(.48,.78,abs(local.y)));
	float cover = 0.;
	if (dot(ring_axis,ring_axis) > .5) {
		float cos_sun = dot(sunlight,ring_axis);
		float travel = -dot(n,ring_axis) * sign(cos_sun) / max(abs(cos_sun),.0001);
		float distance_r = length(n + travel * sunlight);
		float blur = max(.006, fwidth(distance_r) + .006 * abs(travel));
		cover = ring_density(distance_r, blur) * step(.0, travel) * smoothstep(.001,.018,abs(cos_sun));
	}
	float day = sqrt(max(0.,sun)) * (1. - cover * .87);
	float ridge = field(local * 2.95, w);
	float detail = field(local * 11.1 + .17 * ridge, w);
	float fracture = smoothstep(.27,.76, ridge * .55 + detail * .45);
	vec3 ground = terrain.rgb;
	vec3 emission = vec3(0.);
	float water = 0.;
	// Long folded belts break up the higher-frequency rock and cloud fields.
	float belt = field(local*.53+detail*.018+ridge*.079,w);
	float fold_height = smoothstep(.29,.69,belt*.72+ridge*.28);
	float crater = 0.;
	if (volcanic) {
		// Dark glass crust and glowing fractures below ash fields.
		float fault = field(local * .52 + ridge * .045 + fold_height*.075, w);
		float joint = abs(fault + .092 * detail - .561);
		float lava = smoothstep(.16,.74,terrain.a) * (.04 + .47 * fracture);
		lava += (1. - smoothstep(.001,.016,joint)) * (.07 + .92 * fracture);
		emission += vec3(.23,.042,.004) * exp(-joint * 20.) * fracture;
		float tributary = abs(ridge+.13*detail-.57);
		lava += .71*exp(-tributary*119.)*exp(-joint*13.);
		lava *= .22+.84*fold_height;
		ground *= mix(vec3(.54,.45,.42),vec3(1.37,.96,.67),fold_height);
		emission += glow * lava * 1.54 + vec3(1.,.64,.16) * lava * lava * .7;
		ground = mix(ground * vec3(.77,.63,.56),vec3(.094,.063,.06),fracture * .68);
	} else if (airless) {
		float strata = smoothstep(.38,.49,ridge+.11*(detail-.5));
		ground = terrain.rgb * (.28 + fracture * .57+.21*strata);
		ground *= mix(vec3(.8,.87,1.),vec3(1.13,.96,.82),strata);
		// Three independent basins with a raised ejecta rim and a dark floor.
		for(int i=0; i<3; i++){
			vec3 centre = i==0 ? vec3(.32,.14,.92) : (i==1 ? vec3(-.4,-.38,.79) : vec3(.76,-.36,-.52));
			float d = length(local-normalize(centre))/(.093+.057*float(i))+.065*(detail-.5);
			crater += exp(-abs(d-1.)*10.)*.75 - .56*(1.-smoothstep(.71,1.,d));
		}
		ground *= (.53+.74*fold_height)*(1.+crater*.61);
	} else if (wet) {
		water = 1. - smoothstep(.18,.32,ground.g + .17 * (ridge - .5)+.39*(fold_height-.5));
		float shelf = smoothstep(.08,.26,ground.g);
		ground = mix(ground * vec3(.58,.68,.43),mix(vec3(.004,.025,.073),vec3(.018,.24,.26),shelf),water);
		ground += vec3(.44,.54,.29)*water*(1.-water);
		ground *= mix(vec3(.56,.72,.83),vec3(1.39,1.15,.87),fold_height);
	} else {
		float frost = smoothstep(.32,.79,ground.r + .24 * (ridge - .5));
		ground = mix(vec3(.012,.082,.18), ground * vec3(.61,.74,.82), frost);
		float pack = smoothstep(.53,.86,abs(local.y)+.12*(ridge-.5));
		ground = mix(ground,vec3(.77,.87,.98)*(.57+.48*detail),pack);
		ground += vec3(.03,.19,.26)*exp(-abs(belt+.07*detail-.54)*96.)*(1.-pack);
		water = (1. - frost)*(1.-pack);
		emission = glow * smoothstep(.06,.48,terrain.a) * (1. - sunset) * fracture;
	}
	if (!airless) {
		// Same meridian as the landing grid. Wrap longitude, clamp latitude.
		vec2 coord = vec2(.5+atan(local.x,local.z+.0000001)/TAU,
			clamp(.5-asin(clamp(local.y,-1.,1.))/PI,.003,.997));
		vec2 dx = dFdx(coord), dy = dFdy(coord);
		dx.x -= round(dx.x);
		dy.x -= round(dy.x);
		vec3 biome = textureGrad(habitats,coord,dx,dy).rgb;
		ground = mix(ground,biome*(.35+.64*fracture),volcanic ? .31 : .41);
		if (volcanic) {
			emission *= .36+.64*smoothstep(.04,.28,biome.r-biome.g);
		}
	}
	// Derive slope from terrain albedo and folded continental ridges.
	// Preserve a stable silhouette and a smooth reflection over deep water.
	float relief = dot(terrain.rgb,vec3(.21,.68,.11))*.32+ridge*.43+detail*.25+fold_height*.19+crater*.38;
	float radius = length(MODEL_MATRIX[0].xyz);
	vec3 topography = relief_normal(VERTEX,NORMAL,radius*relief*(airless ? .009 : .0047));
	vec3 relief_up = normalize(mat3(INV_VIEW_MATRIX)*topography);
	float relief_sun = dot(relief_up,sunlight);
	float shade = (relief_sun-sun)*smoothstep(.03,.29,mu)*(1.-water);
	float land_day = sqrt(max(0.,sun+shade*.81))*smoothstep(-.11,.07,sun)*(1.-cover*.87);
	float alignment = clamp(dot(reflect(-sunlight,n),eye),0.,1.);
	float glint = (pow(alignment,128.)+.19*pow(alignment,24.))*day;
	ground += vec3(1.,.86,.59) * glint * water * (.23 + detail);
	vec3 color = ground * (.032 + land_day * (.79 + .36 * fracture)) + emission;

	if (!airless) {
		// Separate high winds from the spinning surface. Sample the sunward
		// cloud column a second time to cast displaced shadows on the ground.
		vec3 wind = local + vec3(local.z, 0., -local.x) * weather;
		float fold = field(wind * .86 + .31, w);
		vec3 shear = vec3(-wind.z,0.,wind.x)*(fold-.5);
		vec3 p = wind*2.09 + fold*.28 + shear*(.28+.25*sin(wind.y*13.));
		// A rotating cyclone projects onto a tangent plane at the storm eye.
		vec3 center = normalize(vec3(.23,.37,.91));
		float radius_eye = length(wind-center);
		float storm = wet ? 1.-smoothstep(.05,.43,radius_eye) : 0.;
		vec3 swirl = cross(center,wind);
		float turn = 5.7*storm;
		p += 2.09*(swirl*sin(turn)+cross(center,swirl)*(1.-cos(turn)));
		float cumulus = field(p, w);
		float cirrus = field(p * 3.14 + cumulus * .26, w);
		float opacity = smoothstep(.47,.72, .41 * fold + .34 * cumulus + .25 * cirrus);
		opacity = mix(opacity,.39+.57*cumulus,storm)*smoothstep(.018,.049,radius_eye+1.-storm);
		float front = abs(sin(wind.y*8.+fold*4.2+cirrus*.78));
		opacity *= .71+.29*front;
		opacity += (1.-opacity)*smoothstep(.56,.8,cirrus)*smoothstep(.57,.88,front)*.46;
		float clouds = opacity * (volcanic ? .31 : (wet ? .78 : .55));
		vec3 local_sun = transpose(mat3(MODEL_MATRIX)) * sunlight;
		float shadow = field(p + .031 * normalize(local_sun), w);
		float dark = smoothstep(.45,.75, .43 * fold + .57 * shadow);
		color *= 1. - dark * day * .62;
		color *= 1.-.21*opacity*day;
		vec3 vapor = mix(vec3(.37,.49,.64),vec3(1.,.985,.94),cirrus * .76 + .28);
		if (volcanic) {
			vapor *= vec3(.87,.45,.24);
		}
		float silver = clamp((cumulus-shadow)*1.8,-.29,.37);
		vapor *= .94+silver;
		color = mix(color, vapor * (.056 + 1.07 * day), clouds);
		if (!wet && !volcanic) {
			float polar = abs(local.y+.11*local.x-.07*local.z);
			float oval = abs(polar-.81-.09*(fold-.5));
			float aurora = exp(-oval*46.)*(.12+.88*cirrus)*(.18+.82*(1.-sunset));
			color += mix(vec3(.09,.94,.82),vec3(.62,.24,1.),smoothstep(.8,.85,polar))*aurora;
		}
		vec3 air = mix(atmosphere, vec3(.9,.96,1.), pow(rim,7.) * .67);
		float twilight = smoothstep(-.23,.24,sun);
		color = mix(color,air*.54,twilight*.18*pow(rim,1.45));
		color += air * (.015 + .985 * twilight) * (.41 * pow(rim, 2.8) + .67 * pow(rim, 14.));
		color += vec3(.85,.36,.12) * exp(-abs(sun) * 15.) * pow(rim, 4.) * .43;
	}
	if (survey_detail > 0.) {
		// Direction-space rock fields continue through the poles and across
		// longitude 180. Mipmaps remove frequencies too small for this zoom.
		vec3 metres = local*survey_radius;
		float ranges = field(metres/154000.0,w);
		float valleys = field(metres/18400.0 + .22*ranges,w);
		float stone = field(metres/2100.0 + .16*valleys,w);
		float ridge_line = abs(ranges-.49 + .23*(valleys-.5));
		float strata = .63*ranges+.26*valleys+.11*stone;
		vec3 rock_normal = relief_normal(VERTEX,NORMAL,14000.0/survey_radius*(strata-ridge_line));
		float light = max(0.,dot(rock_normal,mat3(VIEW_MATRIX)*sunlight));
		vec3 bed = ground*(.42+.99*strata)*(.43+light);
		if (volcanic) {
			bed += glow*exp(-ridge_line*112.)*smoothstep(.27,.68,valleys);
		} else if (wet) {
			bed = mix(bed,vec3(.012,.11,.14)*(.36+stone),smoothstep(.55,.78,valleys));
		} else {
			bed += vec3(.013,.19,.27)*exp(-ridge_line*95.);
		}
		color = mix(color,bed+emission*.3,survey_detail);
	}
	ALBEDO = vec3(.003,.006,.013) + color;
}
