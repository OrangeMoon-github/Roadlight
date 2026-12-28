shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Soft painted contact-occlusion skirt around building footprints.
// UV.x = 0 at the wall base, 1 at the outer fade edge; UV.y runs along the wall.
uniform vec3 tint : source_color = vec3(0.038, 0.040, 0.062);
uniform float strength = 0.88;
uniform float softness = 1.35;

void fragment() {
	float edge = clamp(UV.x, 0.0, 1.0);
	float a = smoothstep(1.0, 0.0, edge);
	a = pow(a, softness);
	// subtle hand-painted brush unevenness so the skirt does not look like a hard decal
	float brush = 0.90 + 0.10 * sin(UV.y * 9.0 + sin(UV.y * 3.7) * 1.3);
	ALBEDO = tint;
	ALPHA = clamp(a * strength * brush, 0.0, 1.0);
}
