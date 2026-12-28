shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Inner wick / filament bulb inside each street-lamp glass lantern.
// Vertex COLOR.a is the glowing mask (1 = bulb/wick, 0 = dark metal stem/cup).
uniform float glow = 0.0;
uniform vec3 on_color : source_color = vec3(1.0, 0.76, 0.42);

void fragment() {
	float mask = COLOR.a;
	vec3 base = COLOR.rgb;
	ALBEDO = base;
	ROUGHNESS = mix(0.56, 0.26, mask * glow);
	METALLIC = mix(0.34, 0.06, mask);
	SPECULAR = 0.42;
	EMISSION = on_color * glow * mask * (3.0 + 1.8 * glow);
}
