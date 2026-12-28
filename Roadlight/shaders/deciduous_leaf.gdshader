shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, blend_mix, diffuse_burley, specular_schlick_ggx;
// Hand-painted deciduous leaf-spray cards. Learns from the grass cards: no outline,
// one unified green-gold foliage mass per tree, separated mainly by sunlight wrap,
// warm backlit translucency and selective glints instead of per-card colour patches.
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 leaf_tint : source_color = vec3(0.93, 0.97, 0.88);
uniform vec3 backlight_tint : source_color = vec3(0.86, 1.0, 0.68);
uniform float alpha_cut = 0.30;
uniform float leaf_opacity : hint_range(0.30, 1.0) = 0.86;
uniform float tree_height = 6.4;
uniform float wind_strength = 1.0;
uniform float flutter = 1.0;

varying vec3 wpos;
varying float gust;

float lh_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float phase = origin.x * 0.37 + origin.z * 0.53;
	float h = clamp(VERTEX.y / max(tree_height, 0.1), 0.0, 1.0);
	float bend = pow(h, 1.55) * wind_strength;
	gust = 0.72 + 0.28 * sin(TIME * 0.24 + phase * 0.6);
	float wave = 0.5 + 0.5 * sin(TIME * 0.74 + phase + h * 1.6);
	vec3 wdir = normalize(vec3(0.72, 0.0, -0.62));
	vec3 disp = wdir * (0.015 + 0.054 * wave) * bend * gust;
	disp += vec3(wdir.z, 0.0, -wdir.x) * sin(TIME * 1.15 + phase * 1.4 + h * 4.0) * 0.006 * bend;
	float tip = 1.0 - clamp(UV.y, 0.0, 1.0);
	float fl = sin(TIME * (2.1 + flutter * 0.7) + phase * 2.1 + VERTEX.x * 6.3 + VERTEX.z * 5.1 + VERTEX.y * 3.7);
	disp += vec3(0.55, 0.18, -0.4) * fl * (0.016 * flutter) * (0.30 + 0.70 * tip) * wind_strength;
	VERTEX += disp;
}

void fragment() {
	vec4 tx = texture(leaf_tex, UV);
	float px = max(length(dFdx(UV)), length(dFdy(UV))) * 1536.0;
	float ta = tx.a * (1.0 + max(log2(max(px, 1.0)), 0.0) * 0.10);
	// Slightly transparent leaf cards (depth pre-pass keeps leaf-on-leaf overlap clean).
	// Threshold is divided by opacity so the alpha-cut silhouette stays unchanged.
	float op = clamp(leaf_opacity, 0.05, 1.0);
	ALPHA_SCISSOR_THRESHOLD = alpha_cut / op;
	ALPHA = clamp(ta * op, 0.0, 1.0);
	// No painted/baked shadows or gradients: leaf albedo is flat painted colour only,
	// all shading comes from real sun/sky lighting, shadows and SSAO.
	vec3 c = tx.rgb * leaf_tint * COLOR.rgb;
	ALBEDO = c;
	ROUGHNESS = 0.58;
	METALLIC = 0.0;
	SPECULAR = 0.36;
}

void light() {
	vec3 n = normalize(NORMAL);
	float d = dot(n, LIGHT);
	float band = smoothstep(-0.45, 0.35, d);
	float f = 0.34 + 0.36 * band;
	float tip = 1.0 - clamp(UV.y, 0.0, 1.0);
	float sun = ATTENUATION;
	// unified diffuse canopy mass (no baked card/tip darkening)
	DIFFUSE_LIGHT += LIGHT_COLOR * f * sun / PI;
	// warm backlight bleeding through thin leaves
	float back = pow(clamp(dot(-VIEW, LIGHT), 0.0, 1.0), 1.35);
	DIFFUSE_LIGHT += LIGHT_COLOR * backlight_tint * (back * 0.26 + 0.045) * smoothstep(0.32, 0.95, tip) * sun * 0.42 / PI;
	// selective sun glints separate leaf layers instead of colour tiers
	vec3 hv = normalize(LIGHT + VIEW);
	float nh = max(dot(n, hv), 0.0);
	float facing = smoothstep(0.05, 0.62, d);
	float sel = smoothstep(0.46, 0.92, lh_hash(wpos.xz * 0.7 + vec2(4.7, 9.1)));
	float soft = pow(nh, 6.0) * 0.030;
	float crisp = pow(nh, 28.0) * (0.10 + 0.90 * sel) * smoothstep(0.38, 0.92, tip) * 0.30;
	SPECULAR_LIGHT += LIGHT_COLOR * sun * (soft + facing * crisp) * vec3(1.04, 1.02, 0.82) * 0.46;
}
