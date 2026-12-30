shader_type spatial;
global uniform float night_amount;
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
// Lush sunlit meadow blades, unified style: blades share one green-gold colour mass; individual
// blades separate mainly through sunlight reflection (directional glints) and warm translucency
// (backlit luminous tips), not through baked colour differences or outlines.
uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;
uniform vec3 cloud_sun = vec3(0.45, 0.62, 0.35);
uniform vec4 cloud_shadow = vec4(0.00009, 0.37, 1125.0, 0.72);
uniform vec2 cloud_wind = vec2(11.0, -7.0);
uniform float cloud_time = 0.0;
uniform vec2 grass_fade = vec2(29.5, 32.5);
uniform vec2 wind_dir = vec2(0.844, -0.537);
uniform float wind_strength = 1.0;
uniform vec4 bender0 = vec4(0.0);
uniform vec4 bender1 = vec4(0.0);
uniform vec4 bender2 = vec4(0.0);
uniform vec4 bender3 = vec4(0.0);
uniform float bender_s0 = 0.0;
uniform float bender_s1 = 0.0;
uniform float bender_s2 = 0.0;
uniform float bender_s3 = 0.0;
varying vec3 wpos;
varying vec3 wnrm;
varying float blade;
varying float phase;
varying float cover;
varying float gust;

