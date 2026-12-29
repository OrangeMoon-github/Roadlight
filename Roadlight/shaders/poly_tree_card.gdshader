shader_type spatial;
// Poly Haven tree billboard (Y-billboard quad), cold late-winter / early-spring grade.
// Sprites are rendered offline from full-resolution Poly Haven CC0 conifers; the in-game
// posterize/colour filter stylises them while the shader keeps a cool, muted palette,
// gentle winter wind sway and a soft wrap/backlit light response.
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
uniform sampler2D tree_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 cold_tint : source_color = vec3(0.90, 0.99, 0.97);
uniform float sprite_brightness = 1.0;
uniform float alpha_cut = 0.34;
uniform vec3 snow_tint : source_color = vec3(0.86, 0.92, 0.96);
uniform float frost_amount = 0.08;
varying float phase;
varying vec3 canopy_axis;

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * .1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
void vertex() {
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	vec3 right = normalize((INV_VIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
	right.y = 0.0;
	right = normalize(right);
	vec3 up = vec3(0.0, 1.0, 0.0);
	vec3 fwd = normalize(cross(right, up));
	phase = hash21(origin.xz + vec2(3.1, 7.7));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right, 0.0), vec4(up, 0.0), vec4(fwd, 0.0), vec4(origin, 1.0));
	VERTEX = vec3(VERTEX.x * sx, VERTEX.y * sy, 0.0);
	// gentle cold-wind sway, strongest at the crown
	float hv = clamp(UV.y, 0.0, 1.0);
	vec2 wdir = vec2(0.844, -0.537);
	float wave = sin(dot(origin.xz, wdir) * 0.060 - TIME * 0.85 + phase * 2.1) * 0.5 + 0.5;
	float bend = (0.010 + wave * 0.026) * hv * hv * hv;
	vec3 wd3 = normalize(vec3(wdir.x, 0.0, wdir.y));
	vec3 off = wd3 * bend * sy;
	VERTEX += vec3(dot(off, right), dot(off, up), dot(off, fwd));
	// soft rounded canopy normal, computed directly in view space for the custom light()
	canopy_axis = (VIEW_MATRIX * vec4(fwd*0.82 + up*(0.31+0.52*hv) + right*(UV.x-0.5)*2.5,0.0)).xyz;
	NORMAL = normalize(canopy_axis);
}
void fragment() {
	vec4 tx = texture(tree_tex, vec2(UV.x, 1.0 - UV.y));
	ALPHA = tx.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut * mix(1.0,0.56,smoothstep(12.0,85.0,-VERTEX.z));
	vec3 c = tx.rgb;
	// cold late-winter/early-spring palette: muted desaturated conifer green + cool blue shadows
	float lum = dot(c, vec3(0.2126, 0.7152, 0.0722));
	float light_wash = smoothstep(0.065, 0.17, lum);
	c = mix(vec3(lum), c, 0.90) * (0.89 + 0.19 * light_wash);
	c *= cold_tint;
	// blue-cooler lower crown, slightly warmer/lighter sunlit upper crown
	c *= mix(vec3(0.76, 0.90, 1.05), vec3(1.24, 1.12, 0.93), smoothstep(0.07, 0.92, UV.y + 0.13 * phase));
	// faint early-spring frost/rim light on outer needles
	float edge = smoothstep(0.08, 0.42, tx.a) * (1.0 - smoothstep(0.42, 0.85, tx.a));
	c = mix(c, snow_tint * (0.55 + 0.45 * lum), edge * frost_amount * 0.36);
	c *= sprite_brightness;
	c *= COLOR.rgb;
	ALBEDO = c;
	ROUGHNESS = 0.88;
	SPECULAR = 0.22;
	METALLIC = 0.0;
}
void light() {
	vec3 n = normalize(canopy_axis);
	float d = dot(n, LIGHT);
	float wrap = 0.24 + 0.51 * smoothstep(-0.32, 0.18, d) + 0.22 * smoothstep(0.49, 0.80, d);
	DIFFUSE_LIGHT += LIGHT_COLOR * wrap * ATTENUATION / PI;
	// faint cool-rim / backscatter through the needles
	float back = pow(clamp(dot(-VIEW, LIGHT), 0.0, 1.0), 2.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * vec3(0.82, 0.92, 0.80) * back * 0.12 * UV.y * ATTENUATION / PI;
}
