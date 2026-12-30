shader_type canvas_item;
// 2D shallow-water fog thickness simulation (KANA / Ocarina-style fluid fog).
// Stores per-cell: R = fog thickness (normalized 0..1 -> max_height metres),
// G/B = flow velocity x/y (m/s). Fog is heavier than air, so it is treated as a
// thin shallow-water layer: advects with velocity, slides from thick to thin,
// piles up on convergence, relaxes to the weather base over ~tens of seconds,
// diffuses edges and gets pushed/thinned by moving actors/impulses.
uniform sampler2D state_prev : filter_nearest, repeat_disable;
uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D height_tex : filter_linear, repeat_disable;
uniform vec4 map_rect = vec4(-7950.0, -2912.5, 0.0000625, 0.0001);
uniform vec2 sim_origin = vec2(-64.0, -156.0);
uniform vec2 sim_size = vec2(132.0, 236.0);
uniform float grid_w = 192.0;
uniform float grid_h = 320.0;
uniform float reset_flag = 0.0;
uniform float dt = 0.0;
uniform float sim_time = 0.0;
uniform vec2 wind_vel = vec2(0.28, 0.12);
uniform float relax_tau = 16.0;
uniform float edge_diffusion = 3.0;
uniform float vel_smooth = 4.0;
uniform float gravity_gain = 5.0;
uniform float divergence_gain = 1.15;
uniform vec4 impulse_pos[12];
uniform vec4 impulse_vel[12];
uniform int impulse_count = 0;

float terrain_h(vec2 xz) {
	vec2 uv = (xz - map_rect.xy) * map_rect.zw;
	if (uv.x > 0.001 && uv.x < 0.999 && uv.y > 0.001 && uv.y < 0.999) {
		return texture(height_tex, uv).r;
	}
	return 0.0;
}

void fragment() {
	vec2 ts = vec2(1.0 / grid_w, 1.0 / grid_h);
	vec2 wp = sim_origin + UV * sim_size;
	// ---- weather base thickness ----
	float gh = terrain_h(wp);
	float low = 1.0 - smoothstep(2.0, 8.0, gh);
	float edge = smoothstep(0.0, 0.05, UV.x) * (1.0 - smoothstep(0.95, 1.0, UV.x))
		* smoothstep(0.0, 0.05, UV.y) * (1.0 - smoothstep(0.95, 1.0, UV.y));
	float wa = texture(cloud_noise, wp * 0.0062 + wind_vel * sim_time * 0.0014).r;
	float wb = texture(cloud_noise, wp * 0.0155 + vec2(0.37, 0.61) + wind_vel * sim_time * 0.0012).r;
	float wblob = smoothstep(0.34, 0.72, wa * 0.65 + wb * 0.35);
	// ground-hugging but volumetric banks: ~0.5-2.5m thick around the town, with patchy gaps
	float base_h = (0.11 + 0.50 * wblob) * mix(0.58, 1.0, low) * edge;
	if (reset_flag > 0.5) {
		COLOR = vec4(base_h, 0.0, 0.0, 1.0);
	} else {
		vec4 st = texture(state_prev, UV);
		float h = max(st.r, 0.0);
		vec2 v = st.gb;
		// sample clamped neighbor cells
		vec2 uvL = clamp(UV - vec2(ts.x, 0.0), ts * 0.5, 1.0 - ts * 0.5);
		vec2 uvR = clamp(UV + vec2(ts.x, 0.0), ts * 0.5, 1.0 - ts * 0.5);
		vec2 uvD = clamp(UV - vec2(0.0, ts.y), ts * 0.5, 1.0 - ts * 0.5);
		vec2 uvU = clamp(UV + vec2(0.0, ts.y), ts * 0.5, 1.0 - ts * 0.5);
		vec4 sL = texture(state_prev, uvL);
		vec4 sR = texture(state_prev, uvR);
		vec4 sD = texture(state_prev, uvD);
		vec4 sU = texture(state_prev, uvU);
		float hL = max(sL.r, 0.0), hR = max(sR.r, 0.0), hD = max(sD.r, 0.0), hU = max(sU.r, 0.0);
		vec2 vL = sL.gb, vR = sR.gb, vD = sD.gb, vU = sU.gb;
		vec2 cell = sim_size / vec2(grid_w, grid_h);
		vec2 inv_cell = 1.0 / cell;
		float ds2 = max((cell.x * cell.x + cell.y * cell.y) * 0.5, 0.001);
		// 1) semi-Lagrangian backtrace (follows velocity, self-advection of thickness)
		vec2 back_uv = clamp(UV - v * dt / sim_size, ts * 0.5, 1.0 - ts * 0.5);
		float h_adv = max(texture(state_prev, back_uv).r, 0.0);
		// 2) thickness gradient force: thick fog slides toward thin areas (shallow-water gravity)
		vec2 grad_h = vec2(hR - hL, hU - hD) * 0.5 * inv_cell;
		v -= gravity_gain * grad_h * dt;
		// 3) divergence / convergence: spreading thins fog, converging piles it up
		float div = (vR.x - vL.x) * 0.5 * inv_cell.x + (vU.y - vD.y) * 0.5 * inv_cell.y;
		float h_new = h_adv - dt * div * h_adv * divergence_gain;
		// 4) velocity diffusion (removes cell-to-cell sawtooth after impulses)
		vec2 lap_v = (vL + vR + vD + vU - 4.0 * v) / ds2;
		v += vel_smooth * dt * lap_v;
		// 5) wind drag + friction
		v += (wind_vel - v) * (1.0 - exp(-dt * 0.45));
		v *= exp(-dt * 1.1);
		// 6) thickness edge diffusion
		float lap_h = (hL + hR + hD + hU - 4.0 * h) / ds2;
		h_new += edge_diffusion * dt * lap_h;
		// 7) pile-up cap (limits steep ridges at convergence)
		float max_n = max(max(hL, hR), max(hD, hU));
		h_new = min(h_new, max(max_n * 1.38, base_h * 1.75));
		h_new = max(h_new, 0.0);
		// 8) relax back to weather base (holes refill slowly, ~relax_tau seconds)
		float relax = 1.0 - exp(-dt / max(relax_tau, 0.1));
		h_new = mix(h_new, base_h, relax);
		// 9) impulses: push velocity outward + thinning inside; convergence naturally builds a ring
		for (int i = 0; i < 12; i++) {
			if (i >= impulse_count) { break; }
			vec4 ip = impulse_pos[i];
			vec4 iv = impulse_vel[i];
			vec2 d = wp - ip.xy;
			float dist = length(d);
			if (dist < ip.z) {
				float fall = 1.0 - smoothstep(ip.z * 0.15, ip.z, dist);
				vec2 dir = dist > 0.001 ? d / dist : vec2(1.0, 0.0);
				float k = 1.0 - exp(-dt * 13.0);
				v += (dir * ip.w + iv.xy) * fall * k;
				h_new *= 1.0 - clamp(fall * iv.z * dt * 5.2, 0.0, 0.88);
			}
		}
		// boundary damping / edge fade
		float evel = smoothstep(0.0, 0.03, UV.x) * (1.0 - smoothstep(0.97, 1.0, UV.x))
			* smoothstep(0.0, 0.03, UV.y) * (1.0 - smoothstep(0.97, 1.0, UV.y));
		v *= evel;
		h_new *= mix(0.25, 1.0, evel);
		h_new = clamp(h_new, 0.0, 1.05);
		COLOR = vec4(h_new, v.x, v.y, 1.0);
	}
}
