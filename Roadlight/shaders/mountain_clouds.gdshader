shader_type spatial;
// Mountain cumulus deck: the sky volumetric-cloud model (baked Perlin-Worley shape +
// Worley detail, coverage remap, height gradient, Beer-Powder self-shadow, HG scattering)
// applied to a localized cumulus layer floating around the mountain ranges & valleys.
// Rendered on a screen overlay quad with manual depth occlusion so clouds sit in front of
// or behind ridges / buildings and tower above silhouettes against the sky.
render_mode unshaded, blend_mix, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D fog_mask : filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;
uniform sampler3D cloud_volume : repeat_enable, filter_linear;
uniform sampler3D cloud_detail : repeat_enable, filter_linear;
uniform vec3 cloud_tint : source_color = vec3(1.0);
uniform vec3 cloud_shade : source_color = vec3(0.58, 0.72, 0.90);
uniform vec3 sun_tint : source_color = vec3(1.0, 0.95, 0.86);
uniform vec3 horizon_tint : source_color = vec3(0.86, 0.91, 0.96);
uniform vec3 sun_dir = vec3(0.45, 0.62, 0.35);
uniform float sun_power = 0.8;
uniform float coverage = 0.55;
uniform float cloud_time = 0.0;
uniform vec2 cloud_wind = vec2(11.0, -7.0);
uniform float strength = 1.0;
uniform float cloud_base = 140.0;
uniform float cloud_thick = 520.0;
uniform float shape_scale = 0.00072;
uniform float detail_scale = 0.0036;
uniform float weather_scale = 0.00036;
uniform float max_distance = 3600.0;

const vec2 MAP_ORIGIN = vec2(-8192.0, -4096.0);
const vec2 MAP_SIZE = vec2(16384.0, 12288.0);
const float BASE_EXTINCTION = 0.055;

float henyey_greenstein(float c, float g) {
	float g2 = g * g;
	return (1.0 - g2) / (12.5663706 * pow(max(1.0 + g2 - 2.0 * g * c, 1.0e-4), 1.5));
}

float soft_mountain(vec2 xz) {
	vec2 uv = (xz - MAP_ORIGIN) / MAP_SIZE;
	float inmap = step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);
	return textureLod(fog_mask, clamp(uv, vec2(0.0), vec2(1.0)), 2.6).g * inmap;
}

// Cumulus height gradient: flat-ish base, rounded billowing crown.
float height_gradient(float hf) {
	float base = smoothstep(0.0, 0.075, hf);
	float crown = 1.0 - smoothstep(0.34, 1.0, hf);
	return base * crown;
}

// Localized sky-style cloud density: weather coverage + soft mountain proximity + 3D shape + erosion.
float cloud_density(vec3 p, bool detailed, float evo, vec3 woff) {
	float hf = (p.y - cloud_base) / cloud_thick;
	if (hf <= 0.0 || hf >= 1.0) { return 0.0; }
	// IMPORTANT: the mountain-proximity mask must stay anchored to real world space.
	// Only the 3D noise fields drift with wind; otherwise the whole cloud layer slides
	// off the mountains and grows toward the camera as cloud_time accumulates.
	float prox = soft_mountain(p.xz);
	if (prox <= 0.02) { return 0.0; }
	vec3 pd = p + woff;
	// 2D weather map: builds and gaps of cloud banks along the ranges
	vec2 wq = pd.xz * weather_scale + vec2(cloud_time * 0.0014, cloud_time * 0.0007);
	float n1 = texture(cloud_noise, wq).r;
	float n2 = texture(cloud_noise, wq * 2.37 + vec2(0.37, 0.81)).r;
	float w = clamp((n1 - 0.5) * 2.1 + 0.5 + (n2 - 0.5) * 0.40, 0.0, 1.0);
	float cov = clamp(coverage + (w - 0.5) * 0.72, 0.04, 0.94);
	cov *= smoothstep(0.10, 0.48, prox);
	if (cov <= 0.02) { return 0.0; }
	// 3D Perlin-Worley shape + cumulus height gradient
	float shape = texture(cloud_volume, pd * shape_scale - vec3(0.0, evo * 0.5, 0.0)).r;
	float grad = height_gradient(hf);
	float base = shape * grad;
	float covered = clamp((base - (1.0 - cov)) / max(cov, 0.02), 0.0, 1.0) * cov;
	if (covered <= 0.001) { return 0.0; }
	if (detailed) {
		float detail = texture(cloud_detail, pd * detail_scale - vec3(0.0, evo * 3.0, 0.0)).r;
		float det_hi = clamp((detail - 0.5) * 1.9 + 0.5, 0.0, 1.0);
		float modifier = mix(detail, 1.0 - det_hi, clamp(hf * 3.2, 0.0, 1.0));
		float edge = modifier * 0.42 * 1.15;
		covered = clamp((covered - edge) / max(1.0 - edge, 0.05), 0.0, 1.0);
		covered *= mix(0.76, 1.18, det_hi);
	}
	return covered * strength;
}

