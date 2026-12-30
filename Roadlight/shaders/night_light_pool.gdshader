shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
// Soft additive ground light pools under night street lamps / shopfronts.
// Drawn as one world-space MultiMesh (PlaneMesh), faded in with lamp_fac; fakes the wide
// warm spill/bounce of lamp and window light beyond the short-range OmniLight falloff.
uniform float strength = 0.0;
varying vec4 pool_col;
void vertex() {
	pool_col = COLOR;
}
void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	if (d >= 1.0) discard;
	float falloff = pow(clamp(1.0 - d, 0.0, 1.0), 2.3);
	falloff *= 0.80 + 0.20 * falloff;
	ALBEDO = pool_col.rgb * pool_col.a * strength * falloff;
	ALPHA = 1.0;
}
