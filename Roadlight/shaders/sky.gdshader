shader_type sky;

// Volumetric cumulus sky with Perlin-Worley shape / Worley detail noise.
// The density, height gradient and weather-preset model are adapted from
// itzMeerkat/Godot-RealisticEnvironments (MIT): baked shape/detail 3D noise,
// coverage-driven remap, height erosion, growing light-march, HG forward
// scattering, Beer-Powder self-shadowing. Tuned for our hand-painted look.

uniform vec3 zenith : source_color = vec3(0.12, 0.5, 0.86);
uniform vec3 horizon : source_color = vec3(0.96, 0.92, 0.74);
uniform vec3 cloud : source_color = vec3(1.0);
uniform vec3 shade : source_color = vec3(0.65, 0.82, 0.91);
uniform vec3 sun;
uniform vec3 sun_tint : source_color = vec3(1.0);
uniform float night_factor = 0.0;
uniform vec3 moon_dir = vec3(-0.38, 0.58, -0.58);
uniform vec3 moon_tint : source_color = vec3(0.78, 0.86, 1.0);
uniform float drift;
uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;
uniform sampler3D cloud_volume : repeat_enable, filter_linear;
uniform sampler3D cloud_detail : repeat_enable, filter_linear;
uniform float cloud_detail_ready = 0.0;
// x weather scale, y coverage, z base altitude, w thickness
uniform vec4 cloud_layer = vec4(0.000052, 0.40, 1300.0, 1900.0);
// x density, y erosion, z cloud type (stratus..cumulonimbus), w evolution speed
uniform vec4 cloud_style = vec4(1.0, 0.38, 0.55, 0.004);
// x shape tile inverse, y detail tile inverse, z coverage variation, w type variation
uniform vec4 cloud_scales = vec4(0.0001333, 0.0007692, 0.32, 0.15);
uniform vec2 cloud_wind = vec2(11.0, -7.0);
uniform vec3 cam_pos = vec3(0.0);
uniform float cloud_time = 0.0;

const float BASE_EXTINCTION = 0.04;

float henyey_greenstein(float c, float g) {
	float g2 = g * g;
	return (1.0 - g2) / (12.5663706 * pow(max(1.0 + g2 - 2.0 * g * c, 1.0e-4), 1.5));
}

// Flat bases, rounded tops; stratus stays low, cumulonimbus fills the layer.
float cloud_height_gradient(float hf, float ctype) {
	float top = mix(0.22, 1.0, ctype);
	float base = smoothstep(0.0, 0.06, hf);
	float crown = 1.0 - smoothstep(top * 0.45, top, hf);
	return base * crown;
}

void cloud_weather_at(vec2 wq, float lod, out float coverage, out float ctype) {
	float n1 = textureLod(cloud_noise, wq, lod).r;
	float n2 = textureLod(cloud_noise, wq * 2.70 + vec2(0.37, 0.81), min(lod + 1.5, 5.0)).r;
	float w = clamp((n1 - 0.5) * 2.25 + 0.5 + (n2 - 0.5) * 0.42, 0.0, 1.0);
	coverage = clamp(cloud_layer.y + (w - 0.5) * cloud_scales.z * 2.0, 0.0, 1.0);
	ctype = clamp(cloud_style.z + (n2 - 0.5) * cloud_scales.w * 2.0, 0.0, 1.0);
}

// Density from the shared weather (coverage/type), Perlin-Worley shape noise,
// height gradient and Worley detail erosion (reference cloud_density model).
float cloud_density(vec3 pd, float hf, float coverage, float ctype, bool detailed, float evo) {
	if (hf <= 0.0 || hf >= 1.0 || coverage <= 0.001) {
		return 0.0;
	}
	vec3 sp = pd * cloud_scales.x - vec3(0.0, evo * 0.6, 0.0);
	float shape = texture(cloud_volume, sp).r;
	float grad = cloud_height_gradient(hf, ctype);
	float base = shape * grad;
	float covered = clamp((base - (1.0 - coverage)) / max(coverage, 0.01), 0.0, 1.0) * coverage;
	if (covered <= 0.0005) {
		return 0.0;
	}
	if (detailed && cloud_detail_ready > 0.5) {
		vec3 dp = pd * cloud_scales.y - vec3(0.0, evo * 4.0, 0.0);
		float detail = texture(cloud_detail, dp).r;
		float det_hi = clamp((detail - 0.5) * 1.9 + 0.5, 0.0, 1.0);
		// Wispy at the base, billowy higher up.
		float modifier = mix(detail, 1.0 - det_hi, clamp(hf * 4.0, 0.0, 1.0));
		float edge = modifier * cloud_style.y * 1.2;
		covered = clamp((covered - edge) / max(1.0 - edge, 0.05), 0.0, 1.0);
		// billowy density variation inside the body
		covered *= mix(0.76, 1.18, det_hi);
	}
	return covered * cloud_style.x;
}

