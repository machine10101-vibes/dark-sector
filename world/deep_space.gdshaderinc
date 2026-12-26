// Coordinates in the tilted stellar disk. Positive Y points out of the disk.
vec3 disk_frame(vec3 p) {
	return vec3(p.x, .86*p.y - .510294*p.z, .510294*p.y + .86*p.z);
}

vec3 seeds(vec2 cell) {
	vec3 h = fract(vec3(cell.xyx) * vec3(.1031,.11369,.13787));
	h += dot(h, h.yzx + 19.19);
	return fract((h.xxy + h.yzz) * h.zyx);
}

// Integrate small stars over the pixel footprint, so distant groups keep
// their energy as the observer moves. Hue is independent of magnitude.
vec3 star_field(vec2 uv, float scale, float footprint, float rarity) {
	vec2 grid = uv * scale;
	vec3 rnd = seeds(floor(grid));
	vec2 delta = fract(grid) - .15 - .7*rnd.xy;
	float giant = smoothstep(.988,1.,rnd.z);
	float radius = .0026 + .003*giant;
	float pixel = scale*footprint;
	float area = radius + min(.021,.16*pixel*pixel);
	float r2 = dot(delta,delta);
	float core = exp(-r2/area)*radius/area;
	float halo = exp(-r2*56.)*giant;
	vec3 color = mix(vec3(.57,.74,1.),vec3(1.,.76,.49),smoothstep(.26,.88,rnd.x));
	return color * (core * pow(rnd.z,rarity) * (1.7 + 1.3*giant) + halo*.15);
}

vec3 starlight(vec3 d, float px) {
	vec3 w = pow(abs(d),vec3(6.));
	w /= dot(w,vec3(1.));
	return star_field(d.yz+sign(d.x),92.,px,4.)*w.x
		+ star_field(d.xz+sign(d.y),104.,px,4.)*w.y
		+ star_field(d.xy+sign(d.z),96.,px,4.)*w.z;
}

float cloud_layer(sampler2D field, vec3 p, vec3 w) {
	return dot(w,vec3(texture(field,p.yz).r,texture(field,p.zx).r,texture(field,p.xy).r));
}

// Edge-on view. Cool giants and hydrogen clouds sit behind a much thinner
// layer of absorbing dust. All samples use sky directions, including at poles.
vec3 local_arm(vec3 d, sampler2D field, float px) {
	vec3 p = disk_frame(d);
	vec3 w = pow(abs(p),vec3(4.));
	w /= dot(w,vec3(1.));
	float n = cloud_layer(field,p*.93,w);
	float f = cloud_layer(field,p*3.1+.18*n,w);
	float g = cloud_layer(field,p*13.7+.13*f,w);
	float detail = .4*n+.36*f+.24*g;
	// Backlit sheets of gas, broken up by colder foreground dust.
	float veil = smoothstep(.38,.69,.32*n+.46*f+.22*g);
	float thread = exp(-abs(f+.19*g-.64)*21.);
	float lane = p.y + (n-.5)*.056 + (f-.5)*.029 + (g-.5)*.013;
	float lat = abs(lane+.044*(veil-.5));
	float haze = exp(-abs(p.y)*7.);
	float dust = exp(-lat*40.)*clamp(1.04+1.4*(detail-.5),.25,1.25);
	float knot = smoothstep(.665,.91,.48*f+.29*g+.23*n);
	float warm = smoothstep(-.52,1.25,-p.x);
	vec3 absorption = exp(-dust*vec3(1.55,2.15,2.64));
	vec3 gas = mix(vec3(.52,.64,.87),vec3(1.,.81,.67),warm);
	vec3 band = gas*(.35+.53*detail)*haze + vec3(.052,.078,.123)*detail*detail;
	band += vec3(1.,.24,.39)*knot*(.145+.72*haze);
	band *= .67+.52*veil;
	band += mix(vec3(.044,.138,.25),vec3(.38,.084,.12),warm)*veil*(.28+.79*thread)*(.26+.91*haze);
	absorption *= exp(-thread*(1.-veil)*vec3(.23,.29,.38));
	vec3 points = starlight(d,px)*1.14;
	points += star_field(d.xz+.69,185.,px,2.2)*w.y;
	points += star_field(p.xy+1.4,218.,px,2.3)*w.z;
	points += star_field(p.zy-.75,209.,px,2.3)*w.x;
	return band*absorption + points*(.77+2.37*haze*sqrt(absorption));
}

