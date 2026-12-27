shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
// Leaf cards. The texture is a light detail map with alpha; the instance tint
// supplies the hue. Cards shade with a canopy-shaped normal so the crown reads
// as one lit mass, and thin out less in the distance.
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	// The whole crown sways, and each card flutters on its own.
	vec3 origin = MODEL_MATRIX[3].xyz;
	float phase = floor(origin.x * 0.2) * 1.7 + floor(origin.z * 0.2) * 2.3;
	float size = length(MODEL_MATRIX[1].xyz);
	vec3 w = vec3(sin(TIME * 0.8 + phase), 0.0, cos(TIME * 0.63 + phase * 1.3)) * (0.03 * size);
	float flutter = sin(TIME * 2.6 + wpos.x * 3.1 + wpos.y * 2.3 + wpos.z * 2.7) * 0.022 * size;
	w += vec3(flutter, flutter * 0.5, -flutter * 0.7);
	vec3 c0 = MODEL_MATRIX[0].xyz;
	vec3 c1 = MODEL_MATRIX[1].xyz;
	vec3 c2 = MODEL_MATRIX[2].xyz;
	VERTEX += vec3(dot(c0, w) / dot(c0, c0), dot(c1, w) / dot(c1, c1), dot(c2, w) / dot(c2, c2));
}

void fragment() {
	vec4 t = texture(leaf_tex, UV);
	float px = max(length(dFdx(UV)), length(dFdy(UV))) * 256.0;
	ALPHA = t.a * (1.0 + max(log2(max(px, 1.0)), 0.0) * 0.4);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALBEDO = t.rgb * COLOR.rgb;
	ROUGHNESS = 0.6;
	SPECULAR = 0.45;
	NORMAL = normalize((VIEW_MATRIX * vec4(wnrm, 0.0)).xyz);
}

void light() {
	float d = dot(NORMAL, LIGHT);
	float f = 0.1 * smoothstep(-0.4, 0.25, d) + 0.5 * smoothstep(-0.1, 0.15, d) + 0.4 * max(d, 0.0);
	// With the sun behind the crown, light bleeds through the leaves.
	float back = pow(clamp(dot(-VIEW, LIGHT), 0.0, 1.0), 3.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * (f + back * 0.5 * vec3(0.9, 1.0, 0.35)) * ATTENUATION / PI;
}
