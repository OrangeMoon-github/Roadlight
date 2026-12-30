shader_type spatial;
global uniform float night_amount;
// Terrain. COLOR carries masks, not colour: r = tall-grass corridor, g = bare
// earth, b = sand. Short grass, thatch, earth and sand are all built here from
// the shared noise, so the ground holds up at walking distance.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;
uniform vec3 cloud_sun = vec3(0.0, 1.0, 0.0);
uniform vec4 cloud_shadow = vec4(0.0002, 0.42, 1125.0, 0.5);
uniform vec2 cloud_wind = vec2(11.0, -7.0);
uniform float cloud_time = 0.0;
uniform float water_y = -2.6;

varying vec3 wpos;

// Cloud shadow: project along the sun to the cumulus deck and reuse the same
// shape lookup the sky shader marches through, so the shadows match the clouds.
float cloud_cover(vec3 p) {
	vec3 dir = normalize(cloud_sun);
	float t = (cloud_shadow.z - p.y) / max(dir.y, 0.15);
	vec2 q = (p.xz + dir.xz * t + cloud_wind * cloud_time) * cloud_shadow.x;
	float shape = textureLod(cloud_noise, q, 2.0).r * 0.72 + textureLod(cloud_noise, q * 3.7 + vec2(0.31, 0.77), 3.5).r * 0.56 - 0.12;
	return clamp((shape - (1.0 - cloud_shadow.y)) * 7.0, 0.0, 1.0) * smoothstep(0.0, 0.14, dir.y);
}


void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	float near = clamp(1.0 - dist / 55.0, 0.0, 1.0);
	float big = texture(grain, p * 0.017).r;
	float mid = texture(grain, p * 0.11).r;
	float fine = texture(grain, p * 0.83).r;
	float grit = texture(grain, p * 3.9).r;
	// New Zealand pasture: lush emerald greens with golden tussock drifts.
	vec3 grass = mix(vec3(0.03, 0.105, 0.04), vec3(0.13, 0.29, 0.085), smoothstep(0.3, 0.7, mid * 0.55 + big * 0.45));
	grass = mix(grass, vec3(0.45, 0.36, 0.14), smoothstep(0.55, 0.82, big) * 0.62);
	// Streaks that read as blades up close.
	float streak = texture(grain, vec2(p.x * 4.7 + p.y * 1.9, p.y * 0.8 - p.x * 0.5)).r;
	grass *= (0.72 + 0.4 * fine) * (1.0 + 0.45 * (streak - 0.5) * near);
	// Under the tall blades: thatch and soil, thinning back to grass with distance.
	float thatch = COLOR.r * (1.0 - smoothstep(26.0, 58.0, dist));
	vec3 litter = vec3(0.055, 0.075, 0.035) * (0.6 + 0.9 * fine);
	vec3 c = mix(grass, litter, 0.55 * thatch);
	// Dry tussock patches / shingle straight wash with grey pebbles.
	float peb = smoothstep(0.7, 0.76, grit) * near;
	vec3 earth = mix(vec3(0.17, 0.145, 0.075), vec3(0.37, 0.30, 0.15), mid) * (0.75 + 0.5 * fine);
	earth = mix(earth, vec3(0.43, 0.42, 0.37) * (0.7 + 0.6 * grit), peb * 0.82);
	c = mix(c, earth, COLOR.g);
	// Greywacke pebble shore, with a dark wet band at the glacial lake waterline.
	float rip = sin((p.x * 0.9 + p.y * 2.7) * 5.5 + mid * 9.0 + big * 13.0) * 0.5 + 0.5;
	vec3 sand = mix(vec3(0.39, 0.39, 0.36), vec3(0.60, 0.59, 0.54), mid);
	sand *= 0.86 + 0.2 * rip * near + 0.2 * (fine - 0.5) + 0.12 * (grit - 0.5);
	float wet = 1.0 - smoothstep(0.0, 0.55, wpos.y - water_y);
	sand *= mix(1.0, 0.48, wet);
	sand = mix(sand, vec3(0.30, 0.30, 0.28) * (0.7 + 0.6 * grit), smoothstep(0.8, 0.86, grit) * 0.75);
	c = mix(c, sand, COLOR.b);
	// The cloud dims the ground as a whole; the blades cut only their direct light.
	float csh = clamp(cloud_shadow.w * cloud_cover(wpos), 0.0, 1.0);
	ALBEDO = c * (1.0 - 0.55 * csh) * mix(vec3(1.0), vec3(0.68, 0.76, 0.90), csh * 0.7) * mix(vec3(1.0), vec3(0.58, 0.70, 0.84), clamp(night_amount, 0.0, 1.0) * 0.72);
	float rough = mix(0.93, 0.9, COLOR.g);
	rough = mix(rough, mix(0.84, 0.22, wet), COLOR.b);
	ROUGHNESS = rough;
	float h = fine * 0.6 + grit * 0.35 * near + streak * 0.5 * (1.0 - COLOR.b) + rip * 0.5 * COLOR.b * near + peb * 1.2;
	// Perturb the normal from the height value. Built-ins such as VERTEX are only
	// visible inside the entry functions, so this cannot live in a helper.
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(abs(det) * NORMAL - 0.02 * near * grad);
}