// Perspective projection of a barred spiral. The camera and its ray are
// expressed in galactic radii, separately from the flight simulation's metres.
vec3 spiral_disk(vec3 d, vec3 eye, sampler2D field, float px) {
	vec3 ray = disk_frame(d);
	float t = eye.y / max(.001,-ray.y);
	vec2 p = eye.xz + ray.xz*t;
	float r = length(p);
	float edge = (1.-smoothstep(.83,1.38,r))*smoothstep(.01,.18,-ray.y);
	float footprint = min(.04,t*px);
	float a = texture(field,p*.97+.13).r;
	float b = texture(field,p*3.65+.075*a).r;
	float c = texture(field,p*13.2+.063*b).r;
	float grain = texture(field,p*46.+.124*c).r;
	float cloud = .32*a+.31*b+.23*c+.14*grain;
	float density = smoothstep(.28,.76,cloud);
	float theta = atan(p.y,p.x+.000001);
	float twist = theta + 3.95*log(.16+r) + (a-.5)*.76 + (b-.5)*.38;
	float phase = twist*4. + .85*sin(twist*2.+.3) + .65*sin(3.*theta+r*13.);
	float filament = .5+.5*cos(phase);
	float arm = pow(filament,1.9)*(.80+.20*cos(2.*twist));
	float ridge = smoothstep(.57,.98,.5+.5*cos(phase-1.14));
	float disk = exp(-r*2.25);
	float depth = (.26+1.14*arm)*(.31+1.26*density);
	vec2 bar = mat2(vec2(.83,-.56),vec2(.56,.83))*p;
	float bulge = exp(-length(bar*vec2(7.,10.)));
	float core = exp(-length(bar*vec2(19.,48.)));
	float dust = (.34+1.25*ridge)*(.14+1.26*smoothstep(.28,.72,.36*a+.39*b+.25*c));
	vec3 trans = exp(-vec3(.84,1.13,1.29)*dust*smoothstep(.01,.18,r));
	vec3 old = vec3(1.,.60,.39)*(1.34*core+.43*bulge+.12*disk);
	vec3 young = vec3(.55,.69,1.)*depth*disk*(.65+.73*grain)*smoothstep(.04,.42,r);
	float pockets = smoothstep(.704,.864,.57*b+.26*c+.17*grain);
	vec3 hydrogen = vec3(1.,.19,.38)*pockets*(.16+1.35*arm)*(.3+disk);
	vec3 stars = star_field(p,238.,footprint,2.6)+star_field(p+1.73,511.,footprint,1.9);
	vec3 light = (old+young+hydrogen)*trans;
	light += stars*(.26+depth*6.4+bulge)*(.29+disk)*sqrt(trans);
	// A second population sits above the dusty midplane. Its projection
	// separates from the lanes as the observer banks over the arm.
	vec2 high = p - ray.xz*min(t*.26,.044/max(.12,-ray.y));
	float puff = texture(field,high*2.14+.048*c).r;
	float cloudlet = texture(field,high*9.7+.081*puff).r;
	float knots = smoothstep(.46,.85,.55*puff+.45*cloudlet);
	vec3 swarm = star_field(high,365.,footprint,1.7);
	light += (swarm*5.2+vec3(.27,.34,.5)*.66)*knots*(.24+arm)*(.38+disk);
	light += vec3(.97,.29,.4)*pow(knots,5.4)*arm*1.16;
	light += vec3(.25,.21,.21)*disk*(.42+puff)*(.24+cloudlet);
	// Hot clusters along the nearer arm shine through holes in the dust.
	float arc = exp(-pow(abs(r-.54)*6.,2.))*smoothstep(-.25,.44,p.y);
	light += (vec3(.36,.49,.72)+swarm*6.)*arc*(.29+knots)*(.14+.63*density)*sqrt(trans);
	float lane_dust = smoothstep(.45,.7,puff+.13*cloudlet)*arm;
	light *= 1.-vec3(.22,.34,.44)*lane_dust;
	light += vec3(.09,.25,.35)*arc*knots*sqrt(trans);
	return light*edge + vec3(.28,.19,.19)*bulge*edge;
}
