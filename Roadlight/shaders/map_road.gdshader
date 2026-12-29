shader_type spatial;
render_mode cull_disabled;
// Hand-painted road ribbons with real PBR relief: painted asphalt / gravel / dirt textures with
// strength-tuned normal maps, cavity AO, varied roughness & painted specular, soft shoulders,
// hand-painted lane lines and shared cloud shadows. UV.x across road, UV.y along distance (m).
uniform int mode = 0; // 0 highway, 1 sealed secondary, 2 gravel, 3 4wd, 4 trail, 5 junction asphalt patch
uniform vec3 base_tint : source_color = vec3(1.0);
uniform sampler2D asphalt_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_rough : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_ao : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_height : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_rough : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_ao : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_rough : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_ao : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float asphalt_uv_scale = 0.27;
uniform float gravel_uv_scale = 0.33;
uniform float dirt_uv_scale = 0.30;
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;
uniform vec3 cloud_sun = vec3(0.0, 1.0, 0.0);
uniform vec4 cloud_shadow = vec4(0.0002, 0.42, 1125.0, 0.5);
uniform vec2 cloud_wind = vec2(11.0, -7.0);
uniform float cloud_time = 0.0;
varying vec2 ruv;
varying vec3 wpos;

float cloud_cover(vec3 p) {
	vec3 dir = normalize(cloud_sun);
	float t = (cloud_shadow.z - p.y) / max(dir.y, 0.15);
	vec2 q = (p.xz + dir.xz * t + cloud_wind * cloud_time) * cloud_shadow.x;
	float shape = textureLod(cloud_noise, q, 2.0).r * 0.72 + textureLod(cloud_noise, q * 3.7 + vec2(0.31, 0.77), 3.5).r * 0.56 - 0.12;
	return clamp((shape - (1.0 - cloud_shadow.y)) * 7.0, 0.0, 1.0) * smoothstep(0.0, 0.14, dir.y);
}

