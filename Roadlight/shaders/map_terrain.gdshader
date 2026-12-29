shader_type spatial;
render_mode cull_disabled;
// Open-world terrain shader (v2.1): macro albedo + high-res normal map + procedural
// pasture / tussock / rock / snow materials blended by biome weights, lake/river
// pebble shores with wet bands, town ground overlays and drifting cloud shadows.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D biomes_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D shore_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D height_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D town0_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D town1_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D town2_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 map_rect = vec4(-7950.0, -2912.5, 0.0000625, 0.0001);
const vec2 HGRID = vec2(1600.0, 1000.0);
uniform vec4 town0 = vec4(25.0, -37.5, 180.0, 150.0);
uniform vec4 town1 = vec4(4075.0, 1475.0, 180.0, 150.0);
uniform vec4 town2 = vec4(3575.0, 5350.0, 180.0, 150.0);
uniform vec4 water_levels = vec4(-7.56, 11.34, 38.64, 200.0); // waka, glacier, mist, tarn
uniform float sea_level = -133.5;
uniform vec4 tarn_info = vec4(0.0, 0.0, 140.0, 200.0); // x, z, radius, level
uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;
uniform vec3 cloud_sun = vec3(0.0, 1.0, 0.0);
uniform vec4 cloud_shadow = vec4(0.0002, 0.42, 1125.0, 0.5);
uniform vec2 cloud_wind = vec2(11.0, -7.0);
uniform float cloud_time = 0.0;
varying vec3 wpos;
varying vec3 wnrm;

