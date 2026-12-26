shader_type spatial;
#include "res://world/relief.gdshaderinc"
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;

// Rebuild the yard's object-space panel joints, lost on export to glTF.
uniform vec3 paint : source_color;
uniform vec3 trim : source_color;
uniform float panel_scale = 1.0;
uniform float metal = 0.4;
uniform bool glass;
uniform bool ceramic;
uniform bool livery;
uniform float kit = 0.;
varying vec3 hull;
varying vec3 facing;

void vertex() {
	hull = VERTEX;
	facing = abs(NORMAL);
}

void fragment() {
	// Project onto the dominant face, including bow and engine bulkheads.
	vec2 plane = facing.y > facing.z ? hull.xz : hull.xy;
	if (facing.x > max(facing.y, facing.z)) {
		plane = hull.zy;
	}
	vec2 deck = plane * vec2(.23, .49) * panel_scale;
	float footprint = max(length(dFdx(deck)), length(dFdy(deck)));
	float close = 1.0 - smoothstep(.12, .48, footprint);
	// Louvres are twelve to a panel: drop them long before they alias to specks.
	float fine = 1.0 - smoothstep(.015, .055, footprint);
	deck.x += .37 * mod(floor(deck.y), 3.0);
	vec2 id = floor(deck);
	vec3 h = fract(id.xyx * vec3(.1031, .1030, .0973));
	h += dot(h, h.yzx + 33.33);
	float noise = fract((h.x + h.y) * h.z);
	vec2 cell = fract(deck);
	vec2 d = min(cell, 1.0 - cell) * vec2(2.0, 1.0);
	float edge = min(d.x, d.y);
	// Filter narrow grooves before they collapse to subpixel black lines.
	float blur = min(.12, footprint * .45);
	float seam = (1.0 - smoothstep(.006 - blur, .043 + blur, edge)) * close;
	float lip = (1. - smoothstep(.006, .027 + blur, abs(edge - .057))) * close;
	float grazing = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	// At distance the grille reads as a recess instead of a noisy stripe.
	float recess = step(.84, noise) * step(.24, cell.x) * step(cell.x, .76)
			* step(.24, cell.y) * step(cell.y, .68);
	float vents = recess * smoothstep(.33, .64, fract(cell.x * 12.));
	float panel = mix(.70, .51 + .36 * noise, close);
	panel *= 1. - seam * .64 - mix(.27 * recess, .62 * vents, fine) * close;
	vec3 alloy = paint * panel + vec3(.13, .16, .19) * lip;
	// Fasteners inset at the corners fade before their heads alias.
	vec2 stud = d - vec2(.135, .127);
	float rivet = (1. - smoothstep(.012, .043, length(stud))) * fine;
	alloy = mix(alloy, vec3(.22, .24, .26), rivet);
	float light_strip = step(.7, noise) * step(.10, cell.x) * step(cell.x, .31)
			* (1.0 - smoothstep(.016, .067, abs(cell.y - .84)));
	// Recessed bands of cabin lights along vertical hull panels.
	float windows = (1. - smoothstep(.05, .105, abs(cell.y - .45))) *
			step(.16, cell.x) * step(cell.x, .84) * step(.59, noise) *
			smoothstep(.24, .36, fract(cell.x * 6.)) * (1. - facing.y) * close;
	// Streaks follow the plates. Keep the texture coordinates continuous
	// across staggered rows so mip selection stays stable at their edges.
	vec2 uv = plane * panel_scale;
	float oil = texture(grain,uv*.19).r;
	float tool = texture(grain,uv*vec2(.52,4.8)).r;
	float flakes = texture(grain,uv*1.68).r;
	float scuff = smoothstep(.56,.79,flakes*.63+tool*.37)*(.26+lip+.34*seam)*close;
	float streak = smoothstep(.56,.77,oil*.65+tool*.35)*close;
	alloy *= 1.+close*(.37*(oil-.5)+.27*(tool-.5))-.28*streak;
	alloy = mix(alloy,vec3(.47,.5,.54),min(.8,scuff));
	// Form the inspection lid with chamfered corners and a recessed latch.
	vec2 pad = abs(cell-.5)*vec2(1.56,1.);
	float hatch = max(max(pad.x-.46,pad.y-.32),pad.x+pad.y-.67);
	float lid = (1.-smoothstep(-blur,.002+blur,hatch))*step(noise,.29)*close;
	float gasket = (1.-smoothstep(.008,.033+blur,abs(hatch)))*step(noise,.29)*close;
	float latch = (1.-smoothstep(.014,.046+blur,length((cell-vec2(.29,.5))*vec2(1.,.44))))*lid;
	alloy = mix(alloy,alloy*.61+vec3(.055,.069,.086),lid)*(1.-.81*gasket-.74*latch);
	// Match registration stripes across all parts of the same keel. The
	// proving range's heavy kit uses wide bands, the Runner a narrow slash.
	float stroke = abs(fract((hull.x+.37*abs(hull.z))*panel_scale*.051+.19)-.5);
	float span = .042+.026*kit+(livery ? .024 : 0.);
	float aa = max(.0005,fwidth(stroke));
	float band = 1.-smoothstep(span-aa,span+aa,stroke);
	float pin = 1.-smoothstep(.002,.009+aa,abs(stroke-span-.019));
	float enamel = (ceramic ? 1. : 0.) * (1.-scuff)*(1.-seam)*(1.-recess*close);
	alloy = mix(alloy,mix(vec3(.012,.026,.05),trim,.08+.33*pin),enamel*min(1.,band+.87*pin));
	float step_light = (1.-smoothstep(.01,.044+blur,abs(cell.y-.16)))*step(.61,cell.x)*step(cell.x,.82)*lid;
	// Counterbored sockets, inset seals and a broken safety stripe on service covers.
	float radial = length(stud);
	float socket = (1.-smoothstep(.034,.059+blur,radial))*fine;
	float hazard = smoothstep(.4,.58,fract(11.*cell.x+5.5*cell.y))*lid*fine;
	hazard *= (1.-smoothstep(.018,.039,abs(cell.y-.71)))*step(.47,cell.x);
	float weld = exp(-abs(edge-.072)*123.)*(.28+.66*flakes)*close;
	alloy = mix(alloy,vec3(.027,.033,.043),socket);
	alloy += vec3(.36,.42,.47)*(rivet*.87+weld*.27);
	alloy = mix(alloy,vec3(.81,.36,.051),hazard*.9);
	float relief = -.012*socket+.009*weld+.016*lip-.028*seam-.019*recess*close-.009*vents*fine+.013*rivet;
	relief += .019*lid-.033*gasket-.021*latch+.009*band*enamel;
	relief += (.003*tool-.004*scuff)*close;
	float scale = length(MODEL_MATRIX[0].xyz)/max(.001,panel_scale);
	vec3 plate_normal = relief_normal(VERTEX,NORMAL,relief*scale);
	NORMAL = glass ? NORMAL : plate_normal;
	vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	float sky = smoothstep(-.1,.68,ray.y);
	float strip = exp(-abs(ray.y-.42)*35.)+.53*exp(-abs(ray.y+.15)*42.);
	vec3 reflected = mix(vec3(.055,.036,.024),vec3(.19,.35,.52),sky)+strip*vec3(.54,.69,.81);
	float gold = smoothstep(.44,.94,grazing);
	vec3 coat = mix(vec3(.055,.32,.51),vec3(.95,.42,.09),gold);
	float studio = smoothstep(.79,.87,abs(ray.x+.14*ray.z))*(.28+.72*sky);
	reflected += mix(vec3(.16,.22,.34),vec3(.69,.83,1.),studio)*sky*.46;
	coat = mix(coat,vec3(.95,.63,.22),pow(1.-abs(ray.y),6.)*.62);
	ALBEDO = glass ? paint*.09+coat*.17 : alloy;
	ROUGHNESS = glass ? .1 : clamp(mix(.5,.32+noise*.21,close)+.24*seam-.15*lip
			+.19*streak+.16*(flakes-.5)-.11*scuff,.22,.87);
	METALLIC = glass ? .61 : metal;
	EMISSION = trim * (glass ? .084 : light_strip*close*.99+grazing*.09);
	EMISSION += reflected * (glass ? .55+.45*grazing : (.043+.19*grazing)*metal);
	EMISSION += glass ? coat*(.11+.32*strip) : trim*(step_light*1.6+.18*pin*enamel);
	EMISSION += vec3(1., .67, .29) * windows * .78;
}
