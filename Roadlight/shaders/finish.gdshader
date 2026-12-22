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

void vertex() {
	local_pos = VERTEX;
	axis = NORMAL;
}

// Project in object space so grain moves with the part, including the RV.
float sample_grain(vec3 p, vec3 weight) {
	return dot(weight, vec3(texture(grain,p.yz).r, texture(grain,p.zx).r, texture(grain,p.xy).r));
}

void fragment() {
	vec3 w = pow(abs(axis),vec3(5.));
	w /= max(dot(w,vec3(1.)),.001);
	vec3 p = local_pos;
	float grit = sample_grain(p * 2.8, w) - .5;
	float fleck = sample_grain(p * .43, w) - .5;
	float variation = grit * .13 + fleck * .09;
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
	} else if (surface_type == 4) {
		CLEARCOAT = .48;
		CLEARCOAT_ROUGHNESS = .27;
	}
	// Surface gradient bump mapping also works on imported meshes without UVs.
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 u = cross(dy,NORMAL), v = cross(NORMAL,dx);
	float det = dot(dx,u);
	vec3 gradient = (dFdx(grit)*u + dFdy(grit)*v) * sign(det);
	NORMAL = normalize(NORMAL - relief*gradient/max(abs(det),.00000001));
	ALBEDO = tint * (1. + variation);
	METALLIC = metalness;
	ROUGHNESS = clamp(matte + grit*.22 + fleck*.14,.13,.98);
}
