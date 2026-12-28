shader_type canvas_item;
render_mode unshaded;
// Screen-space Tyndall / crepuscular rays for Roadlight.
// Radial bright-pass scattering from the sun's screen position: buildings, awnings,
// lamp posts and trees occlude the bright sky/sun, carving warm shafts of dusty air.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform vec2 sun_uv = vec2(0.5, 0.25);
uniform float sun_strength = 0.0;
uniform float aspect = 1.7777;
uniform vec3 ray_color : source_color = vec3(1.0, 0.84, 0.62);
uniform float threshold = 0.72;
uniform float intensity = 0.54;
uniform float time = 0.0;

float gr_hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec3 base = texture(screen_tex, SCREEN_UV).rgb;
	vec3 rays = vec3(0.0);
	if (sun_strength > 0.001) {
		vec2 delta = sun_uv - SCREEN_UV;
		const int STEPS = 28;
		vec2 stepv = delta * 0.88 / float(STEPS);
		// static per-pixel dither removes radial banding without per-frame shimmer
		float jitter = gr_hash12(FRAGCOORD.xy + vec2(7.31, 3.17));
		vec2 uv = SCREEN_UV + stepv * jitter;
		vec3 acc = vec3(0.0);
		float w = 1.0;
		for (int i = 0; i < STEPS; i++) {
			uv += stepv;
			if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
				w *= 0.92;
			} else {
				vec3 s = texture(screen_tex, uv).rgb;
				float lum = max(s.r, max(s.g, s.b));
				float m = smoothstep(threshold, threshold + 0.32, lum);
				acc += s * m * w;
			}
			w *= 0.965;
		}
		rays = acc / float(STEPS) * sun_strength * intensity * ray_color;
		// faint drifting dust modulation so shafts feel alive, not a static overlay
		float ang = atan(delta.y * aspect, delta.x * aspect);
		float dust = 0.86 + 0.14 * sin(ang * 7.0 + time * 0.23) * sin(ang * 19.0 - time * 0.17);
		rays *= dust;
	}
	COLOR = vec4(base + rays, 1.0);
}
