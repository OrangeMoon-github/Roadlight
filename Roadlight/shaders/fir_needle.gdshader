shader_type spatial;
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

void vertex() {
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float phase = origin.x * 0.37 + origin.z * 0.53;
	float h = clamp(VERTEX.y / max(tree_height, 0.1), 0.0, 1.0);
	float bend = pow(h, 1.55) * wind_strength;
	float gust = 0.72 + 0.28 * sin(TIME * 0.24 + phase * 0.6);
	float wave = 0.5 + 0.5 * sin(TIME * 0.78 + phase + h * 1.7);
	vec3 wdir = normalize(vec3(0.72, 0.0, -0.62));
	vec3 disp = wdir * (0.014 + 0.050 * wave) * bend * gust;
	disp += vec3(wdir.z, 0.0, -wdir.x) * sin(TIME * 1.15 + phase * 1.4 + h * 4.0) * 0.006 * bend;
	// small extra needle-spray flutter, strongest near the card tip (UV.y small = tip)
	float tip = 1.0 - clamp(UV.y, 0.0, 1.0);
	float flut = sin(TIME * 2.1 + phase * 2.3 + VERTEX.x * 4.7 + VERTEX.z * 3.9 + VERTEX.y * 2.9);
	disp += vec3(0.55, 0.25, -0.4) * flut * 0.010 * (0.35 + 0.65 * tip) * wind_strength;
	VERTEX += disp;
}

void fragment() {
	vec4 tx = texture(needle_tex, UV);
	float px = max(length(dFdx(UV)), length(dFdy(UV))) * 512.0;
	ALPHA = tx.a * (1.0 + max(log2(max(px, 1.0)), 0.0) * 0.32);
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	vec3 c = tx.rgb;
	float lum = dot(c, vec3(0.2126, 0.7152, 0.0722));
	c = mix(vec3(lum), c, 0.82);
	c *= cold_tint * mix(vec3(0.86, 0.93, 1.09), vec3(1.32, 1.16, 0.93), smoothstep(0.18, 0.92, 1.0 - fract(UV.y * 2.0)));
	// faint cool rim/frost on outer needle edges
	float edge = smoothstep(0.05, 0.34, tx.a) * (1.0 - smoothstep(0.45, 0.86, tx.a));
	c = mix(c, frost_tint * (0.55 + 0.45 * lum), edge * frost_amount);
	c *= COLOR.rgb;
	ALBEDO = c;
	ROUGHNESS = 0.84;
	METALLIC = 0.0;
	SPECULAR = 0.20;
}

void light() {
	vec3 n = normalize(NORMAL);
	float d = dot(n, LIGHT);
	float wrap = 0.24 + 0.51 * smoothstep(-0.32, 0.18, d) + 0.22 * smoothstep(0.49,0.80,d);
	DIFFUSE_LIGHT += LIGHT_COLOR * wrap * ATTENUATION / PI;
	// light bleeding through the needles when backlit
	float back = pow(clamp(dot(-VIEW, LIGHT), 0.0, 1.0), 2.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * vec3(0.80, 0.93, 0.80) * back * 0.13 * ATTENUATION / PI;
}
