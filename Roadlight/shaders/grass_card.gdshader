shader_type spatial;
global uniform float night_amount;
// Billboard grass cards using the SAME unified green-gold mass, gradient and sunlight model as the
// near blades. No per-card colour tiers or outlines: cards fade into one another and into the near
// 3D blades; only sunlight glints / warm translucency (and a gentle far contrast flattening that
// preserves mean colour) separate blades and layers.
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
uniform sampler2D card_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;
uniform vec3 cloud_sun = vec3(0.45, 0.62, 0.35);
uniform vec4 cloud_shadow = vec4(0.00009, 0.37, 1125.0, 0.72);
uniform vec2 cloud_wind = vec2(11.0, -7.0);
uniform float cloud_time = 0.0;
uniform vec2 grass_fade = vec2(80.0, 84.5);
uniform vec2 card_appear = vec2(30.0, 32.0);
uniform vec2 far_scale = vec2(45.0, 82.0);
uniform float far_scale_boost = 0.78;
uniform float far_height_ratio = 0.65;
uniform vec2 wind_dir = vec2(0.844, -0.537);
uniform float wind_strength = 1.0;
varying vec3 wpos;
varying vec3 card_nrm;
varying float cover;
varying float phase;
varying float fade;
varying float edge;
varying float far_tone;
varying float gust;

