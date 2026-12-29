shader_type spatial;
// Asphalt highway: aggregate, polished wheel paths, worn paint and a
// gravel shoulder. COLOR carries the paint colour; a red channel above 0.79
// marks the painted strips.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;
uniform vec3 cloud_sun = vec3(0.0, 1.0, 0.0);
uniform vec4 cloud_shadow = vec4(0.0002, 0.42, 1125.0, 0.5);
uniform vec2 cloud_wind = vec2(11.0, -7.0);
uniform float cloud_time = 0.0;

varying vec2 road;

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
	road = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float edge = abs(road.x);
	float dist = length(road - CAMERA_POSITION_WORLD.xz);
	float near = clamp(1.0 - dist / 45.0, 0.0, 1.0);
	float stone = texture(grain, road * 1.71).r;
	float grit = texture(grain, road * 6.1).r;
	float wear = texture(grain, road * 0.22).r;
	float patches = texture(grain, road * vec2(0.061, 0.038)).r;
	float shoulder = smoothstep(7.17, 7.20, edge);
	float stripe = step(0.79, COLOR.r) * (1.0 - shoulder);
	// New Zealand rural highway: solid white edge lines + dashed white centre line.
	float centre_band = 1.0 - smoothstep(0.14, 0.24, edge);
	float dash = step(0.54, fract(road.y * 0.16 + 0.17));
	stripe *= mix(1.0, dash, centre_band);
	float track = 1.0 - smoothstep(0.12, 0.67, abs(abs(edge - 2.5) - 0.92) + 0.13 * (wear - 0.5));
	float chip = smoothstep(0.22, 0.45, stone + 0.3 * (wear - 0.5));
	vec3 pavement = vec3(0.105, 0.128, 0.142) * (0.68 + 0.46 * stone + 0.18 * wear + 0.16 * (patches - 0.5) - 0.105 * track);
	pavement *= 0.9 + 0.2 * (grit - 0.5) * near;
	// Dust drifts in from the verge and settles along the edges.
	pavement = mix(pavement, vec3(0.30, 0.31, 0.27), 0.28 * smoothstep(6.0, 7.25, edge + 0.8 * (wear - 0.5)));
	vec3 paint = pow(COLOR.rgb, vec3(2.2)) * (0.68 + 0.48 * stone);
	paint = mix(pavement, paint, 0.35 + 0.65 * chip);
	vec3 asphalt = mix(pavement, paint, stripe);
	// Shoulder: sandy gravel with loose stones and a few dark, damp patches.
	float peb = smoothstep(0.68, 0.75, texture(grain, road * 2.7).r);
	// Greywacke gravel shoulder (cool grey shingle, not desert sand).
	vec3 gravel = vec3(0.31, 0.31, 0.28) * (0.72 + 0.5 * stone);
	gravel = mix(gravel, vec3(0.50, 0.49, 0.44) * (0.65 + 0.7 * grit), peb * 0.85);
	gravel *= 1.0 - 0.3 * smoothstep(0.55, 0.78, wear);
	ALBEDO = mix(asphalt, gravel, shoulder) * (1.0 - 0.6 * cloud_shadow.w * cloud_cover(vec3(road.x, 0.0, road.y)));
	ROUGHNESS = mix(0.91 - 0.1 * track - 0.2 * stripe * chip + 0.12 * (stone - 0.5), 0.95 - 0.2 * peb, shoulder);
	float h = stone * 0.5 + grit * 0.3 * near + peb * shoulder * 1.4;
	// Perturb the normal from the height value. Built-ins such as VERTEX are only
	// visible inside the entry functions, so this cannot live in a helper.
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(abs(det) * NORMAL - 0.012 * near * grad);
}
