shader_type canvas_item;
render_mode unshaded;
// 色调分离 (posterization / tone separation) post-process:
// quantizes continuous luminance into 5 discrete tone bands with crisp anti-aliased edges,
// then colour-separates each band (cool teal-blue shadows, warm golden mids, ivory highlights)
// while flattening chroma slightly for a clean hand-painted illustration look.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform float strength = 0.60;
uniform float band_count = 6.0;
uniform float edge_softness = 0.115;
uniform float chroma_steps = 8.0;
uniform float chroma_mix = 0.16;
uniform vec3 shadow_tint = vec3(-0.020, 0.010, 0.050);
uniform vec3 lowmid_tint = vec3(-0.006, 0.012, 0.022);
uniform vec3 mid_tint = vec3(0.018, 0.010, -0.012);
uniform vec3 high_tint = vec3(0.024, 0.016, -0.006);
uniform vec3 spec_tint = vec3(0.022, 0.016, 0.004);

float luma(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float L = clamp(luma(c), 0.0, 1.0);
	float N = max(band_count, 2.0);
	float x = L * (N - 1.0);
	float i = floor(x);
	float f = fract(x);
	float q = i + smoothstep(0.5 - edge_softness, 0.5 + edge_softness, f);
	float Lq = clamp(q / (N - 1.0), 0.0, 1.0);
	float band = clamp(q, 0.0, N - 1.0);
	// keep hue but flatten chroma into discrete steps (painted colour blocks)
	vec3 chroma = c - L;
	float cs = length(chroma);
	float csq = floor(cs * chroma_steps + 0.5) / chroma_steps;
	float cs_mix = mix(cs, csq, clamp(chroma_mix, 0.0, 1.0));
	chroma *= cs > 1e-4 ? (cs_mix / cs) : 1.0;
	// discrete colour-separated tone layers (5 bands)
	float sat = 1.06;
	vec3 tint = mid_tint;
	if (band < 0.5) { sat = 0.88; tint = shadow_tint; }
	else if (band < 1.5) { sat = 0.94; tint = lowmid_tint; }
	else if (band < 2.5) { sat = 1.06; tint = mid_tint; }
	else if (band < 3.5) { sat = 1.10; tint = high_tint; }
	else { sat = 0.92; tint = spec_tint; }
	vec3 sep = Lq + chroma * sat + tint;
	sep = clamp(sep, 0.0, 1.0);
	COLOR = vec4(mix(c, sep, clamp(strength, 0.0, 1.0)), 1.0);
}
