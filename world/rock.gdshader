shader_type spatial;

uniform sampler2D relief : source_color, filter_linear_mipmap;
uniform bool distant;
varying vec3 rock_pos;
varying vec3 weights;

void vertex() {
	rock_pos = VERTEX * 0.215 + 0.5;
	weights = pow(abs(NORMAL), vec3(4.0));
}

void fragment() {
	vec3 w = weights / max(dot(weights, vec3(1.0)), 0.0001);
	vec3 stone = texture(relief, rock_pos.zy).rgb * w.x
			+ texture(relief, rock_pos.xz).rgb * w.y
			+ texture(relief, rock_pos.xy).rgb * w.z;
	ALBEDO = (stone * 0.85 + vec3(0.085, 0.085, 0.115)) * (distant ? COLOR.rgb : vec3(1.0));
	ROUGHNESS = 0.91;
}
