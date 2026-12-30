shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
// Terrain-following cloud shadow decal mesh. Terrain3D renders the landscape with its own
// shader, so this lightweight world-space grid just above the terrain samples the shared cloud
// weather field (per vertex, cloud patches are kilometres wide) and alpha-blends a cool cloud
// shadow tint onto terrain/lawn decals. Grass blades, roads, buildings and trees are closer to
// the camera and stay un-darkened here (they receive cloud shading in their own shaders).
uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;
uniform vec4 cloud_shadow = vec4(0.000052, 0.40, 2250.0, 0.72);
uniform vec2 cloud_wind = vec2(11.0, -7.0);
uniform float cloud_time = 0.0;
uniform vec3 cloud_sun = vec3(0.45, 0.62, 0.35);
uniform float strength = 0.46;
uniform float night_dark : hint_range(0.0, 1.0) = 0.0;
uniform vec3 shade_color : source_color = vec3(0.06, 0.08, 0.13);
varying float cloud_cov;

float cloud_cover_at(vec3 p) {
	vec3 dir = normalize(cloud_sun);
	float t = (cloud_shadow.z - p.y) / max(dir.y, 0.15);
	vec2 q = (p.xz + dir.xz * t + cloud_wind * cloud_time) * cloud_shadow.x;
	float shape = textureLod(cloud_noise, q, 2.0).r * 0.72 + textureLod(cloud_noise, q * 3.7 + vec2(0.31, 0.77), 3.5).r * 0.56 - 0.12;
	return clamp((shape - (1.0 - cloud_shadow.y)) * 6.0, 0.0, 1.0) * smoothstep(0.0, 0.14, dir.y);
}

void vertex() {
	cloud_cov = cloud_cover_at(VERTEX);
}

void fragment() {
	float sh = clamp(cloud_cov * cloud_shadow.w, 0.0, 1.0);
	// Night: a subtle deep-navy darkening over the Terrain3D meadow keeps night grass grounded,
	// while nearby 3D grass blades and foliage are tinted via the global night_amount uniform.
	float nd = clamp(night_dark, 0.0, 1.0) * 0.24;
	ALBEDO = shade_color;
	ALPHA = clamp(max(sh * strength, nd), 0.0, 0.72);
	if (ALPHA < 0.004) discard;
}
