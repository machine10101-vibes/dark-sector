shader_type spatial;
render_mode unshaded;
#include "res://world/ring_density.gdshaderinc"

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
	float mu = max(0., dot(n, eye));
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
	if (volcanic) {
		// Dark glass crust and glowing fractures below ash fields.
		float fault = field(local * .71 + ridge * .11, w);
		float joint = abs(fault + .092 * detail - .561);
		float lava = smoothstep(.065,.64,terrain.a) * (.07 + .56 * fracture);
		lava += (1. - smoothstep(.001,.016,joint)) * (.07 + .92 * fracture);
		emission += vec3(.23,.042,.004) * exp(-joint * 20.) * fracture;
		emission += glow * lava * 1.28 + vec3(1.,.64,.16) * lava * lava * .7;
		ground = mix(ground * vec3(.77,.63,.56),vec3(.094,.063,.06),fracture * .68);
	} else if (airless) {
		ground = terrain.rgb * (.33 + fracture * .58);
	} else if (wet) {
		water = 1. - smoothstep(.18,.46,ground.g + .12 * (ridge - .5));
		ground = mix(ground * vec3(.43,.46,.42), vec3(.013,.071,.105), water);
	} else {
		float frost = smoothstep(.32,.79,ground.r + .24 * (ridge - .5));
		ground = mix(vec3(.012,.082,.18), ground * vec3(.61,.74,.82), frost);
		water = 1. - frost;
		emission = glow * smoothstep(.06,.48,terrain.a) * (1. - sunset) * fracture;
	}
	float glint = pow(max(0., dot(reflect(-sunlight, n), eye)), 76.);
	ground += vec3(1.,.86,.59) * glint * water * (.23 + detail);
	vec3 color = ground * (.032 + day * (.79 + .36 * fracture)) + emission;

	if (!airless) {
		// Separate high winds from the spinning surface. Sample the sunward
		// cloud column a second time to cast displaced shadows on the ground.
		vec3 wind = local + vec3(local.z, 0., -local.x) * weather;
		float fold = field(wind * .86 + .31, w);
		vec3 p = wind * 2.09 + fold * .36;
		float cumulus = field(p, w);
		float cirrus = field(p * 3.14 + cumulus * .26, w);
		float opacity = smoothstep(.47,.72, .41 * fold + .34 * cumulus + .25 * cirrus);
		float clouds = opacity * (volcanic ? .21 : .82);
		vec3 local_sun = transpose(mat3(MODEL_MATRIX)) * sunlight;
		float shadow = field(p + .031 * normalize(local_sun), w);
		float dark = smoothstep(.45,.75, .43 * fold + .57 * shadow);
		color *= 1. - dark * day * .62;
		vec3 vapor = mix(vec3(.37,.49,.64),vec3(1.,.985,.94),cirrus * .76 + .28);
		if (volcanic) {
			vapor *= vec3(.87,.45,.24);
		}
		color = mix(color, vapor * (.056 + 1.07 * day), clouds);
		vec3 air = mix(atmosphere, vec3(.9,.96,1.), pow(rim,7.) * .67);
		float twilight = smoothstep(-.23,.24,sun);
		color += air * (.015 + .985 * twilight) * (.41 * pow(rim, 2.8) + .67 * pow(rim, 14.));
		color += vec3(.85,.36,.12) * exp(-abs(sun) * 15.) * pow(rim, 4.) * .43;
	}
	ALBEDO = vec3(.003,.006,.013) + color;
}
