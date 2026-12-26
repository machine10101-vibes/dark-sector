// Height in scene units, fragment position and normal in view space.
// Works on meshes without UV tangents. Limit the slope across sharp seams.
vec3 relief_normal(vec3 p, vec3 n, float height) {
	vec3 dx = dFdx(p), dy = dFdy(p);
	vec3 u = cross(dy,n), v = cross(n,dx);
	float det = dot(dx,u);
	vec3 slope = (u*dFdx(height) + v*dFdy(height)) * sign(det) / max(abs(det),1e-8);
	return normalize(n - slope * inversesqrt(1. + dot(slope,slope)*1.45));
}
