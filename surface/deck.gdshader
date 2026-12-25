shader_type spatial;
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
	float edge = smoothstep(.006,.024,gap);
	vec3 base = mix(vec3(.115,.115,.15),dust,clamp(soil*1.5+chips*.65-.36,0.,1.));
	float lane = abs(abs(p.x)-2.78);
	float apron = max(abs(p.y+10.)-.54,abs(p.x)-3.);
	float caution = step(0.,-apron)*step(.48,fract(p.x*1.5+p.y));
	float stripe = max(caution,step(lane,.047)*step(.25,fract(p.y*.39)));
	float paint = clamp((grit-.28)*2.+gouge-.4,0.,1.)*stripe;
	base = mix(base,vec3(.86,.47,.09),paint*.85);
	float relief = .46+.47*soil+.52*grit+.16*gouge-.17*chips;
	ALBEDO = base*relief*mix(.35,1.,edge);
	ROUGHNESS = clamp(.42+grit*.27-wet*soil*.47+chips*.28,.16,.92);
	METALLIC = .13;
	NORMAL_MAP = vec3(.5+(grit-.5)*.34,.5+(gouge-.5)*.29,.98);
}