void vertex() {
	ruv = UV;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float u = ruv.x;
	float along = ruv.y;
	float edge = min(u, 1.0 - u);
	vec3 c;
	float rough;
	float ao;
	vec2 nm = vec2(0.0);
	float nm_str = 0.6;
	float mask_a = texture(grain, wpos.xz * 0.11).r;
	float mask_b = texture(grain, wpos.xz * 0.62).r;
	float mask_c = texture(grain, wpos.xz * 1.9).r;
	if (mode <= 1 || mode == 5) {
		// ---- Painted asphalt (highway / sealed town street / junction) ----
		vec2 uv_a = wpos.xz * asphalt_uv_scale;
		vec2 uv_g = wpos.xz * gravel_uv_scale;
		c = texture(asphalt_albedo, uv_a).rgb;
		rough = texture(asphalt_rough, uv_a).r;
		ao = texture(asphalt_ao, uv_a).r;
		nm = texture(asphalt_normal, uv_a).rg * 2.0 - 1.0;
		nm_str = 0.50 * normal_strength;
		// soft painted wheel-wear bands (slightly darker & smoother)
		float track_l = exp(-pow((u - 0.255) / 0.085, 2.0));
		float track_r = exp(-pow((u - 0.745) / 0.085, 2.0));
		float track = track_l + track_r;
		c *= 1.0 - 0.025 * track * (0.65 + 0.55 * mask_a);
		rough -= 0.012 * track;
		if (mode == 1) c *= vec3(1.07, 1.02, 0.94);
		// dusty painted-gravel shoulder blended into the asphalt edge
		float shoulder = 1.0 - smoothstep(0.012, 0.072, edge + 0.015 * (mask_a - 0.5));
		vec3 g = texture(gravel_albedo, uv_g).rgb * vec3(0.96, 0.96, 0.94);
		float gr = texture(gravel_rough, uv_g).r;
		float gao = texture(gravel_ao, uv_g).r;
		vec2 gn = texture(gravel_normal, uv_g).rg * 2.0 - 1.0;
		c = mix(c, g, shoulder * 0.78);
		rough = mix(rough, gr, shoulder);
		ao = mix(ao, gao, shoulder);
		nm = mix(nm, gn, shoulder);
		// hand-painted cream lane markings with soft worn breaks and slightly glossier paint
		float line_a = 0.0;
		if (mode == 0) {
			float edge_line = 1.0 - smoothstep(0.032, 0.055, edge);
			float centre = 1.0 - smoothstep(0.022, 0.042, abs(u - 0.5));
			float dash = step(0.50, fract(along * 0.082 + 0.12));
			line_a = max(edge_line, centre * dash);
		} else if (mode == 1) {
			line_a = 1.0 - smoothstep(0.038, 0.064, edge);
		}
		float wear_paint = smoothstep(0.26, 0.78, mask_b * 0.55 + mask_c * 0.45);
		line_a *= 0.68 + 0.32 * wear_paint;
		line_a *= 1.0 - shoulder;
		vec3 paint = vec3(0.86, 0.81, 0.68) * (0.94 + 0.10 * mask_c);
		c = mix(c, paint, line_a * 0.90);
		rough = mix(rough, 0.78, line_a * 0.9);
		nm *= 1.0 - line_a * 0.6;
		c *= 1.0 + 0.012 * (mask_c - 0.5);
	} else if (mode == 2) {
		// ---- Painted gravel back-country road ----
		vec2 uv_g = wpos.xz * gravel_uv_scale;
		c = texture(gravel_albedo, uv_g).rgb;
		rough = texture(gravel_rough, uv_g).r;
		ao = texture(gravel_ao, uv_g).r;
		nm = texture(gravel_normal, uv_g).rg * 2.0 - 1.0;
		nm_str = 0.44 * normal_strength;
		float rut = exp(-pow((u - 0.25) / 0.085, 2.0)) + exp(-pow((u - 0.75) / 0.085, 2.0));
		c *= 1.0 - 0.045 * rut * (0.7 + 0.45 * mask_a);
		rough -= 0.05 * rut;
		float grassy = smoothstep(0.34, 0.49, abs(u - 0.5) + 0.04 * (mask_a - 0.5));
		vec3 gc = mix(vec3(0.075, 0.16, 0.045), vec3(0.20, 0.31, 0.095), mask_b);
		gc *= 0.9 + 0.2 * mask_c;
		c = mix(c, gc, grassy * 0.62);
		rough = mix(rough, 0.90, grassy);
		nm *= 1.0 - grassy * 0.5;
	} else if (mode == 3) {
		// ---- Painted dirt 4WD track ----
		vec2 uv_d = wpos.xz * dirt_uv_scale;
		c = texture(dirt_albedo, uv_d).rgb;
		rough = texture(dirt_rough, uv_d).r;
		ao = texture(dirt_ao, uv_d).r;
		nm = texture(dirt_normal, uv_d).rg * 2.0 - 1.0;
		nm_str = 0.78 * normal_strength;
		float rut = exp(-pow((u - 0.26) / 0.085, 2.0)) + exp(-pow((u - 0.74) / 0.085, 2.0));
		c *= 1.0 - 0.055 * rut * (0.7 + 0.5 * mask_a);
		rough -= 0.06 * rut;
		float grassy = smoothstep(0.32, 0.48, abs(u - 0.5) + 0.045 * (mask_a - 0.5));
		vec3 gc = mix(vec3(0.08, 0.16, 0.045), vec3(0.21, 0.31, 0.10), mask_b);
		c = mix(c, gc, grassy * 0.66);
		rough = mix(rough, 0.91, grassy);
		nm *= 1.0 - grassy * 0.5;
	} else {
		// ---- Painted walking trail: worn dirt with grassy edges ----
		vec2 uv_d = wpos.xz * dirt_uv_scale;
		c = texture(dirt_albedo, uv_d).rgb * 1.03;
		rough = texture(dirt_rough, uv_d).r;
		ao = texture(dirt_ao, uv_d).r;
		nm = texture(dirt_normal, uv_d).rg * 2.0 - 1.0;
		nm_str = 0.72 * normal_strength;
		float grassy = smoothstep(0.23, 0.47, abs(u - 0.5) + 0.07 * (mask_a - 0.5));
		vec3 gc = mix(vec3(0.08, 0.17, 0.045), vec3(0.22, 0.32, 0.10), mask_b);
		gc *= 0.9 + 0.2 * mask_c;
		c = mix(c, gc, grassy * 0.78);
		rough = mix(rough, 0.91, grassy);
		nm *= 1.0 - grassy * 0.5;
	}
	float cover = cloud_cover(wpos);
	float csh = clamp(cloud_shadow.w * cover, 0.0, 1.0);
	c *= base_tint * (1.0 - 0.16 * csh) * mix(vec3(1.0), vec3(0.65, 0.73, 0.89), csh);
	ALBEDO = c;
	ROUGHNESS = clamp(rough, 0.62, 0.99);
	SPECULAR = 0.22;
	METALLIC = 0.0;
	AO = clamp(ao, 0.0, 1.0);
	AO_LIGHT_AFFECT = 0.25;
	vec3 n_w = normalize(vec3(nm.x * nm_str, 1.0, nm.y * nm_str));
	NORMAL = normalize((VIEW_MATRIX * vec4(n_w, 0.0)).xyz);
}
