shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 tint : source_color;
uniform float clock;
uniform bool flare;
void fragment(){
	vec2 q = UV*2.-1.;
	float d = length(q);
	float fog = texture(grain, UV*vec2(.26,.59)+vec2(sin(clock*.6)*.046,clock*.15)).r;
	float mist = texture(grain, UV*.81+vec2(0.,clock*.26)).r;
	float cloud = smoothstep(.24,.69,fog*.65+mist*.35);
	ALBEDO = tint * (flare ? 1.4 : .65+fog*.65);
	ALPHA = flare ? .68*pow(max(0.,1.-d),3.) : cloud*.48*(1.-smoothstep(.05,.99,d));
}
