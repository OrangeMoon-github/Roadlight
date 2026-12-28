shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Hand-painted planter container: wood slats, soil, stems & metal hoops in one mesh.
// UV.x = finish id (0 = painted wood/soil/stem, 1 = metal); COLOR supplies sRGB paint.
varying vec3 lp;
varying flat float finish;

float pb_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float pb_wash(vec2 q) {
	vec2 a = floor(q), b = fract(q);
	b = b * b * (3.0 - 2.0 * b);
	return mix(mix(pb_hash(a), pb_hash(a + vec2(1, 0)), b.x), mix(pb_hash(a + vec2(0, 1)), pb_hash(a + 1.0), b.x), b.y);
}

void vertex() {
	lp = VERTEX;
	finish = UV.x;
}

void fragment() {
	vec3 paint = pow(COLOR.rgb, vec3(2.2));
	float tooth = pb_wash(lp.xz * 8.0 + lp.y * 3.0) - 0.5;
	float broad = pb_wash(lp.xz * 1.7 + lp.y * 4.3) - 0.5;
	float grain = 1.0 + broad * 0.10 + tooth * 0.05;
	float rough = 0.78;
	float metal = 0.0;
	float glow = 0.0;
	if (finish > 0.5) {
		rough = 0.32 + tooth * 0.06;
		metal = 0.58;
		grain += 0.05 * sin((lp.y + lp.x) * 18.0);
	} else {
		grain += 0.08 * (pb_wash(vec2(lp.y * 34.0, atan(lp.z, lp.x) * 3.0 + broad)) - 0.5);
	}
	ALBEDO = paint * grain;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.45;
	EMISSION = paint * vec3(0.070, 0.074, 0.092) * grain;
}
