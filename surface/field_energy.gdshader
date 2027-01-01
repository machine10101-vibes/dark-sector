shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform bool pulse = false;
uniform float phase;
varying vec3 local;
void vertex(){
	local = VERTEX;
}
void fragment(){
	vec3 n = normalize(local);
	float rim = pow(1.0 - abs(dot(normalize(NORMAL),normalize(VIEW))), 3.0);
	float az = atan(n.z,n.x);
	float band = abs(fract(n.y*3.0-phase)-0.5);
	float sweep = 1.0-smoothstep(0.0,0.045,band);
	float strut = 1.0-smoothstep(0.0,0.024,abs(sin(az*12.0)));
	float foot = 1.0-smoothstep(0.01,0.07,abs(n.y));
	vec3 tint = pulse ? vec3(0.07,0.53,1.) : vec3(0.025,0.94,0.57);
	float glow = 0.048 + rim*0.52 + foot*0.56 + sweep*0.17 + strut*0.15;
	if(abs(n.y)<0.001) discard;
	if(pulse){
		glow = (glow + 0.22*rim + 0.15*sweep)*(1.-smoothstep(0.5,1.,phase));
	}
	ALBEDO = tint + vec3(0.17,0.24,0.22)*foot;
	ALPHA = clamp(glow,0.,1.);
}