float cloud_cover(vec3 p) {
	vec3 dir = normalize(cloud_sun);
	float t = (cloud_shadow.z - p.y) / max(dir.y, 0.15);
	vec2 q = (p.xz + dir.xz * t + cloud_wind * cloud_time) * cloud_shadow.x;
	float shape = textureLod(cloud_noise, q, 2.0).r * 0.72 + textureLod(cloud_noise, q * 3.7 + vec2(0.31, 0.77), 3.5).r * 0.56 - 0.12;
	return clamp((shape - (1.0 - cloud_shadow.y)) * 7.0, 0.0, 1.0) * smoothstep(0.0, 0.14, dir.y);
}
float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * .1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * .1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
void vertex() {
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	vec3 right = normalize((INV_VIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
	right.y = 0.0;
	right = normalize(right);
	vec3 up = vec3(0.0, 1.0, 0.0);
	vec3 fwd = normalize(cross(right, up));
	float flip = hash21(origin.xz) > 0.5 ? -1.0 : 1.0;
	wpos = origin;
	phase = hash21(origin.xz + vec2(3.1, 7.7));
	float dist = length(origin.xz - CAMERA_POSITION_WORLD.xz);
	float edge_ph = hash21(origin.xz + vec2(11.7, 3.1));
	float fd0 = grass_fade.x - 12.0 * edge_ph;
	float fd1 = grass_fade.y - 14.0 * edge_ph;
	float outer = 1.0 - smoothstep(fd0, fd1, dist);
	fade = outer * smoothstep(card_appear.x, card_appear.y, dist);
	edge = 1.0 - smoothstep(grass_fade.x - 18.0, grass_fade.y, dist);
	float far_tf = smoothstep(far_scale.x, far_scale.y, dist);
	float far_k = 1.0 + far_scale_boost * far_tf;
	float far_h = 1.0 + far_scale_boost * far_height_ratio * far_tf;
	// very gentle contrast flattening at distance; colour/brightness stays identical to near blades
	far_tone = smoothstep(55.0, 140.0, dist);
	// pseudo per-tuft leaf normal: varied fan orientation so sun glints pick out card clusters naturally
	float na = hash21(origin.xz + vec2(17.3, 5.9)) * 6.28318;
	vec3 wn = normalize(vec3(cos(na) * 0.55, 0.78, sin(na) * 0.55));
	card_nrm = wn;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right, 0.0), vec4(up, 0.0), vec4(fwd, 0.0), vec4(origin, 1.0));
	VERTEX = vec3(VERTEX.x * sx * flip * far_k * (0.80 + 0.20 * outer), VERTEX.y * sy * fade * far_h, 0.0);
	// Same rolling wind waves + local sway as the near 3D blades (same hash seed & formula), so far
	// cards lean and lower their tips exactly like near tufts and never appear taller/upright as we move.
	float ip = hash12(origin.xz);
	float w1 = sin(dot(origin.xz, wind_dir) * 0.105 - TIME * 1.20 + ip * 0.55);
	float w2 = sin(dot(origin.xz, vec2(-wind_dir.y, wind_dir.x)) * 0.165 + dot(origin.xz, wind_dir) * 0.04 - TIME * 0.72 + ip * 1.2);
	float wave = smoothstep(-0.35, 0.85, w1 * 0.72 + w2 * 0.36);
	gust = wave;
	float hv = clamp(UV.y, 0.0, 1.0);
	float lsway = sin(origin.x * 0.95 + origin.z * 0.45 + TIME * 2.35 + phase * 6.28318) + 0.35 * sin(origin.z * 2.25 - TIME * 3.05 + phase * 4.1);
	float bend = (wave * 0.165 + 0.035 + lsway * 0.050) * hv * hv * hv * wind_strength;
	vec3 wd3 = normalize(vec3(wind_dir.x, 0.0, wind_dir.y));
	vec3 ws3 = vec3(-wind_dir.y, 0.0, wind_dir.x);
	float world_h = sy * fade * far_h;
	vec3 sway_off = (wd3 * bend * 1.25 + ws3 * bend * lsway * 0.42) * world_h;
	sway_off.y -= bend * bend * 2.1 * world_h;
	VERTEX += vec3(dot(sway_off, right), dot(sway_off, up), dot(sway_off, fwd));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	cover = cloud_cover(wpos);
}
void fragment() {
	vec4 tx = texture(card_tex, vec2(UV.x, 1.0 - UV.y));
	ALPHA = tx.a;
	ALPHA_SCISSOR_THRESHOLD = 0.34;
	vec3 c = tx.rgb * pow(COLOR.rgb, vec3(2.2));
	// Match near blade gradient: gently warm luminous upper/tip.
	float h = 1.0 - UV.y;
	c *= mix(vec3(1.0), vec3(1.045, 1.025, 0.88), smoothstep(0.45, 0.95, h));
	// Far cards: flatten contrast toward their own mean (same mean colour & brightness as near blades)
	// so the meadow becomes one soft mass with no visible near/far seam.
	float fl = clamp(far_tone, 0.0, 1.0);
	vec3 mc = vec3(dot(c, vec3(0.2126, 0.7152, 0.0722)));
	c = mix(c, mc * vec3(0.99, 1.02, 0.84), fl * 0.42);
	// hue calibration: match the near blades' richer green-gold (less blue, a touch more green)
	c *= vec3(1.015, 1.045, 0.90);
	// match near blade gust sheen (warm, upper blades)
	c *= 1.0 + 0.05 * gust * smoothstep(0.12, 0.85, h);
	c *= 1.0 - 0.20 * cloud_shadow.w * cover;
	float cs=clamp(cloud_shadow.w*cover,0.0,1.0);
	c *= mix(vec3(1.0), vec3(0.70,0.78,0.92), cs*0.55);
	ALBEDO = c * mix(vec3(1.0), vec3(0.56, 0.70, 0.90), clamp(night_amount, 0.0, 1.0) * 0.66);
	ROUGHNESS = 0.53;
	SPECULAR = 0.46;
	METALLIC = 0.0;
}
void light() {
	float local_k = LIGHT_IS_DIRECTIONAL ? 1.0 : 0.52;
	// The directional light at night is the moon: boost cool silver-blue blade tips,
	// backlit glow and glints so moonlit grass reads clearly against the dark ground.
	float moon_k = LIGHT_IS_DIRECTIONAL ? clamp(night_amount, 0.0, 1.0) : 0.0;
	// Same sunlight model as near blades: soft diffuse mass + selective directional glints + warm translucency.
	vec3 n = normalize(card_nrm);
	float d = dot(n, LIGHT);
	float band = smoothstep(-0.45, 0.35, d);
	float f = 0.32 + 0.36 * band;
	float sun = ATTENUATION * (1.0 - cloud_shadow.w * cover * 0.58);
	float uv = 1.0 - UV.y;
	float open = 0.62 + 0.38 * smoothstep(0.0, 0.55, uv);
	float tip = smoothstep(0.38, 0.96, uv);
	float backv = pow(clamp(dot(-VIEW, LIGHT), 0.0, 1.0), 1.35);
	vec3 trans = LIGHT_COLOR * mix(vec3(1.10, 1.06, 0.68), vec3(0.66, 0.86, 1.58), moon_k);
	float moon_boost = 1.0 + moon_k * 0.34;
	float moon_rim_boost = 1.0 + moon_k * 0.52;
	DIFFUSE_LIGHT += LIGHT_COLOR * f * open * sun / PI * local_k * moon_boost;
	DIFFUSE_LIGHT += trans * (backv * 0.30 + 0.045) * tip * sun * 0.45 / PI * local_k * moon_rim_boost;
	DIFFUSE_LIGHT += vec3(0.46, 0.66, 1.05) * LIGHT_COLOR * moon_k * tip * (0.35 + 0.65 * f) * sun * 0.045 / PI * local_k;
	DIFFUSE_LIGHT += trans * gust * tip * 0.032 * sun * local_k;
	vec3 h = normalize(LIGHT + VIEW);
	float nh = max(dot(n, h), 0.0);
	float facing = smoothstep(0.05, 0.62, d);
	float leaf_sel = smoothstep(0.48, 0.92, hash21(wpos.xz + vec2(4.7, 9.1)));
	float soft = pow(nh, 7.0) * 0.038;
	float crisp = pow(nh, 30.0) * (0.12 + 0.88 * leaf_sel) * smoothstep(0.44, 0.92, uv) * 0.34;
	float glint = (soft + facing * crisp) * open;
	vec3 glint_tint = mix(vec3(1.05, 1.02, 0.78), vec3(0.68, 0.86, 1.42), moon_k);
	SPECULAR_LIGHT += LIGHT_COLOR * sun * glint * glint_tint * 0.50 * local_k * (1.0 + moon_k * 0.90);
}
