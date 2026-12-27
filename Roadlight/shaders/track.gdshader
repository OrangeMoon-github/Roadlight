shader_type spatial;
render_mode cull_disabled;
// Gravel back-country track: wheel ruts, greywacke grit and grassy edges.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 wpos;
varying vec2 tuv;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tuv = UV;
}
void fragment() {
	float fine = texture(grain, wpos.xz * 2.7).r;
	float mid = texture(grain, wpos.xz * 0.31).r;
	vec3 gravel = mix(vec3(0.255, 0.248, 0.222), vec3(0.52, 0.50, 0.435), clamp(mid * 0.55 + fine * 0.45, 0.0, 1.0));
	float rut = exp(-pow((tuv.x - 0.22) / 0.085, 2.0)) + exp(-pow((tuv.x - 0.78) / 0.085, 2.0));
	gravel *= 1.0 - 0.17 * rut;
	float edge = smoothstep(0.38, 0.5, abs(tuv.x - 0.5));
	gravel = mix(gravel, vec3(0.25, 0.285, 0.165), edge * 0.48);
	ALBEDO = gravel;
	ROUGHNESS = 0.95;
}
