shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Cold-climate fir/spruce bark for the 3D Lakeside conifers (trunk, roots, limbs, twigs, cones).
// Gentle wind sway grows with height; vertex colour lets cones carry a warm brown tone.
uniform sampler2D bark_diff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bark_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 bark_tint : source_color = vec3(0.84, 0.78, 0.73);
uniform float tree_height = 5.6;
uniform float wind_strength = 1.0;
uniform float bark_normal_scale = 0.85;

void vertex() {
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float phase = origin.x * 0.37 + origin.z * 0.53;
	float h = clamp(VERTEX.y / max(tree_height, 0.1), 0.0, 1.0);
	float bend = pow(h, 1.55) * wind_strength;
	float gust = 0.72 + 0.28 * sin(TIME * 0.24 + phase * 0.6);
	float wave = 0.5 + 0.5 * sin(TIME * 0.78 + phase + h * 1.7);
	vec3 wdir = normalize(vec3(0.72, 0.0, -0.62));
	VERTEX += wdir * (0.014 + 0.050 * wave) * bend * gust;
	VERTEX += vec3(wdir.z, 0.0, -wdir.x) * sin(TIME * 1.15 + phase * 1.4 + h * 4.0) * 0.006 * bend;
}

void fragment() {
	vec3 t = texture(bark_diff, UV).rgb;
	vec3 c = t * bark_tint * COLOR.rgb;
	ALBEDO = c;
	ROUGHNESS = 0.90;
	METALLIC = 0.0;
	SPECULAR = 0.20;
	vec3 nm = texture(bark_nor, UV).rgb * 2.0 - 1.0;
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = bark_normal_scale;
}
