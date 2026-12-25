shader_type sky;
#include "res://world/deep_space.gdshaderinc"
uniform sampler2D vapor : filter_linear_mipmap, repeat_enable;
uniform bool ember;

void sky() {
	if (AT_CUBEMAP_PASS) {
		COLOR = vec3(.018,.025,.038);
	} else {
		vec3 d = EYEDIR;
		float px = max(length(dFdx(d)),length(dFdy(d)));
		vec3 tint = ember ? vec3(1.,.72,.58) : vec3(.84,.94,1.);
		COLOR = vec3(.004,.007,.013)+local_arm(d,vapor,px)*tint*.66;
	}
}
