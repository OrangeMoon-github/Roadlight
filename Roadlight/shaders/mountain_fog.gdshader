shader_type fog;
// Two-layer mountain volumetric fog:
//  L1 (global): even, thin ambient mist ribbon hugging valleys, mountain feet & lower slopes.
//  L2: volumetric cumulus-like cloud puffs wrapping mountain mid-slopes (local FogVolumes)
//      + light fringes on all slopes (global). Local puffs use per-volume lumpy noise, gravity-heavy
//      bottoms, pseudo ellipsoid normals & a sun-offset occlusion sample for strong interior shading:
//      sunlit tops/fronts are near-white, thick cores & backsides fall into deep cool blue shadow.
uniform sampler2D fog_mask : filter_linear, repeat_disable;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 mist_tint : source_color = vec3(0.76, 0.85, 0.94);
uniform vec3 cloud_tint : source_color = vec3(0.97, 0.99, 1.0);
uniform vec3 cloud_shade : source_color = vec3(0.32, 0.46, 0.72);
uniform vec3 sun_color : source_color = vec3(1.0, 0.95, 0.86);
uniform vec3 sun_dir = vec3(0.45, 0.62, 0.35);
uniform float sun_power = 0.8;
uniform float base_strength = 0.0058;
uniform float cloud_strength = 0.012;
uniform float emission_strength = 0.08;
uniform float drift = 0.0;
uniform vec2 wind = vec2(11.0, -7.0);
uniform float height_scale = 1400.0;
uniform vec3 local_center = vec3(0.0);
uniform vec3 local_radii = vec3(0.0);
uniform float local_seed = 0.0;

const vec2 MAP_ORIGIN = vec2(-8192.0, -4096.0);
const vec2 MAP_SIZE = vec2(16384.0, 12288.0);

float tex_noise(vec2 uv) {
	return texture(noise_tex, uv).r;
}