float cloud_cover(vec3 p) {
	vec3 dir = normalize(cloud_sun);
	float t = (cloud_shadow.z - p.y) / max(dir.y, 0.15);
	vec2 q = (p.xz + dir.xz * t + cloud_wind * cloud_time) * cloud_shadow.x;
	float shape = textureLod(cloud_noise, q, 2.0).r * 0.72 + textureLod(cloud_noise, q * 3.7 + vec2(0.31, 0.77), 3.5).r * 0.56 - 0.12;
	return clamp((shape - (1.0 - cloud_shadow.y)) * 7.0, 0.0, 1.0) * smoothstep(0.0, 0.14, dir.y);
}
float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * .1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	blade = UV.y;
	phase = UV.x;
	vec3 origin = MODEL_MATRIX[3].xyz;
	float ip = hash12(origin.xz);
	// Large rolling wind waves: two long swaths crossing the field + local gust flutter.
	float w1 = sin(dot(wpos.xz, wind_dir) * 0.105 - TIME * 1.20 + ip * 0.55);
	float w2 = sin(dot(wpos.xz, vec2(-wind_dir.y, wind_dir.x)) * 0.165 + dot(wpos.xz, wind_dir) * 0.04 - TIME * 0.72 + ip * 1.2);
	float wave = smoothstep(-0.35, 0.85, w1 * 0.72 + w2 * 0.36);
	float local = sin(wpos.x * 0.95 + wpos.z * 0.45 + TIME * 2.35 + ip * 2.7) + 0.35 * sin(wpos.z * 2.25 - TIME * 3.05 + ip * 4.1);
	float flutter = sin(TIME * 4.6 + phase * 6.28318 + wpos.x * 2.2 + wpos.z * 1.5);
	float b3 = blade * blade * blade;
	float bend = (wave * 0.165 + 0.035 + local * 0.050 + flutter * 0.022 * blade) * b3 * wind_strength;
	vec3 wd = normalize(vec3(wind_dir.x, 0.0, wind_dir.y));
	vec3 side = vec3(-wind_dir.y, 0.0, wind_dir.x);
	vec3 w = wd * bend * 1.25 + side * bend * local * 0.42;
	vec2 pushv = vec2(0.0);
	vec2 d0 = wpos.xz - bender0.xz; float l0 = length(d0);
	float f0 = (1.0 - smoothstep(bender0.w * 0.40, bender0.w, l0)) * bender_s0;
	if (f0 > 0.0) { vec2 dir = l0 > 0.01 ? d0 / l0 : vec2(1.0, 0.0); pushv += dir * f0 * 0.58; }
	vec2 d1 = wpos.xz - bender1.xz; float l1 = length(d1);
	float f1 = (1.0 - smoothstep(bender1.w * 0.40, bender1.w, l1)) * bender_s1;
	if (f1 > 0.0) { vec2 dir = l1 > 0.01 ? d1 / l1 : vec2(1.0, 0.0); pushv += dir * f1 * 0.58; }
	vec2 d2 = wpos.xz - bender2.xz; float l2 = length(d2);
	float f2 = (1.0 - smoothstep(bender2.w * 0.40, bender2.w, l2)) * bender_s2;
	if (f2 > 0.0) { vec2 dir = l2 > 0.01 ? d2 / l2 : vec2(1.0, 0.0); pushv += dir * f2 * 0.58; }
	vec2 d3 = wpos.xz - bender3.xz; float l3 = length(d3);
	float f3 = (1.0 - smoothstep(bender3.w * 0.40, bender3.w, l3)) * bender_s3;
	if (f3 > 0.0) { vec2 dir = l3 > 0.01 ? d3 / l3 : vec2(1.0, 0.0); pushv += dir * f3 * 0.58; }
	float b2 = blade * blade * blade;
	w += vec3(pushv.x, 0.0, pushv.y) * b2 - vec3(0.0, 0.44 * min(length(pushv), 0.9), 0.0) * b2;
	vec3 c0 = MODEL_MATRIX[0].xyz;
	vec3 c1 = MODEL_MATRIX[1].xyz;
	vec3 c2 = MODEL_MATRIX[2].xyz;
	VERTEX += vec3(dot(c0, w) / dot(c0, c0), dot(c1, w) / dot(c1, c1), dot(c2, w) / dot(c2, c2));
	VERTEX.y -= bend * bend * 2.1;
	float dist = length(wpos.xz - CAMERA_POSITION_WORLD.xz);
	VERTEX.y *= 1.0 - smoothstep(grass_fade.x, grass_fade.y, dist);
	gust = wave;
	cover = cloud_cover(wpos);
}
void fragment() {
	// Unified green-gold base colour (instance tint varies only subtly: hue is shared field-wide).
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	// Smooth lush green gradient: deeper root -> saturated green-gold -> gently warm pale tip.
	c = mix(c * 0.78, c, smoothstep(0.0, 0.34, blade));
	c = mix(c, c * vec3(1.045, 1.02, 0.86), smoothstep(0.34, 0.68, blade));
	c = mix(c, c * vec3(1.13, 1.09, 0.84) + vec3(0.012, 0.010, 0.0), smoothstep(0.74, 0.98, blade));
	// Very subtle per-blade brightness breath (no colour tiers, no hard silhouette darkening).
	float r1 = fract(sin(phase * 91.7) * 43758.5453);
	c *= 0.97 + 0.055 * r1;
	// Traveling gust crest: warm sheen sweeps across the meadow, shared with the cards.
	c *= 1.0 + 0.05 * gust * smoothstep(0.12, 0.85, blade);
	c *= 1.0 - 0.20 * cloud_shadow.w * cover;
	float cs=clamp(cloud_shadow.w*cover,0.0,1.0);
	c *= mix(vec3(1.0), vec3(0.70,0.78,0.92), cs*0.55);
	ALBEDO = c * mix(vec3(1.0), vec3(0.56, 0.70, 0.90), clamp(night_amount, 0.0, 1.0) * 0.66);
	ROUGHNESS = 0.52;
	SPECULAR = 0.50;
	METALLIC = 0.0;
	AO = mix(0.80, 1.0, smoothstep(0.0, 0.42, blade));
	NORMAL = normalize((VIEW_MATRIX * vec4(wnrm, 0.0)).xyz);
}
void light() {
	float local_k = LIGHT_IS_DIRECTIONAL ? 1.0 : 0.52;
	// The directional light at night is the moon: boost cool silver-blue blade tips,
	// backlit glow and glints so moonlit grass reads clearly against the dark ground.
	float moon_k = LIGHT_IS_DIRECTIONAL ? clamp(night_amount, 0.0, 1.0) : 0.0;
	// Sunlight-driven separation: soft diffuse mass + directional blade glints + warm backlit glow.
	vec3 n = normalize(wnrm);
	float d = dot(n, LIGHT);
	float band = smoothstep(-0.45, 0.35, d);
	float f = 0.32 + 0.36 * band;
	float sun = ATTENUATION * (1.0 - cloud_shadow.w * cover * 0.58);
	float open = 0.62 + 0.38 * smoothstep(0.0, 0.55, blade);
	float tip = smoothstep(0.38, 0.96, blade);
	float back = pow(clamp(dot(-VIEW, LIGHT), 0.0, 1.0), 1.35);
	vec3 trans = LIGHT_COLOR * mix(vec3(1.10, 1.06, 0.68), vec3(0.66, 0.86, 1.58), moon_k);
	float moon_boost = 1.0 + moon_k * 0.60;
	float moon_rim_boost = 1.0 + moon_k * 0.95;
	DIFFUSE_LIGHT += LIGHT_COLOR * f * open * sun / PI * local_k * moon_boost;
	DIFFUSE_LIGHT += trans * (back * 0.30 + 0.045) * tip * sun * 0.45 / PI * local_k * moon_rim_boost;
	// silver-blue moon sheen on blade tips facing the viewer/moon
	DIFFUSE_LIGHT += vec3(0.46, 0.66, 1.05) * LIGHT_COLOR * moon_k * tip * (0.35 + 0.65 * f) * sun * 0.085 / PI * local_k;
	DIFFUSE_LIGHT += trans * gust * tip * 0.032 * sun * local_k;
	// Reflection glints: only sun-facing / favourable blades catch crisp highlights & pop out of the mass.
	vec3 h = normalize(LIGHT + VIEW);
	float nh = max(dot(n, h), 0.0);
	float facing = smoothstep(0.05, 0.62, d);
	float leaf_sel = smoothstep(0.48, 0.92, fract(sin(phase * 91.7 + 2.3) * 43758.5453));
	float soft = pow(nh, 7.0) * 0.038;
	float crisp = pow(nh, 30.0) * (0.12 + 0.88 * leaf_sel) * smoothstep(0.44, 0.92, blade) * 0.34;
	float glint = (soft + facing * crisp) * open;
	vec3 glint_tint = mix(vec3(1.05, 1.02, 0.78), vec3(0.68, 0.86, 1.42), moon_k);
	SPECULAR_LIGHT += LIGHT_COLOR * sun * glint * glint_tint * 0.50 * local_k * (1.0 + moon_k * 1.75);
}
