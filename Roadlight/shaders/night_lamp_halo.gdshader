shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
// Soft camera-facing additive halo around night lamps (one MultiMesh for all street/prop lamps).
// Gives the warm misty bloom around lanterns like the reference night painting without a heavy
// volumetric pass or per-lamp sprites.
uniform float strength = 0.0;
varying vec4 halo_col;
void vertex() {
	halo_col = COLOR;
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec3 to_cam = normalize(CAMERA_POSITION_WORLD - centre);
	// push slightly toward the camera so the lamp fixture itself never slices the halo
	centre += to_cam * 0.34;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0] * sx,
		INV_VIEW_MATRIX[1] * sy,
		INV_VIEW_MATRIX[2],
		vec4(centre, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float d = length(q);
	if (d >= 1.0) discard;
	float a = pow(clamp(1.0 - d, 0.0, 1.0), 2.8);
	float core = exp(-d * d * 20.0) * 0.18;
	ALBEDO = halo_col.rgb * halo_col.a * strength * (a + core);
	ALPHA = 1.0;
}
