shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Soft cloth material with seam-free triplanar weave/quilt/knit textures, triplanar
// normal relief, cloth fuzz rim and gentle backlight scatter.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tex_scale = 2.4;      // texture repeats per metre
uniform float normal_depth = 0.75;
uniform float roughness = 0.94;
uniform float fuzz = 0.28;
uniform float ao_strength = 0.10;
uniform vec3 tint : source_color = vec3(1.0);

varying vec3 v_pos;
varying vec3 v_obj_n;

void vertex() {
	v_pos = VERTEX;
	v_obj_n = NORMAL;
}

void fragment() {
	vec3 n = normalize(v_obj_n);
	vec3 bw = pow(abs(n), vec3(6.0));
	bw /= max(dot(bw, vec3(1.0)), 1e-4);
	vec2 uvx = v_pos.zy * tex_scale;
	vec2 uvy = v_pos.xz * tex_scale;
	vec2 uvz = v_pos.xy * tex_scale;
	vec3 ax = texture(albedo_tex, uvx).rgb;
	vec3 ay = texture(albedo_tex, uvy).rgb;
	vec3 az = texture(albedo_tex, uvz).rgb;
	vec3 tx = ax * bw.x + ay * bw.y + az * bw.z;
	ALBEDO = tx * tint;
	ROUGHNESS = roughness;
	METALLIC = 0.0;
	SPECULAR = 0.20;
	// triplanar normal relief (per-object tangent axes)
	vec3 mx = texture(normal_tex, uvx).rgb * 2.0 - 1.0;
	vec3 my = texture(normal_tex, uvy).rgb * 2.0 - 1.0;
	vec3 mz = texture(normal_tex, uvz).rgb * 2.0 - 1.0;
	float nd = normal_depth * 0.85;
	vec3 px = normalize(vec3(n.x, n.y + mx.y * nd, n.z + mx.x * nd));
	vec3 py = normalize(vec3(n.x + my.x * nd, n.y, n.z + my.y * nd));
	vec3 pz = normalize(vec3(n.x + mz.x * nd, n.y + mz.y * nd, n.z));
	vec3 pn = normalize(px * bw.x + py * bw.y + pz * bw.z);
	vec3 wn = normalize(mat3(MODEL_MATRIX) * pn);
	NORMAL = normalize(mat3(VIEW_MATRIX) * wn);
	RIM = fuzz;
	RIM_TINT = 0.58;
	BACKLIGHT = vec3(0.085, 0.08, 0.07);
	float l = dot(tx, vec3(0.299, 0.587, 0.114));
	AO = mix(1.0 - ao_strength, 1.0, smoothstep(0.20, 0.70, l));
}
