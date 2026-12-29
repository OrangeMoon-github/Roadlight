shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Hand-painted deciduous street-tree bark (birch / aspen / linden / rowan) with tiling
// normal maps, broad brush variation, damp/moss darkening at the root collar.
uniform sampler2D bark_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bark_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 bark_tint : source_color = vec3(1.0, 0.99, 0.96);
uniform float tree_height = 6.4;
uniform float wind_strength = 1.0;
uniform float normal_scale = 1.35;
uniform float bark_roughness = 0.84;
uniform float base_moss = 0.45;

varying float local_y;
varying vec3 wpos;

void vertex() {
	local_y = VERTEX.y;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float phase = origin.x * 0.37 + origin.z * 0.53;
	float h = clamp(VERTEX.y / max(tree_height, 0.1), 0.0, 1.0);
	float bend = pow(h, 1.55) * wind_strength;
	float gust = 0.82;
	float wave = 0.5 + 0.5 * sin(phase + h * 1.6);
	vec3 wdir = normalize(vec3(0.72, 0.0, -0.62));
	VERTEX += wdir * (0.015 + 0.054 * wave) * bend * gust;
	VERTEX += vec3(wdir.z, 0.0, -wdir.x) * sin(phase * 1.4 + h * 4.0) * 0.006 * bend;
}

void fragment() {
	vec2 uv = UV * vec2(1.0, 0.62);
	vec3 tex = texture(bark_tex, uv).rgb;
	// A second, wider stroke interrupts the long linear bark grooves.
	vec3 body = texture(bark_tex, uv * vec2(1.0,1.7) + vec2(0.37,0.19), 3.0).rgb;
	vec3 c = mix(tex, body, 0.46) * bark_tint * COLOR.rgb;
	// broad hand-painted tonal movement so long trunks never look like a repeating flat tile
	float broad = sin(wpos.x * 1.25 + wpos.z * 0.85 + local_y * 1.65) * 0.5 + 0.5;
	float fine = sin(wpos.z * 3.7 - local_y * 2.4 + wpos.x * 1.9) * 0.5 + 0.5;
	c *= 0.90 + 0.12 * broad + 0.045 * fine;
	// textured cavity accent: darker grooves, slightly brighter raised ridge flecks
	float lum = dot(tex, vec3(0.30, 0.55, 0.15));
	c *= mix(0.95, 1.04, smoothstep(0.18, 0.82, lum));
	// damp + moss/lichen tint creeping up from the root collar
	float damp = 1.0 - smoothstep(0.04, 0.85, local_y);
	c = mix(c, c * vec3(0.78, 0.83, 0.68) + vec3(0.018, 0.022, 0.010), clamp(damp * base_moss, 0.0, 0.58));
	float patina = smoothstep(0.4,0.56,damp + 0.19*broad + 0.35*lum);
	c = mix(c, vec3(0.105,0.162,0.057)*(0.72+lum), patina*base_moss);
	ALBEDO = mix(c*vec3(0.60,0.71,0.84)+vec3(0.012,0.018,0.032),c,0.41*fine);
	ROUGHNESS = clamp(bark_roughness + damp * 0.07, 0.0, 1.0);
	METALLIC = 0.0;
	SPECULAR = 0.28;
	NORMAL_MAP = texture(bark_nor, uv).rgb;
	NORMAL_MAP_DEPTH = normal_scale;
}
