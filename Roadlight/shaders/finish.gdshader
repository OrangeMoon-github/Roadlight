shader_type spatial;
render_mode specular_schlick_ggx;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color;
uniform float metalness;
uniform float matte;
uniform float relief;
uniform int surface_type;
varying vec3 local_pos;
varying vec3 axis;

uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;
uniform vec4 cloud_shadow = vec4(0.000052, 0.40, 2250.0, 0.72);
uniform vec2 cloud_wind = vec2(11.0, -7.0);
uniform float cloud_time = 0.0;
uniform vec3 cloud_sun = vec3(0.45, 0.62, 0.35);
varying float cloud_cov;
float cloud_cover_at(vec3 p) {
	vec3 dir = normalize(cloud_sun);
	float t = (cloud_shadow.z - p.y) / max(dir.y, 0.15);
	vec2 q = (p.xz + dir.xz * t + cloud_wind * cloud_time) * cloud_shadow.x;
	float shape = textureLod(cloud_noise, q, 2.0).r * 0.72 + textureLod(cloud_noise, q * 3.7 + vec2(0.31, 0.77), 3.5).r * 0.56 - 0.12;
	return clamp((shape - (1.0 - cloud_shadow.y)) * 6.0, 0.0, 1.0) * smoothstep(0.0, 0.14, dir.y);
}

void vertex() {
	local_pos = VERTEX;
	axis = NORMAL;
	cloud_cov = cloud_cover_at((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

// Project in object space so grain moves with the part, including the RV.
float sample_grain(vec3 p, vec3 weight) {
	return dot(weight, vec3(texture(grain,p.yz).r, texture(grain,p.zx).r, texture(grain,p.xy).r));
}

float hash21(vec2 p) {
	vec3 a = fract(p.xyx * vec3(0.1031, 0.103, 0.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

void fragment() {
	vec3 w = pow(abs(axis),vec3(5.));
	w /= max(dot(w,vec3(1.)),.001);
	vec3 p = local_pos;
	float grit = sample_grain(p * 2.8, w) - .5;
	float fleck = sample_grain(p * .43, w) - .5;
	float variation = grit * .13 + fleck * .09;
	float bump = grit;
	float rough = 0.;
	float spec = .62;
	if (surface_type == 1) { // brushed metal
		grit = sample_grain(p * vec3(.84,8.,6.), w) - .5;
		variation += grit * .29;
	} else if (surface_type == 2) { // pebbled upholstery
		grit = abs(grit) * 2.;
		variation += grit * .25;
	} else if (surface_type == 3) { // longitudinal timber
		float fibre = sample_grain(p * vec3(1.8,1.,.11),w) - .5;
		float ring = sin(p.x*225.+fibre*7.+sin(p.z*4.));
		variation += fibre*.54 + ring*.069;
		grit = fibre + ring*.14;
	} else if (surface_type == 5) {
		// Sawn maple with fine, meandering pores running across the dashboard.
		float height = p.y + .64 * p.z;
		float warp = texture(grain,vec2(.09*p.x,.27*height)).r - .5;
		float h = height + warp*.033 + sin(p.x*4.+height*13.)*.004;
		float fibre = texture(grain,vec2(p.x*.085,h*2.8)).r - .5;
		float ribbon = sin(h*338.+warp*5.+fibre*2.);
		float ray = texture(grain,vec2(p.x*.19,h*8.)).r - .5;
		variation = fibre*.47 + ribbon*.058 + ray*.29 + warp*.16;
		grit = fibre + ray*.36;
		CLEARCOAT = .27;
		CLEARCOAT_ROUGHNESS = .37;
	} else if (surface_type == 4) {
		CLEARCOAT = .48;
		CLEARCOAT_ROUGHNESS = .27;
	} else if (surface_type == 6) {
		// Polished chrome: keep the grain out of the mirror so it stays crisp.
		variation *= .1;
		grit *= .1;
	} else if (surface_type == 7) {
		// Timber slab; its top face is a lacquered plank floor.
		float fibre = sample_grain(p * vec3(1.8,1.,.11),w) - .5;
		float ring = sin(p.x*225.+fibre*7.+sin(p.z*4.));
		variation += fibre*.54 + ring*.069;
		grit = fibre + ring*.14;
		if (axis.y > .7) {
			// Boards run along the vehicle. Each has its own tone, its own
			// stretch of grain and a slightly eased edge, so the reflection
			// breaks at the joints instead of reading as one sheet of glass.
			float pw = .15;
			float pl = 1.4;
			float bx = p.x / pw;
			float board = floor(bx);
			float fx = bx - board;
			float bz = (p.z + hash21(vec2(board,3.7)) * pl) / pl;
			float seg = floor(bz);
			float fz = bz - seg;
			float rnd = hash21(vec2(board,seg));
			float rnd2 = hash21(vec2(seg,board) + 11.3);
			// Metres to the nearest long seam and end joint, with the pixel
			// footprint per axis so both fade out instead of shimmering.
			float ex = min(fx,1.-fx) * pw;
			float ez = min(fz,1.-fz) * pl;
			vec2 fp = max(abs(dFdx(p.xz)),abs(dFdy(p.xz)));
			float jx = (1. - smoothstep(.0012,.0032,ex)) * clamp(.0032 / max(fp.x,.00001),0.,1.);
			float jz = (1. - smoothstep(.0012,.0032,ez)) * clamp(.0032 / max(fp.y,.00001),0.,1.);
			float joint = max(jx,jz);
			float bevel = max((1. - smoothstep(0.,.011,ex)) * clamp(.011 / max(fp.x,.00001),0.,1.), (1. - smoothstep(0.,.011,ez)) * clamp(.011 / max(fp.y,.00001),0.,1.));
			float streak = texture(grain,vec2(p.x*2.1 + rnd*9.7, p.z*.13 + rnd2*5.3)).r - .5;
			float wear = texture(grain,p.xz*.31 + 4.2).r - .5;
			variation = (rnd-.5)*.17 + streak*.36 + sin((p.x + rnd*3.)*190. + streak*6.)*.035 - joint*.36;
			grit = 0.;
			fleck = 0.;
			bump = -bevel;
			rough = (rnd-.5)*.05 + abs(streak)*.09 + wear*.07 + joint*.45;
			spec = .9;
		}
	}
	// Surface gradient bump mapping also works on imported meshes without UVs.
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 u = cross(dy,NORMAL), v = cross(NORMAL,dx);
	float det = dot(dx,u);
	vec3 gradient = (dFdx(bump)*u + dFdy(bump)*v) * sign(det);
	NORMAL = normalize(NORMAL - relief*gradient/max(abs(det),.00000001));
	float cloud_shade = clamp(cloud_cov * cloud_shadow.w, 0.0, 1.0);
	ALBEDO = tint * (1. + variation) * mix(vec3(1.0), vec3(0.62, 0.68, 0.84), cloud_shade);
	METALLIC = metalness;
	ROUGHNESS = clamp(matte + rough + grit*.22 + fleck*.14,.13,.98);
	SPECULAR = spec;
}
