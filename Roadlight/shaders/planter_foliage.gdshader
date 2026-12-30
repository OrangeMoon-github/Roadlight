shader_type spatial;
global uniform float night_amount;
global uniform vec3 night_moon_dir;
global uniform vec3 night_moon_color;
global uniform vec3 night_sky_color;
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
// Hand-painted shrub / grass / flower sprigs for planters and bushes.
uniform sampler2D foliage_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float alpha_cut = 0.38;
uniform float plant_height = 1.35;
uniform float wind_strength = 1.0;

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
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	cloud_cov = cloud_cover_at(origin);
	float phase = origin.x * 0.61 + origin.z * 0.43;
	float h = clamp(VERTEX.y / max(plant_height, 0.15), 0.0, 1.2);
	float w = pow(h, 1.35) * wind_strength;
	float wave = 0.55 + 0.45 * sin(phase + h * 1.8);
	vec3 wdir = normalize(vec3(0.72, 0.0, -0.62));
	VERTEX += wdir * 0.030 * wave * w;
	VERTEX += vec3(wdir.z, 0.0, -wdir.x) * sin(phase * 1.7 + VERTEX.x * 6.0 + VERTEX.z * 5.0) * 0.012 * w;
}

void fragment() {
	vec4 tx = texture(foliage_tex, UV);
	float px = max(length(dFdx(UV)), length(dFdy(UV))) * 1024.0;
	ALPHA = tx.a * (1.0 + max(log2(max(px, 1.0)), 0.0) * 0.18);
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	if (COLOR.a < 0.5) {
		tx = vec4(1.0);
		ALPHA = 1.0;
	}
	vec3 c = tx.rgb * COLOR.rgb;
	float cloud_shade = clamp(cloud_cov * cloud_shadow.w, 0.0, 1.0);
	c *= mix(vec3(1.0), vec3(0.62, 0.68, 0.84), cloud_shade);
	ALBEDO = c * mix(vec3(1.0), vec3(0.58, 0.70, 0.84), clamp(night_amount, 0.0, 1.0) * 0.72);
	vec3 nw_fill = normalize((INV_VIEW_MATRIX * vec4(normalize(NORMAL), 0.0)).xyz);
	vec3 md_fill = normalize(night_moon_dir);
	float wrap_m = clamp(dot(nw_fill, md_fill) * 0.5 + 0.5, 0.0, 1.0);
	float up_m = clamp(nw_fill.y * 0.5 + 0.5, 0.0, 1.0);
	EMISSION = ALBEDO * night_amount * (night_sky_color * (0.35 + 0.65 * up_m)
		+ night_moon_color * (0.10 + 0.90 * pow(wrap_m, 1.5)) * 0.72) * 0.62;
	ROUGHNESS = 0.78;
	METALLIC = 0.0;
	SPECULAR = 0.22;
}

void light() {
	vec3 n = normalize(NORMAL);
	float d = dot(n, LIGHT);
	float wrap = 0.34 + 0.66 * smoothstep(-0.42, 0.58, d);
	float cloud_vis = 1.0 - 0.55 * clamp(cloud_cov * cloud_shadow.w, 0.0, 1.0);
	float local_k = LIGHT_IS_DIRECTIONAL ? 1.0 : 0.55;
	float nk = LIGHT_IS_DIRECTIONAL ? clamp(night_amount, 0.0, 1.0) : 0.0;
	float sh_t = LIGHT_IS_DIRECTIONAL ? mix(mix(0.12, 0.28, nk), 1.0, ATTENUATION) : ATTENUATION;
	DIFFUSE_LIGHT += LIGHT_COLOR * wrap * sh_t / PI * cloud_vis * local_k;
	float back = pow(clamp(dot(-VIEW, LIGHT), 0.0, 1.0), 2.0);
	vec3 back_col = mix(vec3(0.88, 0.96, 0.78), vec3(0.58, 0.82, 1.24), nk * 0.82);
	DIFFUSE_LIGHT += LIGHT_COLOR * back_col * back * (0.12 + nk * 0.14) * sh_t / PI * cloud_vis * local_k;
}
