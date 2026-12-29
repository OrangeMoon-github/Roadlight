shader_type canvas_item;
render_mode unshaded;
// Animated film-grain overlay for Roadlight (applied to the 3D scene below the HUD layer).
uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform float strength : hint_range(0.0, 1.0) = 0.5;
uniform float grain_px = 1.55;
uniform float fps = 24.0;
uniform float chroma = 0.30;
uniform float vignette = 0.10;

float fg_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec3 col = texture(screen_tex, SCREEN_UV).rgb;
	if (strength > 0.001) {
		float t = floor(TIME * fps);
		vec2 cell = floor(FRAGCOORD.xy / grain_px) + vec2(13.0, 7.0);
		float n0 = fg_hash(cell + vec2(t * 13.7, t * 7.3));
		float n1 = fg_hash(cell * 1.71 + vec2(t * 2.3, t * 11.1) + 3.3);
		float na = fg_hash(cell * 1.13 + vec2(t * 3.1, t * 17.9) + 9.2);
		float nb = fg_hash(cell * 1.31 + vec2(t * 23.3, t * 5.7) + 4.7);
		// triangular-ish distribution for natural clumped grain
		float mono = (n0 + n1) - 1.0;
		vec3 chroma_n = vec3(na, n0, nb) - 0.5;
		float lum = dot(col, vec3(0.299, 0.587, 0.114));
		// strongest in shadows/midtones, slightly restrained in bright highlights
		float w = clamp(1.0 - 0.60 * smoothstep(0.55, 1.0, lum), 0.25, 1.0);
		col += (vec3(mono) + chroma_n * chroma) * strength * 0.095 * w;
		vec2 q = SCREEN_UV - 0.5;
		col *= 1.0 - vignette * strength * smoothstep(0.15, 0.75, dot(q, q) * 1.75);
	}
	COLOR = vec4(col, 1.0);
}
