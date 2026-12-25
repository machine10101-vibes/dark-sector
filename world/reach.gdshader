shader_type sky;
#include "res://world/deep_space.gdshaderinc"

uniform sampler2D vapor : filter_linear_mipmap, repeat_enable;
uniform vec3 observer = vec3(0.);
uniform float lift = 0.;

void sky() {
	if (AT_CUBEMAP_PASS) {
		COLOR = vec3(.02,.027,.05);
	} else {
		vec3 d = EYEDIR;
		float px = max(length(dFdx(d)),length(dFdy(d)));
		vec3 light = vec3(.003,.005,.011);
		if (lift < 1.) {
			light += local_arm(d,vapor,px)*(1.-lift);
		}
		if (lift > 0.) {
			light += lift*(spiral_disk(d,observer,vapor,px)+starlight(d,px)*.19);
		}
		COLOR = light;
	}
}