float cloud_cover(vec3 p) {
	vec3 dir = normalize(cloud_sun);
	float t = (cloud_shadow.z - p.y) / max(dir.y, 0.15);
	vec2 q = (p.xz + dir.xz * t + cloud_wind * cloud_time) * cloud_shadow.x;
	float shape = textureLod(cloud_noise, q, 2.0).r * 0.72 + textureLod(cloud_noise, q * 3.7 + vec2(0.31, 0.77), 3.5).r * 0.56 - 0.12;
	return clamp((shape - (1.0 - cloud_shadow.y)) * 7.0, 0.0, 1.0) * smoothstep(0.0, 0.14, dir.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

vec2 h_uv(vec2 xz) {
	vec2 uv = (xz - map_rect.xy) * map_rect.zw;
	return (uv * (HGRID - vec2(1.0)) + vec2(0.5)) / HGRID;
}
float h_sample(vec2 xz) {
	return texture(height_tex, h_uv(xz)).r;
}
void fragment() {
	vec2 uv = (wpos.xz - map_rect.xy) * map_rect.zw;
	vec3 macro = texture(albedo_tex, uv).rgb;
	vec4 bm = texture(biomes_tex, uv);
	vec4 sh = texture(shore_tex, uv);
	float ht = h_sample(wpos.xz);
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	float near = clamp(1.0 - dist / 180.0, 0.0, 1.0);

	// multi-scale ground detail noise (reuse the shared seamless grain texture)
	float n_big = texture(grain, wpos.xz * 0.0075).r;
	float n_mid = texture(grain, wpos.xz * 0.043).r;
	float n_small = texture(grain, wpos.xz * 0.19).r;
	float n_fine = texture(grain, wpos.xz * 0.85).r;
	float n_grit = texture(grain, wpos.xz * 3.7).r;
	float n_streak = texture(grain, vec2(wpos.x * 1.35 + wpos.z * 0.55, wpos.z * 0.26 - wpos.x * 0.17)).r;
	float n_micro = texture(grain, wpos.xz * 0.85).r;
	float n_micro2 = texture(grain, wpos.xz * 2.1).r;
	float n_micro3 = texture(grain, wpos.xz * 4.6).r;
	float close = clamp(1.0 - dist / 85.0, 0.0, 1.0);

	// ---------- procedural biome materials (linear colours) ----------
	float lush = smoothstep(0.30, 0.74, 0.55 * n_mid + 0.45 * n_big);
	vec3 grass = mix(vec3(0.028, 0.085, 0.028), vec3(0.105, 0.215, 0.055), lush);
	grass = mix(grass, vec3(0.21, 0.205, 0.065), smoothstep(0.55, 0.82, n_big) * 0.42);
	grass = mix(grass, vec3(0.025, 0.058, 0.025), smoothstep(0.35, 0.7, 1.0 - n_small) * 0.30);
	grass *= (0.74 + 0.44 * n_fine) * (0.90 + 0.22 * (n_small - 0.5));
	grass *= 1.0 + 0.32 * (n_streak - 0.5) * near;

	float clump = smoothstep(0.26, 0.76, 0.58 * n_mid + 0.42 * n_small);
	vec3 tuss = mix(vec3(0.17, 0.13, 0.05), vec3(0.40, 0.315, 0.125), clump);
	tuss = mix(tuss, vec3(0.32, 0.285, 0.11), smoothstep(0.55, 0.86, n_big) * 0.42);
	tuss *= 0.76 + 0.40 * n_small + 0.22 * (n_grit - 0.5);

	float rk = clamp(0.60 * n_mid + 0.40 * n_grit, 0.0, 1.0);
	vec3 rock = mix(vec3(0.095, 0.09, 0.085), vec3(0.27, 0.245, 0.21), rk);
	rock = mix(rock, vec3(0.19, 0.18, 0.15), smoothstep(0.58, 0.85, n_small) * 0.45);
	rock *= 0.74 + 0.48 * n_fine;

	vec3 snow = mix(vec3(0.52, 0.59, 0.65), vec3(0.81, 0.85, 0.89), clamp(0.55 * n_mid + 0.45 * n_fine, 0.0, 1.0));
	snow *= 0.94 + 0.10 * (n_grit - 0.5);

	vec4 b = bm;
	b.r = max(b.r + (n_mid - 0.5) * 0.10, 0.0);
	b.g = max(b.g + (n_small - 0.5) * 0.11, 0.0);
	b.b = max(b.b + (n_fine - 0.5) * 0.07, 0.0);
	float bs = max(b.r + b.g + b.b + b.a, 0.001);
	b /= bs;
	vec3 proc = grass * b.r + tuss * b.g + rock * b.b + snow * b.a;
	vec3 col = mix(macro, proc * 1.18, 0.52);

	// ---------- smooth high-res normal derived from the float heightfield ----------
	// (8-bit baked normals band on gentle hill slopes; sampling the RF height map
	// gives continuous smooth shading at all distances)
	float ne = 16.0;
	float hL = h_sample(wpos.xz - vec2(ne, 0.0));
	float hR = h_sample(wpos.xz + vec2(ne, 0.0));
	float hU = h_sample(wpos.xz - vec2(0.0, ne));
	float hD = h_sample(wpos.xz + vec2(0.0, ne));
	vec3 wn = normalize(vec3(-(hR - hL) / (2.0 * ne), 1.0, -(hD - hU) / (2.0 * ne)));
	float slope = 1.0 - clamp(wn.y, 0.0, 1.0);
	// darken steep rock faces a little with procedural strata
	float strata = sin(wpos.y * 0.19 + n_mid * 4.0) * 0.5 + 0.5;
	col *= 1.0 - 0.22 * smoothstep(0.35, 0.75, slope) * (0.45 + 0.55 * strata) * smoothstep(0.2, 0.7, b.b + b.a);

	// ---------- shore / pebble / wet zones ----------
	float shore_band = 0.0;
	float wet_band = 0.0;
	float river_bar = 0.0;
	// lakes: SDF channels R=waka G=glacier B=mist; terrain height relative to each lake level
	float nearW = smoothstep(0.36, 0.495, sh.r);
	float nearG = smoothstep(0.36, 0.495, sh.g);
	float nearM = smoothstep(0.36, 0.495, sh.b);
	float dW = ht - water_levels.x;
	float dG = ht - water_levels.y;
	float dM = ht - water_levels.z;
	float pW = nearW * (1.0 - smoothstep(1.0, 5.5 + n_mid * 4.5, dW));
	float pG = nearG * (1.0 - smoothstep(1.0, 6.0 + n_mid * 5.0, dG));
	float pM = nearM * (1.0 - smoothstep(1.0, 5.5 + n_mid * 4.0, dM));
	float wW = nearW * (1.0 - smoothstep(0.15, 1.15, dW));
	float wG = nearG * (1.0 - smoothstep(0.15, 1.15, dG));
	float wM = nearM * (1.0 - smoothstep(0.15, 1.15, dM));
	// tarn ring
	float tr = length(wpos.xz - tarn_info.xy);
	float tarnNear = smoothstep(tarn_info.z * 0.78, tarn_info.z * 0.99, tr) * (1.0 - smoothstep(tarn_info.z * 0.99, tarn_info.z * 1.35, tr));
	float dT = ht - tarn_info.w;
	float pT = tarnNear * (1.0 - smoothstep(0.55, 2.6 + n_mid * 1.2, dT));
	float wT = tarnNear * (1.0 - smoothstep(0.08, 0.65, dT));
	// sea
	float dS = ht - sea_level;
	float pS = smoothstep(-0.2, 0.6, dS) * (1.0 - smoothstep(1.1, 4.6 + n_mid * 2.4, dS));
	float wS = smoothstep(-0.1, 0.3, dS) * (1.0 - smoothstep(0.15, 0.95, dS));
	shore_band = clamp(max(max(pW, pG), max(max(pM, pT), pS)), 0.0, 1.0);
	wet_band = clamp(max(max(wW, wG), max(max(wM, wT), wS)), 0.0, 1.0);
	// river shingle bars / banks around channel SDF channel A (channel mask wider than water)
	float rNear = smoothstep(0.30, 0.485, sh.a) * (1.0 - smoothstep(0.485, 0.525, sh.a));
	float rBars = rNear * smoothstep(0.34, 0.68, 0.55 * n_mid + 0.45 * n_big);
	river_bar = rBars * 0.85;
	float rWet = smoothstep(0.45, 0.495, sh.a) * (1.0 - smoothstep(0.495, 0.53, sh.a));

	// greywacke pebble / sand material
	float peb = smoothstep(0.57, 0.76, n_grit + 0.22 * (n_fine - 0.5));
	vec3 shingle = mix(vec3(0.27, 0.26, 0.23), vec3(0.52, 0.49, 0.42), clamp(0.45 * n_mid + 0.35 * n_fine + 0.25 * n_small, 0.0, 1.0));
	shingle = mix(shingle, vec3(0.58, 0.55, 0.48) * (0.82 + 0.3 * n_grit), peb * 0.65);
	shingle = mix(shingle, vec3(0.35, 0.33, 0.29), smoothstep(0.62, 0.86, n_small) * 0.35);
	float shoreMix = clamp(max(shore_band * smoothstep(0.18, 0.55, 0.55 * n_mid + 0.45 * n_fine + 0.15), river_bar), 0.0, 1.0);
	shoreMix = max(shoreMix, shore_band * 0.55);
	col = mix(col, shingle, shoreMix * 0.88);
	// wet darkening along waterline
	wet_band = clamp(max(wet_band, rWet), 0.0, 1.0);
	col *= mix(1.0, 0.48, wet_band * 0.9);
	// snow doesn't show pebbles
	col = mix(col, snow, b.a * 0.5);

	// ---------- town ground overlays (single terrain surface, no z-fighting slabs) ----------
	float rough = clamp(dot(b, vec4(0.93, 0.94, 0.90, 0.68)), 0.0, 1.0);
	vec2 tuv0 = (wpos.xz - town0.xy) / vec2(town0.z * 2.0, town0.w * 2.0) + 0.5;
	if (tuv0.x >= 0.0 && tuv0.x <= 1.0 && tuv0.y >= 0.0 && tuv0.y <= 1.0) {
		vec4 tt = texture(town0_tex, tuv0);
		tt.rgb *= 0.78 + 0.20 * n_small + 0.20 * n_fine + 0.26 * (n_micro - 0.5) + 0.24 * (n_micro2 - 0.5) + 0.16 * (n_micro3 - 0.5);
		float ta = clamp(tt.a, 0.0, 1.0);
		float lum = dot(tt.rgb, vec3(0.25, 0.55, 0.20));
		float sat = max(max(tt.r, tt.g), tt.b) - min(min(tt.r, tt.g), tt.b);
		float tr = mix(0.94, 0.80, smoothstep(0.10, 0.03, lum) * smoothstep(0.12, 0.03, sat));
		col = mix(col, tt.rgb, ta);
		rough = mix(rough, tr, ta);
	}
	vec2 tuv1 = (wpos.xz - town1.xy) / vec2(town1.z * 2.0, town1.w * 2.0) + 0.5;
	if (tuv1.x >= 0.0 && tuv1.x <= 1.0 && tuv1.y >= 0.0 && tuv1.y <= 1.0) {
		vec4 tt = texture(town1_tex, tuv1);
		tt.rgb *= 0.80 + 0.22 * n_small + 0.20 * n_fine + 0.22 * (n_micro - 0.5) + 0.18 * (n_micro2 - 0.5);
		float ta = clamp(tt.a, 0.0, 1.0);
		float lum = dot(tt.rgb, vec3(0.25, 0.55, 0.20));
		float sat = max(max(tt.r, tt.g), tt.b) - min(min(tt.r, tt.g), tt.b);
		float tr = mix(0.94, 0.80, smoothstep(0.10, 0.03, lum) * smoothstep(0.12, 0.03, sat));
		col = mix(col, tt.rgb, ta);
		rough = mix(rough, tr, ta);
	}
	vec2 tuv2 = (wpos.xz - town2.xy) / vec2(town2.z * 2.0, town2.w * 2.0) + 0.5;
	if (tuv2.x >= 0.0 && tuv2.x <= 1.0 && tuv2.y >= 0.0 && tuv2.y <= 1.0) {
		vec4 tt = texture(town2_tex, tuv2);
		tt.rgb *= 0.80 + 0.22 * n_small + 0.20 * n_fine + 0.22 * (n_micro - 0.5) + 0.18 * (n_micro2 - 0.5);
		float ta = clamp(tt.a, 0.0, 1.0);
		float lum = dot(tt.rgb, vec3(0.25, 0.55, 0.20));
		float sat = max(max(tt.r, tt.g), tt.b) - min(min(tt.r, tt.g), tt.b);
		float tr = mix(0.94, 0.80, smoothstep(0.10, 0.03, lum) * smoothstep(0.12, 0.03, sat));
		col = mix(col, tt.rgb, ta);
		rough = mix(rough, tr, ta);
	}
	rough = mix(rough, 0.22, wet_band);
	rough = mix(rough, 0.86, shoreMix * 0.5);

	// close-up procedural micro grain (hides ground texture magnification blur)
	col *= 1.0 + ((n_micro - 0.5) * 0.62 + (n_micro2 - 0.5) * 0.46 + (n_micro3 - 0.5) * 0.30) * close;
	// ---------- lighting / cloud shadow ----------
	float cloud = cloud_cover(wpos);
	float csh = clamp(cloud_shadow.w * cloud, 0.0, 1.0);
	col *= (1.0 - 0.16 * csh) * mix(vec3(1.0), vec3(0.66, 0.74, 0.89), csh);
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = mix(0.22, 0.55, wet_band);
	// close-up micro normal bump (soil / gravel / grass tussocks)
	float m0 = texture(grain, wpos.xz * 1.7).r;
	float mx = texture(grain, (wpos.xz + vec2(0.045, 0.0)) * 1.7).r;
	float mz = texture(grain, (wpos.xz + vec2(0.0, 0.045)) * 1.7).r;
	wn = normalize(wn + vec3(-(mx - m0), 0.0, -(mz - m0)) * (4.2 * close * (1.0 - wet_band * 0.7)));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}
