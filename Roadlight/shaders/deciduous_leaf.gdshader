shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_disabled;
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 leaf_tint : source_color = vec3(0.93, 0.97, 0.88);
uniform vec3 backlight_tint : source_color = vec3(0.86, 1.0, 0.68);
uniform float alpha_cut = 0.30;
uniform float tree_height = 6.4;
uniform float wind_strength = 1.0;
uniform float flutter = 1.0;

varying vec3 crown_normal;
varying float tip;

void vertex() {
	crown_normal = MODELVIEW_NORMAL_MATRIX * NORMAL;
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float phase = origin.x * 0.37 + origin.z * 0.53;
	float h = clamp(VERTEX.y / max(tree_height, 0.1), 0.0, 1.0);
	float bend = pow(h, 1.55) * wind_strength;
	float gust = 0.72 + 0.28 * sin(TIME * 0.24 + phase * 0.6);
	float wave = 0.5 + 0.5 * sin(TIME * 0.74 + phase + h * 1.6);
	vec3 wdir = normalize(vec3(0.72, 0.0, -0.62));
	vec3 disp = wdir * (0.015 + 0.054 * wave) * bend * gust;
	disp += vec3(wdir.z, 0.0, -wdir.x) * sin(TIME * 1.15 + phase * 1.4 + h * 4.0) * 0.006 * bend;
	tip = 1.0 - fract(UV.y * 3.0);
	float fl = sin(TIME * (2.1 + flutter * 0.7) + phase * 2.1 + VERTEX.x * 6.3 + VERTEX.z * 5.1 + VERTEX.y * 3.7);
	disp += vec3(0.55, 0.18, -0.4) * fl * (0.016 * flutter) * (0.30 + 0.70 * tip) * wind_strength;
	VERTEX += disp;
}

void fragment() {
	vec4 texel = texture(leaf_tex, UV);
	if (texel.a < alpha_cut) discard;
	// Both sides inherit the branch's rounded normals, including in backlight.
	NORMAL = normalize(crown_normal);
	ALBEDO = texel.rgb * leaf_tint * COLOR.rgb * mix(vec3(0.76,0.89,1.09),vec3(1.04,1.02,0.96),tip);
	ROUGHNESS = 0.93;
}

void light() {
	float d = dot(normalize(crown_normal), LIGHT);
	float wrap = smoothstep(-0.36,0.15,d);
	float glaze = smoothstep(0.46,0.74,d);
	vec3 value = mix(vec3(0.13,0.21,0.29),vec3(0.55,0.61,0.51),wrap);
	value += glaze * vec3(0.26,0.23,0.15);
	float through = max(dot(-VIEW,LIGHT),0.0);
	value += backlight_tint * through * through * (0.09+0.34*tip);
	DIFFUSE_LIGHT += value * LIGHT_COLOR * ATTENUATION / PI;
}
