shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
// Hand-painted deciduous leaf-spray cards. Learns from the grass cards: no outline,
// one unified green-gold foliage mass per tree, separated mainly by sunlight wrap,
// warm backlit translucency and selective glints instead of per-card colour patches.
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 leaf_tint : source_color = vec3(0.93, 0.97, 0.88);
uniform vec3 backlight_tint : source_color = vec3(0.86, 1.0, 0.68);
uniform float alpha_cut = 0.30;

uniform float tree_height = 6.4;
uniform float wind_strength = 1.0;
uniform float flutter = 1.0;

varying vec3 wpos;
varying float gust;
varying float lightness;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float phase = origin.x * 0.37 + origin.z * 0.53;
	float h = clamp(VERTEX.y / max(tree_height, 0.1), 0.0, 1.0);
	float bend = pow(h, 1.55) * wind_strength;
	// Static crown pose (no TIME wind): keeps foliage shadows perfectly stable.
	gust = 0.82;
	float wave = 0.5 + 0.5 * sin(phase + h * 1.6);
	vec3 wdir = normalize(vec3(0.72, 0.0, -0.62));
	vec3 disp = wdir * (0.015 + 0.054 * wave) * bend * gust;
	disp += vec3(wdir.z, 0.0, -wdir.x) * sin(phase * 1.4 + h * 4.0) * 0.006 * bend;
	float tip = 1.0 - clamp(UV.y, 0.0, 1.0);
	float fl = sin(phase * 2.1 + VERTEX.x * 6.3 + VERTEX.z * 5.1 + VERTEX.y * 3.7);
	disp += vec3(0.55, 0.18, -0.4) * fl * (0.016 * flutter) * (0.30 + 0.70 * tip) * wind_strength;
	VERTEX += disp;
}

void fragment() {
	vec4 tx = texture(leaf_tex, UV);
	float px = max(length(dFdx(UV)), length(dFdy(UV))) * 1536.0;
	float ta = tx.a * (1.0 + max(log2(max(px, 1.0)), 0.0) * 0.10);
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	ALPHA = min(1.0, ta);
	lightness = smoothstep(0.11,0.48,tx.g);
	// Ultramarine in the shade, warm leaf edges in direct light.
	vec3 paint = tx.rgb * leaf_tint * COLOR.rgb;
	ALBEDO = paint * vec3(0.62,0.88,1.21) + vec3(0.003,0.018,0.034);
	ROUGHNESS = 0.88;
	SPECULAR = 0.12;
}

void light() {
	float d = dot(normalize(NORMAL),LIGHT) + (lightness-0.5)*0.24;
	float pool = smoothstep(-0.22,0.16,d);
	float edge = smoothstep(0.53,0.78,d);
	float through = pow(max(dot(-VIEW,LIGHT),0.0),3.0);
	vec3 light_paint = vec3(0.18,0.22,0.25) + vec3(0.85,0.42,0.17)*pool
		+ vec3(0.72,0.28,0.06)*edge + backlight_tint*vec3(1.55,0.77,0.2)*through*(0.36+lightness);
	DIFFUSE_LIGHT += light_paint*LIGHT_COLOR*ATTENUATION/PI;
}
