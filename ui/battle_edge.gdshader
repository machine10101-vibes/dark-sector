shader_type canvas_item;

uniform float hit = 0.0;

void fragment() {
	vec2 d = abs(UV * 2.0 - 1.0);
	float edge = smoothstep(0.55, 1.25, length(d));
	float glass = smoothstep(0.78, 1.0, UV.y);
	COLOR = vec4(mix(vec3(0.004, 0.013, 0.035), vec3(0.64, 0.13, 0.04), hit * edge), .30 * edge + .43 * glass + .25 * hit * edge);
}
