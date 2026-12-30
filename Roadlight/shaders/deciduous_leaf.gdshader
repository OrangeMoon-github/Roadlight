shader_type spatial;
global uniform float night_amount;
global uniform vec3 night_moon_dir;
global uniform vec3 night_moon_color;
global uniform vec3 night_sky_color;
render_mode cull_disabled, depth_draw_opaque;

uniform sampler2D leaf_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 leaf_tint : source_color = vec3(0.93, 0.97, 0.88);
uniform vec3 backlight_tint : source_color = vec3(0.86, 1.0, 0.68);
uniform float tree_height = 6.4;
uniform float wind_strength = 1.0;
uniform float flutter = 1.0;
uniform float lod_fade_start = 58.0;
uniform float lod_fade_end = 82.0;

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
varying vec3 crown_normal;
varying float lod_fade;
varying float wash;
varying float canopy_depth;

void vertex() {
	// Keep both faces on the same branch lighting field. Static bend matches bark.
	vec3 origin = MODEL_MATRIX[3].xyz;
	float phase = dot(origin.xz, vec2(0.37,0.53));
	float h = clamp(VERTEX.y / max(tree_height, 0.1), 0.0, 1.0);
	float bend = pow(h,1.55) * wind_strength;
	float wave = 0.5 + 0.5 * sin(phase+h*1.6);
	vec3 dir = normalize(vec3(0.72,0.,-0.62));
	VERTEX += dir * (0.015 + 0.054 * wave) * bend * 0.82;
	VERTEX += vec3(dir.z,0.,-dir.x) * sin(phase*1.4+h*4.) * 0.006 * bend;
	VERTEX.x += sin(phase + VERTEX.y*3.7) * flutter * 0.006 * bend;
	// Vertex normals are baked leaf-cluster spherical normals (VegetationArt _frond):
	// every leaf lobe uses an ellipsoid-gradient normal field so it lights as a soft ball.
	cloud_cov = cloud_cover_at(origin);
	crown_normal = MODELVIEW_NORMAL_MATRIX * NORMAL;
	canopy_depth = min(0.19,0.15 * length(MODEL_MATRIX[1].xyz)) * smoothstep(0.,0.48,h);
	// Dither crossfade with the distant billboard LOD (complementary mask in LOD shader).
	float lod_d = length(MODEL_MATRIX[3].xyz - CAMERA_POSITION_WORLD);
	lod_fade = 1.0 - smoothstep(lod_fade_start, lod_fade_end, lod_d);
}

void fragment() {
	float lod_n = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	if (lod_n > lod_fade) discard;
	vec4 leaf = texture(leaf_tex, UV);
	float lod = max(length(dFdx(UV)),length(dFdy(UV))) * 1536.0;
	ALPHA_SCISSOR_THRESHOLD = mix(0.45,0.25,smoothstep(2.,21.,lod));
	// A frond seen edge-on should break into dabs, not a stretched
	// line. Derivatives use the physical face, not the crown normal.
	vec3 face = cross(dFdx(VERTEX),dFdy(VERTEX));
	float facing = abs(dot(face,VIEW)) * inversesqrt(max(dot(face,face),1e-18));
	wash = smoothstep(0.21,0.54,leaf.g);
	ALPHA = leaf.a * mix(0.2+0.24*wash,1.0,smoothstep(.01,.17,facing));
	NORMAL = normalize(crown_normal);
	// Sample light a little nearer to the envelope of the cluster. Only
	// shading changes: the cutout and its cast shadow stay at the leaf.
	LIGHT_VERTEX += NORMAL * canopy_depth;
	vec3 paint = leaf.rgb * leaf_tint * COLOR.rgb;
	float cloud_shade = clamp(cloud_cov * cloud_shadow.w, 0.0, 1.0);
	paint *= mix(vec3(1.0), vec3(0.62, 0.68, 0.84), cloud_shade);
	ALBEDO = (paint * vec3(0.56,0.84,1.04) + vec3(0.001,0.018,0.045)) * mix(vec3(1.0), vec3(0.58, 0.70, 0.84), clamp(night_amount, 0.0, 1.0) * 0.72);
	// Translucent night fill: canopy leaves scatter moonlit sky (soft fill on top/rim) and
	// moonlight (through thin/gappy leaf patches) so crowns never collapse to dead black.
	vec3 nw_fill = normalize((INV_VIEW_MATRIX * vec4(normalize(NORMAL), 0.0)).xyz);
	vec3 md_fill = normalize(night_moon_dir);
	float wrap_m = clamp(dot(nw_fill, md_fill) * 0.5 + 0.5, 0.0, 1.0);
	float up_m = clamp(nw_fill.y * 0.5 + 0.5, 0.0, 1.0);
	float trans_m = 0.50 + 0.50 * wash;
	EMISSION = ALBEDO * night_amount * (night_sky_color * (0.35 + 0.65 * up_m)
		+ night_moon_color * (0.10 + 0.90 * pow(wrap_m, 1.5)) * trans_m) * 0.62;
	ROUGHNESS = 0.93;
	SPECULAR = 0.04;
}

void light() {
	float d = dot(NORMAL,LIGHT) + (wash-.5)*.27;
	float broad = smoothstep(-.24,.47,d);
	float tips = smoothstep(.41,.83,d);
	float through = pow(max(dot(-VIEW,LIGHT),0.),3.);
	float cloud_vis = 1.0 - 0.62 * clamp(cloud_cov * cloud_shadow.w, 0.0, 1.0);
	vec3 key = vec3(.11,.19,.22) + (vec3(.91,.43,.13)*broad + vec3(.64,.23,.04)*tips) * cloud_vis;
	key += backlight_tint*vec3(1.75,.92,.14)*through*(.46+wash) * cloud_vis;
	float nk = LIGHT_IS_DIRECTIONAL ? clamp(night_amount, 0.0, 1.0) : 0.0;
	// Directional sun/moon light seeps through the canopy: even canopy-shadowed leaves
	// receive a translucent fraction instead of going pitch black; local lamps stay occluded.
	float fill = LIGHT_IS_DIRECTIONAL ? 0.10 + 0.14*broad : 0.0;
	float sh_t = LIGHT_IS_DIRECTIONAL ? mix(mix(0.10, 0.26, nk), 1.0, ATTENUATION) : ATTENUATION;
	vec3 transmitted = mix(vec3(fill)*vec3(.54,.93,1.23),vec3(1.),sh_t);
	// Backlight/rim through thin leaves: cool silvery-blue for moon, warm-green for sun.
	vec3 back_col = mix(backlight_tint*vec3(1.75,.92,.14), vec3(0.62, 0.86, 1.32), nk * 0.82);
	key += back_col * through * (0.46 + wash) * cloud_vis * (1.0 + nk * 0.30);
	// Gap/dapple light: thin / brighter leaf patches transmit scattered moon/sun light.
	float gap = smoothstep(0.32, 0.86, wash);
	key += mix(backlight_tint*vec3(0.42,0.36,0.16), vec3(0.38, 0.56, 0.82), nk) * (0.10 + 0.26 * gap) * sh_t * cloud_vis * (1.0 + nk * 0.35);
	// Local lamps are toned down on foliage so warm street lamps don't turn leaves neon lime.
	float local_k = LIGHT_IS_DIRECTIONAL ? 1.0 : 0.40;
	vec3 local_tint = LIGHT_IS_DIRECTIONAL ? vec3(1.0) : vec3(1.10, 0.88, 0.58);
	DIFFUSE_LIGHT += key*LIGHT_COLOR*transmitted/PI*local_k*local_tint;
}
