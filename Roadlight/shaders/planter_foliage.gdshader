shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
// Hand-painted shrub / grass / flower sprigs for planters and bushes.
uniform sampler2D foliage_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float alpha_cut = 0.38;
uniform float plant_height = 1.35;
uniform float wind_strength = 1.0;

void vertex() {
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float phase = origin.x * 0.61 + origin.z * 0.43;
	float h = clamp(VERTEX.y / max(plant_height, 0.15), 0.0, 1.2);
	float w = pow(h, 1.35) * wind_strength;
	float wave = 0.55 + 0.45 * sin(TIME * 1.05 + phase + h * 1.8);
	vec3 wdir = normalize(vec3(0.72, 0.0, -0.62));
	VERTEX += wdir * 0.030 * wave * w;
	VERTEX += vec3(wdir.z, 0.0, -wdir.x) * sin(TIME * 2.2 + phase * 1.7 + VERTEX.x * 6.0 + VERTEX.z * 5.0) * 0.012 * w;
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
	ALBEDO = c;
	ROUGHNESS = 0.78;
	METALLIC = 0.0;
	SPECULAR = 0.22;
}

void light() {
	vec3 n = normalize(NORMAL);
	float d = dot(n, LIGHT);
	float wrap = 0.34 + 0.66 * smoothstep(-0.42, 0.58, d);
	DIFFUSE_LIGHT += LIGHT_COLOR * wrap * ATTENUATION / PI;
	float back = pow(clamp(dot(-VIEW, LIGHT), 0.0, 1.0), 2.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * vec3(0.88, 0.96, 0.78) * back * 0.12 * ATTENUATION / PI;
}
