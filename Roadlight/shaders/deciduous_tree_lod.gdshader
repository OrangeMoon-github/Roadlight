shader_type spatial;
global uniform float night_amount;
global uniform vec3 night_moon_dir;
global uniform vec3 night_moon_color;
global uniform vec3 night_sky_color;
render_mode cull_disabled, depth_draw_opaque;
// Distant Y-billboard LOD for our 3D trees (baked from the current meshes into an albedo/alpha atlas).
// Single camera-facing quad (no crossed-plane overdraw/wing silhouette), edge-bled atlas RGB (no dark
// mip halo), soft spherical canopy normal + near-matching foliage light, and a complementary dither
// crossfade with the 3D tree shaders so near/far LOD transitions dissolve naturally without popping.
uniform sampler2D lod_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float lod_fade_start = 58.0;
uniform float lod_fade_end = 82.0;
uniform float alpha_cut = 0.32;
uniform vec3 canopy_tint = vec3(1.0, 1.0, 1.0);

uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;
uniform vec4 cloud_shadow = vec4(0.000052, 0.40, 2250.0, 0.72);
uniform vec2 cloud_wind = vec2(11.0, -7.0);
uniform float cloud_time = 0.0;
uniform vec3 cloud_sun = vec3(0.45, 0.62, 0.35);
varying float cloud_cov;
float cloud_cover_at(vec3 p) {
	vec3 dir = normalize(cloud_sun);
	float t = (cloud_shadow.z - p.y) / max(dir.y, 0.15);
	vec2 q = (p.xz + dir.xz * t + cloud_wind * cloud_time) * cloud_shadow.x;
	float shape = textureLod(cloud_noise, q, 2.0).r * 0.72 + textureLod(cloud_noise, q * 3.7 + vec2(0.31, 0.77), 3.5).r * 0.56 - 0.12;
	return clamp((shape - (1.0 - cloud_shadow.y)) * 6.0, 0.0, 1.0) * smoothstep(0.0, 0.14, dir.y);
}
varying vec3 wpos;
varying vec3 wcenter;
varying float wscale;
varying float lod_fade;

float dither_noise(vec2 fc) {
	return fract(52.9829189 * fract(dot(fc, vec2(0.06711056, 0.00583715))));
}

void vertex() {
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	cloud_cov = cloud_cover_at(origin);
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	float lx = VERTEX.x;
	float ly = VERTEX.y;
	vec3 right = normalize((INV_VIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
	right.y = 0.0;
	if (length(right) < 0.001) right = vec3(1.0, 0.0, 0.0);
	right = normalize(right);
	vec3 up = vec3(0.0, 1.0, 0.0);
	vec3 fwd = normalize(cross(right, up));
	wpos = origin + right * (lx * sx) + up * (ly * sy);
	wcenter = origin + up * (4.0 * sy);
	wscale = sx;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right, 0.0), vec4(up, 0.0), vec4(fwd, 0.0), vec4(origin, 1.0));
	VERTEX = vec3(lx * sx, ly * sy, 0.0);
	float cam_d = length(origin - CAMERA_POSITION_WORLD);
	lod_fade = 1.0 - smoothstep(lod_fade_start, lod_fade_end, cam_d);
}

