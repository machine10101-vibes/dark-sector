shader_type spatial;
#include "res://world/relief.gdshaderinc"
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 dust : source_color;
uniform float wet;
varying vec2 p;
void vertex(){ p = VERTEX.xz; }
float field(vec2 uv){return texture(grain,uv).r;}
void fragment(){
	float soil = field(p*.081);
	float grit = field(p*1.83);
	float gouge = field(p*vec2(.24,4.));
	float chips = smoothstep(.53,.72,grit*.72+soil*.28);
	vec2 joint = abs(fract((p+vec2(2.,.64))*.25)-.5)*4.;
	float gap = min(joint.x,joint.y);
	float aa = min(.08,length(fwidth(p))*.42);
	float edge = smoothstep(.006,.027+aa,gap);
	float lip = 1.-smoothstep(.004,.016+aa,abs(gap-.062));
	float stud = length(joint-.16);
	float bolt = 1.-smoothstep(.021,.038+aa,stud);
	float seat = 1.-smoothstep(.052,.072+aa,stud);
	float vent = max(abs(abs(p.x)-3.6)-.19,abs(fract(p.y*.5)-.5)-.32);
	float grate = (1.-smoothstep(-aa,aa+.001,vent)) *
		mix(.55,smoothstep(.28,.49,fract(p.y*9.)),1.-smoothstep(.02,.09,aa));
	vec3 base = mix(vec3(.115,.115,.15),dust,clamp(soil*1.1+chips*.54-.38,0.,.64));
	float lane = abs(abs(p.x)-2.78);
	float apron = max(abs(p.y+10.)-.54,abs(p.x)-3.);
	float caution = step(0.,-apron)*step(.48,fract(p.x*1.5+p.y));
	float stripe = max(caution,step(lane,.047)*step(.25,fract(p.y*.39)));
	float paint = clamp((grit-.28)*2.+gouge-.4,0.,1.)*stripe;
	base = mix(base,vec3(.86,.47,.09),paint*.85);
	float relief = .46+.47*soil+.52*grit+.16*gouge-.17*chips;
	float recess = 1.-edge+.6*seat-.44*bolt+.85*grate;
	ALBEDO = base*relief*(1.-.73*recess)+vec3(.08*lip+.17*bolt);
	ROUGHNESS = clamp(.53+grit*.27-wet*soil*.24+chips*.18-.21*lip,.35,.92);
	METALLIC = .33+.19*bolt;
	SPECULAR = .23;
	float depth = .007*grit+.003*gouge+.004*lip-.021*recess;
	NORMAL = relief_normal(VERTEX,NORMAL,depth);
}