float cloud_light_tau(vec3 p, float hf, float evo, vec3 woff, vec3 ldir) {
	float distance_to_top = min((cloud_base + cloud_thick - p.y) / max(ldir.y, 0.08), 1400.0);
	float step0 = max(distance_to_top, 0.0) / 12.0;
	float travelled = 0.0;
	float od = 0.0;
	for (int i = 0; i < 5; i++) {
		float seg = step0 * float(i + 1);
		vec3 lp = p + ldir * (travelled + seg * 0.5);
		float ld = cloud_density(lp, i < 2, evo, woff);
		od += ld * seg;
		travelled += seg;
	}
	return od * BASE_EXTINCTION;
}

void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
	vec2 suv = SCREEN_UV;
	vec3 cam_pos = INV_VIEW_MATRIX[3].xyz;
	float depth_raw = texture(depth_tex, suv).x;
	vec4 ndc = vec4(suv * 2.0 - 1.0, depth_raw, 1.0);
	vec4 sview = INV_PROJECTION_MATRIX * ndc;
	sview /= sview.w;
	vec3 view_dir = normalize(sview.xyz);
	vec3 rd = normalize((INV_VIEW_MATRIX * vec4(view_dir, 0.0)).xyz);
	float scene_dist = min(length(sview.xyz), max_distance);
	float cb = cloud_base;
	float ct = cloud_base + cloud_thick;
	float t0 = 0.0;
	float t1 = scene_dist;
	if (abs(rd.y) > 1e-4) {
		float ta = (cb - cam_pos.y) / rd.y;
		float tb = (ct - cam_pos.y) / rd.y;
		t0 = max(t0, min(ta, tb));
		t1 = min(t1, max(ta, tb));
	} else if (cam_pos.y < cb || cam_pos.y > ct) {
		t1 = -1.0;
	}
	if (t1 <= t0 + 4.0 || t1 <= 0.0) {
		ALPHA = 0.0;
	} else {
		// quick mountain-proximity probe along the ray
		float probe = 0.0;
		for (int k = 1; k <= 4; k++) {
			vec3 pk = cam_pos + rd * (t0 + (t1 - t0) * (float(k) / 5.0));
			probe = max(probe, soft_mountain(pk.xz));
		}
		if (probe < 0.04) {
			ALPHA = 0.0;
		} else {
			vec3 ldir = normalize(sun_dir + vec3(0.0001, 0.0, 0.0));
			float sun_up = smoothstep(-0.08, 0.20, ldir.y);
			float evo = cloud_time * 0.008;
			vec3 woff = vec3(cloud_wind.x, 0.0, cloud_wind.y) * cloud_time * 0.30;
			float cos_theta = clamp(dot(rd, ldir), -0.25, 1.0);
			float phase = 0.55 + 1.05 * henyey_greenstein(cos_theta, 0.82) + 0.32 * henyey_greenstein(cos_theta, 0.30);
			int steps = 50;
			float span = t1 - t0;
			vec4 acc = vec4(0.0);
			float cos_sun = clamp(sun_power, 0.0, 1.0);
			for (int i = 0; i < 50; i++) {
				float u0 = float(i) / float(steps);
				float u1 = float(i + 1) / float(steps);
				// finer sampling near the camera, coarser deep into the deck
				float a0 = pow(u0, 1.30);
				float a1 = pow(u1, 1.30);
				float tt = t0 + span * (a0 + a1) * 0.5;
				float step_len = span * (a1 - a0);
				vec3 pp = cam_pos + rd * tt;
				float hf = (pp.y - cb) / cloud_thick;
				float d = cloud_density(pp, true, evo, woff);
				if (d > 0.001) {
					float tau = cloud_light_tau(pp, hf, evo, woff, ldir) * 0.76;
					float sun_t = exp(-tau);
					float powder = 1.0 - exp(-tau * 3.0);
					vec3 amb = cloud_shade * (0.24 + 0.42 * clamp(hf, 0.0, 1.0) + 0.10 * hf * hf);
					vec3 direct = cloud_tint * sun_tint * sun_t * (0.48 + 0.65 * powder) * phase * 1.62;
					vec3 lit = amb + direct * sun_up * (0.48 + 0.52 * cos_sun);
					// multiple-scattering fill keeps dense cores luminous instead of muddy
					lit += cloud_tint * sun_tint * pow(sun_t, 0.28) * 0.19 * sun_up;
					// cool horizon bounce on the cloud base
					lit += horizon_tint * 0.07 * (0.35 + 0.65 * (1.0 - hf));
					float sigma = d * BASE_EXTINCTION;
					float a = 1.0 - exp(-sigma * step_len);
					acc.rgb += lit * a * (1.0 - acc.a);
					acc.a += a * (1.0 - acc.a);
					if (acc.a > 0.985) { break; }
				}
			}
			// gentle distance haze fade for the farthest clouds
			acc *= exp(-t0 * 0.00005);
			ALBEDO = acc.rgb;
			ALPHA = clamp(acc.a, 0.0, 1.0);
		}
	}
}
