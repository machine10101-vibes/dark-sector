shader_type spatial;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec3 local;
void vertex() {
	local = VERTEX;
}
void fragment() {
	vec2 p = local.xz + local.y * vec2(.44,.93);
	float dirt = texture(grain,p*.34).r;
	float chip = texture(grain,p*3.4).r;
	float wear = smoothstep(.64,.76,chip*.68+dirt*.32);
	ALBEDO = mix(COLOR.rgb*(.58+.62*dirt+.24*chip),vec3(.47),wear*.6);
	ROUGHNESS = clamp(.23+.58*dirt+.16*chip-wear*.3,.22,.88);
	METALLIC = .32;
	EMISSION = COLOR.rgb * (1.-COLOR.a) * 2.35;
}
