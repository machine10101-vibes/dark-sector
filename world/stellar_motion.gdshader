shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

uniform vec3 eye;
uniform vec3 shutter;
uniform float intensity;
varying vec3 flux;
varying vec2 offset_px;
varying float trail;
varying float sigma;

// Positions wrap outside the visible sphere. Project both ends of the
// shutter interval, then expand the glint in pixels, not in world metres.
void vertex() {
	vec3 p = fract(MODEL_MATRIX[3].xyz-eye+.5)-.5;
	vec3 view = mat3(VIEW_MATRIX)*p;
	vec3 prev = mat3(VIEW_MATRIX)*(p-shutter);
	float dist = length(p);
	float near_fade = smoothstep(.035,.095,dist)*smoothstep(.01,.04,-max(view.z,prev.z));
	float visible_flux = near_fade*(1.-smoothstep(.34,.49,dist))*intensity;
	vec2 lens = vec2(PROJECTION_MATRIX[0][0],PROJECTION_MATRIX[1][1]);
	vec2 now = lens*view.xy/max(.01,-view.z);
	vec2 old = lens*prev.xy/max(.01,-prev.z);
	vec2 motion = (now-old)*.5*VIEWPORT_SIZE;
	float span = length(motion);
	trail = min(span,VIEWPORT_SIZE.y*.082);
	vec2 axis = span > .001 ? motion/span : vec2(1.,0.);
	float mag = pow(INSTANCE_CUSTOM.x,3.);
	sigma = (.52+.44*mag)*clamp(VIEWPORT_SIZE.y/790.,.84,1.65);
	offset_px = (UV-.5)*vec2(trail+sigma*7.,sigma*7.);
	vec2 dx = axis*(offset_px.x-.5*trail)+vec2(-axis.y,axis.x)*offset_px.y;
	// Keep this entire layer behind local bodies, including at chart scale.
	POSITION = vec4(now+dx*2./VIEWPORT_SIZE,CLIP_SPACE_FAR,1.);
	vec3 tint = mix(vec3(.64,.8,1.),vec3(1.,.78,.49),INSTANCE_CUSTOM.y);
	flux = tint*visible_flux*(.3+1.6*mag)/(1.+.14*trail);
}

void fragment() {
	vec2 d = vec2(max(0.,abs(offset_px.x)-.5*trail),offset_px.y)/sigma;
	float r = dot(d,d);
	ALBEDO = flux*(exp(-r)+.09*exp(-r*.3));
	ALPHA = 1.;
}
