shader_type fog;
uniform float strength = 1.0;
uniform float drift = 0.0;

float hash(vec2 p) {
	vec3 a = fract(p.xyx * vec3(0.1031, 0.103, 0.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 u = fract(p);
	u = u * u * (3.0 - 2.0 * u);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	return 0.55 * noise(p) + 0.28 * noise(p * 2.35) + 0.12 * noise(p * 5.2) + 0.05 * noise(p * 12.0);
}

void fog() {
	// Moving low banks on the lake and under tree canopies. Keep the
	// centreline clear so the effect never fills the cab or hides cargo.
	vec3 p = WORLD_POSITION;
	float verge = smoothstep(4.6, 11.0, abs(p.x));
	float lake = 1.0 - smoothstep(-22.0, -10.0, p.x);
	vec2 q = p.xz + vec2(drift, drift * 0.31);
	// Warped fbm instead of plain sines: wisps tear and regroup as they drift.
	float warp = noise(q * 0.045 + vec2(3.7, 1.3));
	float bank = fbm(q * 0.085 + vec2(warp * 1.6, warp * 0.9));
	float base = mix(0.35, -2.35, lake);
	float falloff = 1.0 - smoothstep(0.0, mix(3.1, 1.95, lake) + bank * 2.0, p.y - base);
	float low = smoothstep(base - 1.4, base, p.y);
	DENSITY = strength * verge * low * falloff * (0.005 + 0.044 * bank * bank + lake * 0.012);
	ALBEDO = vec3(0.87, 0.94, 1.0);
}