void fragment() {
	// Complement of the 3D foliage shader: near keeps where noise <= lod_fade, LOD keeps where >.
	if (dither_noise(FRAGCOORD.xy) <= lod_fade) discard;
	vec4 tx = texture(lod_tex, UV);
	ALPHA = tx.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	float cloud_shade = clamp(cloud_cov * cloud_shadow.w, 0.0, 1.0);
	ALBEDO = tx.rgb * canopy_tint * mix(vec3(1.0), vec3(0.62, 0.68, 0.84), cloud_shade) * mix(vec3(1.0), vec3(0.58, 0.70, 0.84), clamp(night_amount, 0.0, 1.0) * 0.72);
	ROUGHNESS = 0.93;
	METALLIC = 0.0;
	SPECULAR = 0.04;
	// Soft spherical canopy normal field in view space, biased upward and clamped away from the
	// extreme sideways normals that used to darken the whole silhouette rim.
	vec3 cam_right = normalize((INV_VIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
	vec3 cam_up = normalize((INV_VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec3 d = wpos - wcenter;
	float rad = max(2.25 * wscale, 0.3);
	float sx = clamp(dot(d, cam_right) / rad, -1.0, 1.0);
	float sy = clamp(dot(d, cam_up) / rad, -1.0, 1.0);
	float nz = sqrt(max(0.24, 1.02 - 0.52 * sx * sx - 0.36 * sy * sy));
	NORMAL = normalize(vec3(sx * 0.58, sy * 0.34 + 0.42, nz * 0.86));
	// Matching night translucent fill for distant canopies (sky dome + wrapped moonlight).
	vec3 nw_fill = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 md_fill = normalize(night_moon_dir);
	float wrap_m = clamp(dot(nw_fill, md_fill) * 0.5 + 0.5, 0.0, 1.0);
	float up_m = clamp(nw_fill.y * 0.5 + 0.5, 0.0, 1.0);
	float trans_m = 0.50 + 0.50 * clamp(tx.g * 1.8, 0.0, 1.0);
	EMISSION = ALBEDO * night_amount * (night_sky_color * (0.35 + 0.65 * up_m)
		+ night_moon_color * (0.10 + 0.90 * pow(wrap_m, 1.5)) * trans_m) * 0.62;
}

void light() {
	// Matches the near leaf cluster custom light: broad soft sun + tip glow + warm backlight +
	// directional sky fill carried through ATTENUATION so the shadow side never turns into a dark rim.
	vec3 n = normalize(NORMAL);
	float d = dot(n, LIGHT);
	float broad = smoothstep(-0.24, 0.47, d);
	float tips = smoothstep(0.41, 0.83, d);
	float through = pow(max(dot(-VIEW, LIGHT), 0.0), 3.0);
	float cloud_vis = 1.0 - 0.60 * clamp(cloud_cov * cloud_shadow.w, 0.0, 1.0);
	vec3 key = vec3(0.11, 0.19, 0.22) + (vec3(0.91, 0.43, 0.13) * broad + vec3(0.64, 0.23, 0.04) * tips) * cloud_vis;
	key += vec3(0.86, 1.0, 0.68) * vec3(1.75, 0.92, 0.14) * through * (0.46 + 0.5) * cloud_vis;
	float nk = LIGHT_IS_DIRECTIONAL ? clamp(night_amount, 0.0, 1.0) : 0.0;
	float fill = LIGHT_IS_DIRECTIONAL ? 0.10 + 0.14 * broad : 0.0;
	float sh_t = LIGHT_IS_DIRECTIONAL ? mix(mix(0.10, 0.26, nk), 1.0, ATTENUATION) : ATTENUATION;
	vec3 transmitted = mix(vec3(fill) * vec3(0.54, 0.93, 1.23), vec3(1.0), sh_t);
	vec3 back_col = mix(vec3(0.86, 1.0, 0.68) * vec3(1.75, 0.92, 0.14), vec3(0.62, 0.86, 1.32), nk * 0.82);
	key += back_col * through * 0.96 * cloud_vis * (1.0 + nk * 0.30);
	key += mix(vec3(0.42, 0.36, 0.16), vec3(0.38, 0.56, 0.82), nk) * (0.10 + 0.26 * 0.55) * sh_t * cloud_vis * (1.0 + nk * 0.35);
	float local_k = LIGHT_IS_DIRECTIONAL ? 1.0 : 0.46;
	vec3 local_tint = LIGHT_IS_DIRECTIONAL ? vec3(1.0) : vec3(1.10, 0.88, 0.58);
	DIFFUSE_LIGHT += key * LIGHT_COLOR * transmitted / PI * local_k * local_tint;
	vec3 hv = normalize(LIGHT + VIEW);
	float nh = max(dot(n, hv), 0.0);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * pow(nh, 12.0) * 0.025 * vec3(1.04, 1.02, 0.82) * cloud_vis * local_k;
}
