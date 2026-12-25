shader_type spatial;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 dust : source_color;
uniform vec3 mineral : source_color;
uniform bool hot;
uniform bool wet;
varying vec3 p;
void vertex(){
	p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	TANGENT = normalize(cross(NORMAL,vec3(0.,0.,1.)));
	BINORMAL = normalize(cross(TANGENT,NORMAL));
}
void fragment(){
	vec2 q = p.xz;
	float vein = texture(grain,q*.03125).r;
	float pool = texture(grain,q*.09375).r;
	float sand = texture(grain,q*.8125).r;
	float ridge = abs(texture(grain,q*.0625+vec2(.032*pool)).r-.5);
	float shore = smoothstep(.54,.67,pool*.31+vein*.69);
	float crack = (1.-smoothstep(.0,.038,ridge)) * shore;
	float crust = clamp(vein*.63+pool*.48+sand*.41-.24,0.,1.);
	vec3 base = mix(vec3(.056,.049,.079),dust,crust);
	ALBEDO = mix(base, mineral, shore*.24) * (.45+sand*.88);
	ROUGHNESS = wet ? .63-shore*.42 : .51+pool*.37;
	NORMAL_MAP = vec3(.5+(sand-.5)*.37,.5+(pool-.5)*.38,1.);
	EMISSION = mineral*crack*(hot ? 1.62 : .21);
}