void fog() {
	vec3 p = WORLD_POSITION;
	vec2 uv = (p.xz - MAP_ORIGIN) / MAP_SIZE;
	float inmap = step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);
	vec4 m = texture(fog_mask, clamp(uv, vec2(0.0), vec2(1.0)));
	float alpine = m.g * inmap;
	float terrain_h = m.r * height_scale;
	float high = m.b;
	float rel = p.y - terrain_h;
	vec2 wdir = normalize(wind + vec2(0.001, 0.0));
	vec2 flow = wdir * drift * 0.00030;
	vec3 sd = normalize(sun_dir + vec3(0.0001, 0.0, 0.0));

	// ---------- Layer 1: smooth ambient mist ribbon (reaches mountain feet) ----------
	vec2 q1 = p.xz * 0.00145 + flow + vec2(0.0, p.y * 0.0012);
	float n1 = tex_noise(q1);
	float band_top = 46.0 + 10.0 * (n1 - 0.5) * 2.0;
	float band = smoothstep(-10.0, 22.0, rel) * (1.0 - smoothstep(band_top - 8.0, band_top + 18.0, rel));
	float ambient = band * (0.94 + 0.06 * n1);
	float alt_fade = smoothstep(48.0, 102.0, p.y);
	float gate_l1 = alpine * alt_fade;

	// ---------- Layer 2: volumetric cloud puffs ----------
	float d_cloud = 0.0;
	float field = 0.0;
	float lit = 0.0;
	vec3 ccol = cloud_tint;

	if (local_radii.x > 0.5) {
		// --- local cumulus puffs wrapping mid-slopes / gullies ---
		vec3 lc = (p - local_center) / max(local_radii, vec3(1.0));
		float lr = length(lc);
		float env = 1.0 - smoothstep(0.72, 1.0, lr);
		vec3 lp = lc * vec3(1.0, 0.85, 1.0) + vec3(local_seed * 13.7, local_seed * 7.1, local_seed * 5.3);
		vec2 qa = vec2(lp.x * 1.9 + lp.z * 1.1, lp.y * 2.2 + lp.z * 0.5);
		vec2 qb = vec2(lp.z * 2.1 - lp.y * 0.8, lp.x * 1.5 + lp.y * 1.9) + vec2(3.7, 1.9);
		vec2 qc = vec2(lp.x * 3.7 + lp.y * 1.3, lp.z * 3.4 - lp.y * 1.2) + vec2(7.1, 4.3);
		float lumps = (tex_noise(qa) * 0.55 + tex_noise(qb) * 0.45) * 0.74 + tex_noise(qc) * 0.26;
		// gravity: heavier, rounder bottom; flattened underside
		float grav = 0.52 + 0.62 * smoothstep(0.55, -0.35, lc.y);
		float shape = smoothstep(0.345, 0.525, lumps + 0.16 * env) * env;
		shape *= smoothstep(-1.0, -0.80, lc.y);
		float thick = smoothstep(0.48, 0.68, lumps);
		// self-shadow sample toward the sun in local cloud space
		vec3 lc_s = (p + sd * 48.0 - local_center) / max(local_radii, vec3(1.0));
		vec3 lp_s = lc_s * vec3(1.0, 0.85, 1.0) + vec3(local_seed * 13.7, local_seed * 7.1, local_seed * 5.3);
		float ls1 = tex_noise(vec2(lp_s.x * 1.9 + lp_s.z * 1.1, lp_s.y * 2.2 + lp_s.z * 0.5)) * 0.55
			+ tex_noise(vec2(lp_s.z * 2.1 - lp_s.y * 0.8, lp_s.x * 1.5 + lp_s.y * 1.9) + vec2(3.7, 1.9)) * 0.45;
		float sun_block = smoothstep(0.38, 0.58, ls1);
		// pseudo ellipsoid normal: big-form light (top/front/back different) + internal core shadow
		vec3 nrm = normalize(lc + vec3(0.0, 0.18, 0.0));
		float ndl = dot(nrm, sd);
		float top_light = smoothstep(-0.45, 0.55, ndl);
		lit = clamp(top_light * 0.78 + 0.34 - 0.52 * thick - 0.46 * sun_block + 0.18 * (1.0 - lc.y), 0.02, 1.0);
		field = shape * grav;
		d_cloud = field * cloud_strength * alpine * alt_fade;
		ccol = mix(cloud_shade, cloud_tint, clamp(lit * 1.18, 0.0, 1.0));
		ccol = mix(ccol, ccol * sun_color, 0.32 * lit * clamp(sun_power, 0.0, 1.0));
	} else {
		// --- global light cloud fringes clinging to every slope ---
		vec2 q2 = p.xz * 0.0040 + vec2(3.7, -1.9) + flow * 1.5 + vec2(0.0, p.y * 0.0032) + vec2(n1 * 0.50);
		float n2 = tex_noise(q2);
		vec2 q3 = p.xz * 0.0088 + vec2(9.1, 4.3) - flow * 1.7 + vec2(0.0, p.y * 0.0062) + vec2(n2 * 0.32);
		float n3 = tex_noise(q3);
		float top = 74.0 + 62.0 * n1 + 22.0 * n2;
		float rt = clamp(rel / max(top, 1.0), 0.0, 1.0);
		float body = smoothstep(-6.0, 12.0, rel) * (1.0 - smoothstep(0.45, 1.0, rt));
		float bank = smoothstep(0.50, 0.60, n1 * 0.42 + n2 * 0.38 + n3 * 0.20);
		float cn = n1 * 0.30 + n2 * 0.45 + n3 * 0.25;
		float puff = smoothstep(0.505, 0.565, cn);
		float grav = 0.45 + 0.85 * (1.0 - rt) * (1.0 - rt);
		float mass = body * bank * puff * grav;
		float thick = body * bank * smoothstep(0.55, 0.62, cn);
		float n1s = tex_noise((p.xz + sd.xz * 40.0) * 0.00145 + flow + vec2(0.0, (p.y + sd.y * 40.0) * 0.0012));
		float n2s = tex_noise((p.xz + sd.xz * 40.0) * 0.0040 + vec2(3.7, -1.9) + flow * 1.5 + vec2(0.0, (p.y + sd.y * 40.0) * 0.0032) + vec2(n1s * 0.50));
		float sun_cloud = smoothstep(0.50, 0.60, n1s * 0.42 + n2s * 0.38 + 0.12);
		lit = clamp(0.42 + 0.22 * (1.0 - rt) - 0.40 * thick - 0.30 * sun_cloud, 0.05, 1.0);
		field = mass;
		d_cloud = mass * cloud_strength * alpine * alt_fade;
		ccol = mix(cloud_shade, cloud_tint, clamp(lit * 1.12, 0.0, 1.0));
	}

	float d_amb = max(ambient, 0.0) * base_strength * gate_l1;
	DENSITY = d_amb + d_cloud;
	float cloud_k = clamp(d_cloud / max(DENSITY, 1e-5), 0.0, 1.0);
	vec3 col = mix(mist_tint, ccol, cloud_k);
	ALBEDO = col;
	// self-lit contrast: sunlit cloud faces glow, shadowed cores stay deep blue
	float glow = (ambient * base_strength * 2.0 + field * lit * 1.7) * (local_radii.x > 0.5 ? alpine * alt_fade : gate_l1);
	EMISSION = col * emission_strength * clamp(glow, 0.0, 1.0);
}
