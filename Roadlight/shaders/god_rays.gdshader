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
// Cloud-gap shafts: sample the same sky cloud weather field at the cloud layer along each
// radial sample's view ray. Gaps around the sun become bright sources that the radial
// accumulation stretches into warm crepuscular beams; thick clouds suppress the shafts.
uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;
uniform vec4 cloud_shadow = vec4(0.000052, 0.40, 2250.0, 0.72);
uniform vec2 cloud_wind = vec2(11.0, -7.0);
uniform float cloud_time = 0.0;
uniform vec3 cam_pos = vec3(0.0);
uniform vec3 cam_right = vec3(1.0, 0.0, 0.0);
uniform vec3 cam_up = vec3(0.0, 1.0, 0.0);
uniform vec3 cam_fwd = vec3(0.0, 0.0, -1.0);
uniform float tan_half = 0.4142;
uniform float cloud_gap = 0.0;
uniform vec3 gap_color : source_color = vec3(1.0, 0.86, 0.62);
uniform float gap_intensity = 0.62;

float gr_hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float cloud_cover_at_q(vec2 q) {
	float shape = textureLod(cloud_noise, q, 2.0).r * 0.72 + textureLod(cloud_noise, q * 3.7 + vec2(0.31, 0.77), 3.5).r * 0.56 - 0.12;
	return clamp((shape - (1.0 - cloud_shadow.y)) * 5.6, 0.0, 1.0);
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
		float gap_acc = 0.0;
		float w = 1.0;
		float last_gap = 1.0;
		float last_src = 0.0;
		for (int i = 0; i < STEPS; i++) {
			uv += stepv;
			if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
				w *= 0.92;
			} else {
				vec3 s = texture(screen_tex, uv).rgb;
				float lum = max(s.r, max(s.g, s.b));
				float m = smoothstep(threshold, threshold + 0.32, lum);
				if (cloud_gap > 0.001) {
					// Sample cloud gaps every 4th radial step; bright sources come from open
					// gaps bordering clouds, so clear sky produces no flat glow while cloud
					// edges cast distinct radial shafts.
					if ((i & 3) == 0) {
						vec2 ndc = vec2(uv.x * 2.0 - 1.0, 1.0 - uv.y * 2.0);
						vec3 rv = normalize(vec3(ndc.x * tan_half * aspect, ndc.y * tan_half, -1.0));
						vec3 rd = normalize(cam_right * rv.x + cam_up * rv.y + cam_fwd * rv.z);
						if (rd.y > 0.015) {
							float tc = (cloud_shadow.z - cam_pos.y) / max(rd.y, 0.04);
							vec2 q = (cam_pos.xz + rd.xz * tc + cloud_wind * cloud_time) * cloud_shadow.x;
							float c0 = cloud_cover_at_q(q);
							float cn = cloud_cover_at_q(q + vec2(0.038, 0.024));
							last_gap = clamp(1.0 - c0 * 0.92, 0.0, 1.0);
							float edge = smoothstep(0.12, 0.55, cn) * smoothstep(0.35, 0.85, last_gap);
							vec2 gd = (uv - sun_uv) * vec2(aspect, 1.0);
							float sun_prox = pow(max(0.0, 1.0 - clamp(length(gd) * 1.15, 0.0, 1.0)), 2.0);
							last_src = edge * (0.25 + 0.75 * sun_prox);
						} else {
							last_gap = 1.0;
							last_src = 0.0;
						}
					}
					m *= mix(0.62, 1.12, last_gap);
					gap_acc += last_src * w;
				}
				acc += s * m * w;
			}
			w *= 0.965;
		}
		rays = acc / float(STEPS) * sun_strength * intensity * ray_color;
		if (cloud_gap > 0.001) {
			rays += gap_color * (gap_acc / float(STEPS)) * sun_strength * cloud_gap * gap_intensity;
		}
		// faint drifting dust modulation so shafts feel alive, not a static overlay
		float ang = atan(delta.y * aspect, delta.x * aspect);
		float dust = 0.86 + 0.14 * sin(ang * 7.0 + time * 0.23) * sin(ang * 19.0 - time * 0.17);
		rays *= dust;
	}
	COLOR = vec4(base + rays, 1.0);
}
