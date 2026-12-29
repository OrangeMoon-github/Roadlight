shader_type spatial;
// Hand-painted flat paved surfaces (plaza tiles, stone pavers, sidewalks, aprons) with real PBR depth:
// world-space XZ sampling + height parallax + strong bevel normals + cavity AO + varied matte roughness,
// while keeping the low-contrast gouache palette and shared painted swathes / cloud shadows.
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ao_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D height_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 uv_scale = vec2(0.28, 0.28);
uniform vec3 tint : source_color = vec3(1.0);
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;
uniform float rough_bias : hint_range(-0.2, 0.2) = 0.0;
uniform float swath_strength : hint_range(0.0, 0.3) = 0.05;
uniform float ao_strength : hint_range(0.0, 1.0) = 0.9;
uniform float ao_bake : hint_range(0.0, 1.0) = 0.30;
uniform float parallax_world : hint_range(0.0, 0.12) = 0.022;
uniform float height_mid : hint_range(0.0, 1.0) = 0.52;
uniform float specular_amount : hint_range(0.0, 1.0) = 0.27;
uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;
uniform vec3 cloud_sun = vec3(0.45, 0.62, 0.35);
uniform vec4 cloud_shadow = vec4(0.00009, 0.37, 1125.0, 0.72);
uniform vec2 cloud_wind = vec2(11.0, -7.0);
uniform float cloud_time = 0.0;
varying vec3 wpos;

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
	vec2 uv = wpos.xz * uv_scale;
	// parallax: recessed joints shift away from the camera, raised tile faces sit proud
	vec2 vd = CAMERA_POSITION_WORLD.xz - wpos.xz;
	float vl = length(vd);
	vec2 view_xz = vl > 0.001 ? vd / vl : vec2(0.0);
	float h0 = texture(height_tex, uv).r;
	vec2 uv_p = uv - view_xz * ((h0 - height_mid) * parallax_world) * uv_scale;
	vec3 c = texture(albedo_tex, uv_p).rgb * tint;
	float ao = texture(ao_tex, uv_p).r;
	c *= mix(1.0, ao, ao_bake);
	// shared hand-painted light swathes across all paved areas
	float sw = sin(wpos.x * 0.052 + wpos.z * 0.034 + sin(wpos.z * 0.021 + 1.3) * 1.5) * 0.5 + 0.5;
	float sw2 = sin(wpos.x * 0.11 - wpos.z * 0.071 + 2.2) * 0.5 + 0.5;
	float ss = clamp(swath_strength * 8.0, 0.0, 0.5);
	c *= mix(vec3(1.0), mix(vec3(0.975, 0.982, 0.978), vec3(1.025, 1.018, 0.990), sw), ss);
	c *= mix(vec3(1.0), mix(vec3(0.992, 0.995, 0.995), vec3(1.008, 1.002, 0.990), sw2), ss);
	float csh = clamp(cloud_shadow.w * cloud_cover(wpos), 0.0, 1.0);
	c *= 1.0 - 0.18 * csh;
	c *= mix(vec3(1.0), vec3(0.68, 0.76, 0.91), csh * 0.85);
	ALBEDO = c;
	ROUGHNESS = clamp(texture(rough_tex, uv_p).r + rough_bias, 0.35, 1.0);
	METALLIC = 0.0;
	SPECULAR = specular_amount;
	AO = clamp(mix(1.0, ao, ao_strength), 0.0, 1.0);
	AO_LIGHT_AFFECT = 0.55;
	vec3 nm = texture(normal_tex, uv_p).rgb * 2.0 - 1.0;
	vec3 nw = normalize(vec3(nm.x * normal_strength, 1.0, nm.y * normal_strength));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
}
