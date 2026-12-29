shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
// Distant flat billboard LOD for our deciduous trees (rendered from the current 3D tree meshes
// into an albedo/alpha atlas). A view-space spherical normal is reconstructed across the
// billboard so the far tree receives the same soft canopy lighting / backlight as the 3D trees.
uniform sampler2D lod_tex : source_color, filter_linear_mipmap, repeat_disable;
varying vec3 wpos;
varying vec3 wcenter;
varying float wscale;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wcenter = (MODEL_MATRIX * vec4(0.0, 4.0, 0.0, 1.0)).xyz;
	wscale = length(MODEL_MATRIX[0].xyz);
}

void fragment() {
	vec4 tx = texture(lod_tex, UV);
	ALPHA = tx.a;
	ALPHA_SCISSOR_THRESHOLD = 0.28;
	ALBEDO = tx.rgb;
	ROUGHNESS = 0.88;
	METALLIC = 0.0;
	SPECULAR = 0.16;
	// camera-space spherical normal field over the tree silhouette (consistent on both crossed planes)
	vec3 cam_right = normalize((INV_VIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
	vec3 cam_up = normalize((INV_VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec3 d = wpos - wcenter;
	float rad = max(2.35 * wscale, 0.3);
	float sx = clamp(dot(d, cam_right) / rad, -1.35, 1.35);
	float sy = clamp(dot(d, cam_up) / rad, -1.35, 1.35);
	float nz = sqrt(max(0.08, 1.18 - 0.62 * sx * sx - 0.48 * sy * sy));
	NORMAL = normalize(vec3(sx * 0.82, sy * 0.58 + 0.30, nz * 0.72));
}

void light() {
	vec3 n = normalize(NORMAL);
	float d = dot(n, LIGHT);
	float band = smoothstep(-0.45, 0.35, d);
	float f = 0.24 + 0.39 * band + 0.18 * smoothstep(0.46,0.74,d);
	float sun = ATTENUATION;
	DIFFUSE_LIGHT += LIGHT_COLOR * f * sun / PI;
	float back = pow(clamp(dot(-VIEW, LIGHT), 0.0, 1.0), 1.35);
	DIFFUSE_LIGHT += LIGHT_COLOR * vec3(0.86, 1.0, 0.72) * (back * 0.24 + 0.05) * sun * 0.34 / PI;
	vec3 hv = normalize(LIGHT + VIEW);
	float nh = max(dot(n, hv), 0.0);
	SPECULAR_LIGHT += LIGHT_COLOR * sun * pow(nh, 12.0) * 0.04 * vec3(1.04, 1.02, 0.82);
}
