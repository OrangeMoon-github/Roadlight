shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Wind-driven cloth banner for Lakeside South Quay street lamp flags.
// Top edge is pinned to the rigid gold cross-bar; the lower cloth billows and ripples gently.
uniform sampler2D flag_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float wind_strength = 1.0;
uniform float wave_speed = 1.0;
uniform vec3 sky_bounce = vec3(0.080, 0.083, 0.100);

varying vec2 fuv;

float cloth_z(vec2 uv, float t, float phase, float gust) {
	float w = pow(clamp(uv.y, 0.0, 1.0), 1.22);
	float s1 = sin(t * 1.05 + phase + uv.x * 0.9);
	float s2 = sin(t * 1.72 + phase * 1.35 + uv.y * 2.6 + uv.x * 1.4);
	float s3 = sin(t * 2.75 + uv.y * 6.4 - uv.x * 2.1 + phase * 0.7);
	float s4 = sin(t * 0.48 + phase * 0.6 + uv.y * 1.1);
	return (s1 * 0.085 + s2 * 0.034 + s3 * 0.016 + s4 * 0.028) * w * gust;
}

void vertex() {
	fuv = UV;
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float phase = origin.z * 0.63 + origin.x * 0.37;
	float t = TIME * wave_speed;
	float gust = 0.72 + 0.28 * sin(t * 0.43 + phase * 0.5);
	float w = pow(clamp(UV.y, 0.0, 1.0), 1.22);
	float dz = cloth_z(UV, t, phase, gust) * wind_strength;
	// small lateral flutter and a slight billow lift on the free lower edge
	float dx = sin(t * 0.82 + phase * 1.7 + UV.y * 1.7) * 0.020 * w * w * wind_strength;
	float dy = abs(dz) * 0.09 + sin(t * 1.3 + phase + UV.y * 3.1) * 0.008 * w * wind_strength;
	VERTEX.z += dz;
	VERTEX.x += dx;
	VERTEX.y += dy;
	// analytic normal from finite differences of the cloth surface
	float z0 = cloth_z(UV, t, phase, gust) * wind_strength;
	float zx = cloth_z(UV + vec2(0.04, 0.0), t, phase, gust) * wind_strength;
	float zy = cloth_z(UV + vec2(0.0, 0.04), t, phase, gust) * wind_strength;
	float dzdx = (zx - z0) / (0.04 * 0.98);
	float dzdy = (zy - z0) / (0.04 * 1.79);
	NORMAL = normalize(vec3(-dzdx, -dzdy, 1.0));
}

void fragment() {
	vec2 uv = fuv;
	// keep the printed W / LAKE artwork readable from both sides of the banner.
	// Mesh winding makes +Z the back-facing side, so FRONT_FACING is the -Z side and needs the flip.
	if (FRONT_FACING) uv.x = 1.0 - uv.x;
	vec3 tex = texture(flag_tex, uv).rgb;
	// fine woven cloth micro-shading
	vec2 wq = uv * vec2(190.0, 348.0);
	float weave = 0.5 + 0.5 * sin(wq.x * 3.14159) * sin(wq.y * 3.14159);
	vec3 c = tex * (0.972 + 0.050 * weave);
	ALBEDO = c;
	ROUGHNESS = 0.86;
	SPECULAR = 0.32;
	METALLIC = 0.0;
	if (FRONT_FACING) NORMAL = -NORMAL;
	// thin fabric lets a little warm sun through when backlit
	BACKLIGHT = c * vec3(0.30, 0.26, 0.20);
	// restrained quay-style sky bounce so the flag matches the painted town at rest
	EMISSION = c * sky_bounce;
}
