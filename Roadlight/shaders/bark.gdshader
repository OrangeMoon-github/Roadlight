shader_type spatial;
// Bark: ridges that run along the limb, dark furrows, moss low on the trunk.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;

varying vec3 wpos;
varying float base_y;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	base_y = MODEL_MATRIX[3].y;
}

void fragment() {
	float ridge = texture(grain, vec2(UV.x * 2.0, UV.y * 0.28)).r;
	float fine = texture(grain, vec2(UV.x * 5.0, UV.y * 1.3)).r;
	float furrow = 1.0 - smoothstep(0.3, 0.52, ridge);
	vec3 c = COLOR.rgb;
	c *= mix(1.3, 0.42, furrow) * (0.85 + 0.3 * fine);
	// Moss and lichen low on the trunk.
	float low = 1.0 - smoothstep(0.2, 1.7, wpos.y - base_y);
	float moss = low * smoothstep(0.45, 0.7, texture(grain, wpos.xz * 0.9 + vec2(wpos.y * 0.5)).r);
	c = mix(c, vec3(0.1, 0.16, 0.04), moss * 0.65);
	ALBEDO = c;
	ROUGHNESS = 0.93;
	float h = ridge * 0.7 + fine * 0.3;
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(abs(det) * NORMAL - 0.03 * grad);
}