// Optical depth toward the sun, 5 growing light steps (reference cloud_light_optical_depth).
float cloud_light_tau(vec3 pd, float hf, float coverage, float ctype, float evo, vec3 ldir) {
	float cb = cloud_layer.z;
	float thick = cloud_layer.w;
	float distance_to_top = min((cb + thick - pd.y) / max(ldir.y, 0.08), 5000.0);
	float step0 = max(distance_to_top, 0.0) / 15.0;
	float travelled = 0.0;
	float od = 0.0;
	for (int i = 0; i < 5; i++) {
		float seg = step0 * float(i + 1);
		float along = travelled + seg * 0.5;
		vec3 lp = pd + ldir * along;
		float lhf = hf + ldir.y * along / thick;
		if (lhf > 0.0 && lhf < 1.0) {
			float ld = cloud_density(lp, lhf, coverage, ctype, i < 2, evo);
			od += ld * seg;
		}
		travelled += seg;
	}
	return od * BASE_EXTINCTION;
}

float sky_hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void sky() {
	vec3 v = normalize(EYEDIR);
	float t = max(v.y, 0.0);
	vec3 c = mix(horizon, zenith, smoothstep(-0.06, 0.72, pow(t, 0.60)));
	float sd = max(dot(v, sun), 0.0);
	// Sun halo: wide warm scatter + tight glow + crisp disk.
	c += sun_tint * (0.035 * pow(sd, 14.0) + 0.10 * pow(sd, 62.0) + 0.22 * pow(sd, 220.0) + 0.38 * pow(sd, 1200.0) + 7.8 * smoothstep(0.99958, 0.99986, sd));

	// ---------- night sky: hand-painted starfield + moon ----------
	if (night_factor > 0.001) {
		vec2 azel = vec2(atan(v.x, v.z), asin(clamp(v.y, -1.0, 1.0)));
		float hfade = smoothstep(0.015, 0.24, v.y);
		float stars = 0.0;
		for (int layer = 0; layer < 2; layer++) {
			float sc = layer == 0 ? 92.0 : 178.0;
			vec2 sg = azel * vec2(sc, sc * 1.22) + vec2(float(layer) * 17.3, float(layer) * 9.1);
			vec2 cell = floor(sg);
			vec2 f = fract(sg);
			float h = sky_hash12(cell + vec2(float(layer) * 3.7, 1.9));
			vec2 sp = vec2(sky_hash12(cell + vec2(1.3, 7.1)), sky_hash12(cell + vec2(5.7, 2.3))) * 0.68 + 0.16;
			float d = length(f - sp);
			float present = step(layer == 0 ? 0.88 : 0.80, h);
			float rad = layer == 0 ? 0.080 : 0.060;
			float star = smoothstep(rad, 0.0, d) * present;
			float tw = 0.72 + 0.28 * sin(TIME * (1.1 + h * 2.8) + h * 37.0);
			float b = 0.42 + 0.58 * sky_hash12(cell + vec2(8.1, 4.4));
			stars += star * tw * b * (layer == 0 ? 1.0 : 0.58);
		}
		c += vec3(0.84, 0.90, 1.0) * stars * night_factor * hfade * 1.25;
	}

	// High wispy cirrus veil (stretched 2D weather noise, sun-lit edges).
	vec2 cp = v.xz / (t + 0.06) * 0.78 + vec2(drift, 2.0);
	float cir1 = texture(cloud_noise, vec2(cp.x * 0.55, cp.y * 1.35) + vec2(0.13, 0.27)).r;
	float cir2 = texture(cloud_noise, vec2(cp.x * 1.25 + 0.4, cp.y * 2.70 + 0.1)).r;
	float cirrus = smoothstep(0.50, 0.78, cir1 * 0.68 + cir2 * 0.32);
	vec3 cir_col = mix(shade, cloud, clamp(0.45 + 0.45 * sd, 0.0, 1.0));
	c = mix(c, cir_col, cirrus * 0.10 * smoothstep(0.025, 0.20, t));

	// Volumetric cumulus deck.
	if (v.y > 0.008) {
		float cb = cloud_layer.z;
		float ct = cb + cloud_layer.w;
		float t0 = max((cb - cam_pos.y) / v.y, 0.0);
		float t1 = (ct - cam_pos.y) / v.y;
		if (t1 > 0.0 && t0 < t1) {
			float span = min(t1 - t0, 6500.0);
			int steps = int(clamp(ceil(span / 58.0), 38.0, 56.0));
			float lod = clamp(log2(max(t0, 1.0) * 0.0028), 0.0, 4.5);
			// Day: sun lights the cloud deck. Night: the moon becomes the cloud light source
			// (silver rims + cool blue body), so the night sky reacts to moonlight instead of going black.
			vec3 ldir = normalize(mix(sun, moon_dir, night_factor));
			float cos_theta = clamp(dot(v, ldir), -0.25, 1.0);
			float phase = 0.55 + 1.05 * henyey_greenstein(cos_theta, 0.82) + 0.32 * henyey_greenstein(cos_theta, 0.30);
			float sun_up = smoothstep(-0.08, 0.20, ldir.y);
			float night_k = mix(1.0, 0.24, night_factor);
			float evo = cloud_time * cloud_style.w;
			vec3 wind = vec3(cloud_wind.x, 0.0, cloud_wind.y) * cloud_time;
			vec4 acc = vec4(0.0);
			for (int i = 0; i < steps; i++) {
				// Slightly warped steps: denser near cloud entry, coarser deep inside.
				float u0 = pow(float(i) / float(steps), 1.35);
				float u1 = pow(float(i + 1) / float(steps), 1.35);
				float tt = t0 + span * (u0 + u1) * 0.5;
				float step_len = span * (u1 - u0);
				vec3 pp = cam_pos + v * tt;
				float hf = (pp.y - cb) / cloud_layer.w;
				if (hf <= 0.0 || hf >= 1.0) {
					continue;
				}
				vec3 pd = pp + wind;
				float coverage = 0.0;
				float ctype = 0.0;
				cloud_weather_at(pd.xz * cloud_layer.x, lod, coverage, ctype);
				float d = cloud_density(pd, hf, coverage, ctype, true, evo);
				if (d > 0.001) {
					float tau = cloud_light_tau(pd, hf, coverage, ctype, evo, ldir) * 0.76;
					float sun_t = exp(-tau);
					float powder = 1.0 - exp(-tau * 3.0);
					vec3 amb = shade * (0.23 + 0.42 * hf + 0.10 * hf * hf);
					amb += moon_tint * night_factor * (0.030 + 0.075 * hf);
					vec3 direct = cloud * sun_tint * sun_t * (0.48 + 0.65 * powder) * phase * 1.62 * night_k;
					vec3 lit = amb + direct * sun_up;
					// Multiple-scattering fill keeps dense cores luminous instead of muddy.
					lit += cloud * sun_tint * pow(sun_t, 0.28) * 0.19 * sun_up * night_k;
					// Warm horizon bounce on the cloud base.
					lit += horizon * 0.07 * (0.35 + 0.65 * (1.0 - hf));
					float sigma = d * BASE_EXTINCTION;
					float a = 1.0 - exp(-sigma * step_len);
					acc.rgb += lit * a * (1.0 - acc.a);
					acc.a += a * (1.0 - acc.a);
					if (acc.a > 0.985) {
						break;
					}
				}
			}
			// Far clouds sink gently into the horizon haze.
			acc *= exp(-t0 * 0.00007);
			c = c * (1.0 - acc.a) + acc.rgb;
		}
	}
	// ---------- painted moon & tight cool halo (over clouds for a clean stylised sky) ----------
	if (night_factor > 0.001) {
		vec3 mdir = normalize(moon_dir);
		float md = dot(v, mdir);
		float disc = smoothstep(0.99972, 0.99988, md);
		vec3 mright = normalize(cross(vec3(0.0, 1.0, 0.0), mdir));
		vec2 muv = vec2(dot(v, mright), dot(v, vec3(0.0, 1.0, 0.0))) * 5.0;
		float maria = textureLod(cloud_noise, muv * 0.16 + vec2(0.31, 0.62), 2.0).r;
		vec3 moon_col = moon_tint * (0.88 + 0.24 * maria);
		float mvis = smoothstep(-0.01, 0.06, v.y);
		// Broad moonlit sky dome + wide/medium/tight halo + crisp moon disc.
		c += moon_tint * (0.023 * pow(max(md, 0.0), 5.0) + 0.033 * pow(max(md, 0.0), 24.0)
			+ 0.038 * pow(max(md, 0.0), 110.0) + 0.024 * pow(max(md, 0.0), 420.0)) * night_factor * mvis;
		c += moon_col * disc * 2.5 * night_factor * mvis;
	}
	COLOR = c;
}
