shader_type spatial;
#include "res://world/relief.gdshaderinc"
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 pigment : source_color;
uniform bool crop;
varying vec3 p;

void vertex() {
	p = VERTEX;
}

void fragment() {
	vec2 uv = p.xz+vec2(.41,.92)*p.y;
	float speckle = texture(grain,uv*1.73).r;
	float fiber = texture(grain,uv*vec2(8.,1.)+.08*speckle).r;
	float vane = sin(38.*p.y+speckle*8.)*(1.-smoothstep(.04,.12,fwidth(p.y)));
	float rim = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.);
	ALBEDO = pigment*(.36+.54*speckle+.63*fiber+.14*vane);
	ALBEDO += pigment.gbr*.11*smoothstep(.56,.75,speckle);
	float branching = exp(-abs(sin(uv.x*67.+abs(uv.y)*34.+fiber*2.7))*8.)*(1.-smoothstep(.01,.09,length(fwidth(uv))));
	float dapple = smoothstep(.54,.7,speckle*.72+fiber*.28);
	ALBEDO *= mix(vec3(.72,.79,.85),vec3(1.27,1.06,.89),dapple);
	ALBEDO += pigment*branching*(crop ? .39 : .15);
	ROUGHNESS = crop ? .43+.27*fiber : .8-.26*speckle;
	EMISSION = pigment*rim*(crop ? .54 : .26);
	NORMAL = relief_normal(VERTEX,NORMAL,(.018*speckle+.007*fiber+.001*vane+.002*branching)*length(MODEL_MATRIX[0].xyz));
}
