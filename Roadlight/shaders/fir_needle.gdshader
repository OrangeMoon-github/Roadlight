shader_type spatial;
global uniform float night_amount;
global uniform vec3 night_moon_dir;
global uniform vec3 night_moon_color;
global uniform vec3 night_sky_color;
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
// Hand-painted fir needle-spray cards for the 3D Lakeside conifers.
// Canopy-shaped normals + wrap/backlight; wind sway matches fir_bark.
uniform sampler2D needle_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 cold_tint : source_color = vec3(0.82, 0.94, 0.93);
uniform vec3 frost_tint : source_color = vec3(0.78, 0.88, 0.92);
uniform float frost_amount = 0.085;
uniform float alpha_cut = 0.27;
uniform float tree_height = 5.6;
uniform float wind_strength = 1.0;
uniform float lod_fade_start = 42.0;
uniform float lod_fade_end = 60.0;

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
varying float lod_fade;

void vertex() {
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float phase = origin.x * 0.37 + origin.z * 0.53;
	float h = clamp(VERTEX.y / max(tree_height, 0.1), 0.0, 1.0);
	float bend = pow(h, 1.55) * wind_strength;
	float gust = 0.82;
	float wave = 0.5 + 0.5 * sin(phase + h * 1.7);
	vec3 wdir = normalize(vec3(0.72, 0.0, -0.62));
	vec3 disp = wdir * (0.014 + 0.050 * wave) * bend * gust;
	disp += vec3(wdir.z, 0.0, -wdir.x) * sin(phase * 1.4 + h * 4.0) * 0.006 * bend;
	// small extra needle-spray flutter, strongest near the card tip (UV.y small = tip)
	float tip = 1.0 - clamp(UV.y, 0.0, 1.0);
	float flut = sin(phase * 2.3 + VERTEX.x * 4.7 + VERTEX.z * 3.9 + VERTEX.y * 2.9);
	disp += vec3(0.55, 0.25, -0.4) * flut * 0.010 * (0.35 + 0.65 * tip) * wind_strength;
	VERTEX += disp;
	cloud_cov = cloud_cover_at(MODEL_MATRIX[3].xyz);
	float lod_d = length(MODEL_MATRIX[3].xyz - CAMERA_POSITION_WORLD);
	lod_fade = 1.0 - smoothstep(lod_fade_start, lod_fade_end, lod_d);
}

void fragment() {
	float lod_n = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	if (lod_n > lod_fade) discard;
	vec4 tx = texture(needle_tex, UV);
	float px = max(length(dFdx(UV)), length(dFdy(UV))) * 512.0;
	ALPHA = tx.a * (1.0 + max(log2(max(px, 1.0)), 0.0) * 0.32);
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	vec3 c = tx.rgb;
	float lum = dot(c, vec3(0.2126, 0.7152, 0.0722));
	c = mix(vec3(lum), c, 0.82);
	c *= cold_tint;
	// faint cool rim/frost on outer needle edges
	float edge = smoothstep(0.05, 0.34, tx.a) * (1.0 - smoothstep(0.45, 0.86, tx.a));
	c = mix(c, frost_tint * (0.55 + 0.45 * lum), edge * frost_amount);
	c *= COLOR.rgb;
	float cloud_shade = clamp(cloud_cov * cloud_shadow.w, 0.0, 1.0);
	c *= mix(vec3(1.0), vec3(0.62, 0.68, 0.84), cloud_shade);
	ALBEDO = c * mix(vec3(1.0), vec3(0.58, 0.70, 0.84), clamp(night_amount, 0.0, 1.0) * 0.72);
	vec3 nw_fill = normalize((INV_VIEW_MATRIX * vec4(normalize(NORMAL), 0.0)).xyz);
	vec3 md_fill = normalize(night_moon_dir);
	float wrap_m = clamp(dot(nw_fill, md_fill) * 0.5 + 0.5, 0.0, 1.0);
	float up_m = clamp(nw_fill.y * 0.5 + 0.5, 0.0, 1.0);
	float trans_m = 0.45 + 0.55 * clamp(tx.g * 1.6, 0.0, 1.0);
	EMISSION = ALBEDO * night_amount * (night_sky_color * (0.35 + 0.65 * up_m)
		+ night_moon_color * (0.10 + 0.90 * pow(wrap_m, 1.5)) * trans_m) * 0.62;
	ROUGHNESS = 0.84;
	METALLIC = 0.0;
	SPECULAR = 0.20;
}

void light() {
	vec3 n = normalize(NORMAL);
	float d = dot(n, LIGHT);
	float wrap = 0.30 + 0.70 * smoothstep(-0.42, 0.58, d);
	float cloud_vis = 1.0 - 0.58 * clamp(cloud_cov * cloud_shadow.w, 0.0, 1.0);
	float local_k = LIGHT_IS_DIRECTIONAL ? 1.0 : 0.46;
	vec3 local_tint = LIGHT_IS_DIRECTIONAL ? vec3(1.0) : vec3(1.08, 0.90, 0.62);
	float nk = LIGHT_IS_DIRECTIONAL ? clamp(night_amount, 0.0, 1.0) : 0.0;
	float sh_t = LIGHT_IS_DIRECTIONAL ? mix(mix(0.12, 0.28, nk), 1.0, ATTENUATION) : ATTENUATION;
	DIFFUSE_LIGHT += LIGHT_COLOR * wrap * sh_t / PI * cloud_vis * local_k * local_tint;
	// light bleeding through the needles when backlit / through sparse needle gaps
	float back = pow(clamp(dot(-VIEW, LIGHT), 0.0, 1.0), 2.0);
	vec3 back_col = mix(vec3(0.80, 0.93, 0.80), vec3(0.56, 0.80, 1.26), nk * 0.85);
	DIFFUSE_LIGHT += LIGHT_COLOR * back_col * back * (0.13 + nk * 0.16) * sh_t / PI * cloud_vis * local_k;
	DIFFUSE_LIGHT += LIGHT_COLOR * mix(vec3(0.30, 0.34, 0.18), vec3(0.28, 0.42, 0.62), nk) * sh_t * (0.08 + 0.05 * nk) * cloud_vis / PI * local_k;
}
