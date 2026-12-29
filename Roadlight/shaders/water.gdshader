shader_type spatial;
render_mode cull_back;

// Lake surface. Opaque on purpose: a transparent lake disappears behind the cab
// glass, and only opaque surfaces write depth for fog, SSAO and SSR. Water depth
// comes from a baked lake-bed heightmap instead of the depth buffer.
uniform sampler2D bed_tex : filter_linear, repeat_disable;
uniform vec4 bed_rect = vec4(-32.0, -800.0, 28.0, 1060.0);
uniform float water_y = -2.6;
uniform vec3 shallow_color : source_color = vec3(0.18, 0.68, 0.64);
uniform vec3 deep_color : source_color = vec3(0.035, 0.27, 0.36);
uniform vec3 sand_color : source_color = vec3(0.66, 0.65, 0.59);
uniform vec3 foam_color : source_color = vec3(0.9, 0.95, 0.96);
uniform float wave_scale = 1.0;
uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;
uniform vec3 cloud_sun = vec3(0.0, 1.0, 0.0);
uniform vec4 cloud_shadow = vec4(0.0002, 0.42, 1125.0, 0.5);
uniform vec2 cloud_wind = vec2(11.0, -7.0);
uniform float cloud_time = 0.0;

varying vec3 world_pos;

float hash(vec2 p) {
	vec3 a = fract(p.xyx * vec3(0.1031, 0.103, 0.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 u = fract(p);
	u = u * u * (3.0 - 2.0 * u);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void wave(inout vec2 g, vec2 p, vec2 dir, float wl, float amp, float speed, float t) {
	float k = 6.28318 / wl;
	g += dir * (k * amp * cos(dot(dir, p) * k + t * speed));
}

// Cloud shadow: project along the sun to the cumulus deck and reuse the same
// shape lookup the sky shader marches through, so the shadows match the clouds.
float cloud_cover(vec3 p) {
	vec3 dir = normalize(cloud_sun);
	float t = (cloud_shadow.z - p.y) / max(dir.y, 0.15);
	vec2 q = (p.xz + dir.xz * t + cloud_wind * cloud_time) * cloud_shadow.x;
	float shape = textureLod(cloud_noise, q, 2.0).r * 0.72 + textureLod(cloud_noise, q * 3.7 + vec2(0.31, 0.77), 3.5).r * 0.56 - 0.12;
	return clamp((shape - (1.0 - cloud_shadow.y)) * 7.0, 0.0, 1.0) * smoothstep(0.0, 0.14, dir.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float dist = length(world_pos - CAMERA_POSITION_WORLD);
	float detail = clamp(1.0 - dist / 160.0, 0.0, 1.0);

	// Baked lake bed: depth, shore line and foam without touching the depth buffer.
	vec2 uv = (p - bed_rect.xy) / bed_rect.zw;
	float bed = texture(bed_tex, uv).r;
	float depth = max(water_y - bed, 0.0);
	depth = mix(depth, 6.0, 1.0 - smoothstep(bed_rect.x - 1.0, bed_rect.x + 3.0, p.x));

	// Six directional ripples, gusting in patches, calmer at the shore and far away.
	float gust = 0.55 + 0.9 * noise(p * 0.07 + vec2(TIME * 0.06, 0.0));
	vec2 g = vec2(0.0);
	wave(g, p, vec2(0.86, 0.5), 9.5, 0.028, 1.1, TIME);
	wave(g, p, vec2(-0.4, 0.92), 5.3, 0.016, 1.5, TIME);
	wave(g, p, vec2(0.95, -0.3), 2.9, 0.009, 2.1, TIME);
	wave(g, p, vec2(0.3, 0.95), 1.7, 0.006 * detail, 2.9, TIME);
	wave(g, p, vec2(-0.8, 0.6), 0.93, 0.0035 * detail, 3.7, TIME);
	wave(g, p, vec2(0.7, 0.7), 0.51, 0.002 * detail, 4.6, TIME);
	g *= gust * wave_scale;
	g *= mix(0.25, 1.0, smoothstep(0.0, 0.4, depth));
	g *= mix(0.4, 1.0, clamp(1.0 - dist / 420.0, 0.0, 1.0));
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-g.x, 1.0, -g.y)), 0.0)).xyz);

	// Same patch and cloud-shadow modulation as the ground, so the shore line matches.
	float m = sin(p.x * 0.32 + p.y * 0.21 + sin(p.y * 0.57)) * 0.06 + sin(p.y * 0.86 + p.x * 0.82) * 0.03;
	float shade = 1.0 + m;

	// Sand shows through the shallows and fades into the body colour with depth.
	float k = 1.0 - exp(-depth * 1.5);
	vec3 bottom = sand_color * exp(-depth * vec3(0.9, 0.35, 0.28));
	vec3 water = mix(bottom, mix(shallow_color, deep_color, k), k) * shade;

	// Shoreline foam: a solid lip plus drifting bands that follow the depth.
	float shore = 1.0 - smoothstep(0.0, 0.5, depth);
	float band = sin(depth * 24.0 - TIME * 1.5 + noise(p * 0.8) * 5.0) * 0.5 + 0.5;
	float lace = noise(p * 5.5 + vec2(TIME * 0.3, -TIME * 0.2));
	float foam = shore * shore * (0.35 + 0.65 * band) * smoothstep(0.25, 0.75, lace + shore * 0.5);
	foam = max(foam, smoothstep(0.86, 1.0, shore) * 0.85);

	float cover = cloud_cover(world_pos);
	ALBEDO = mix(water, foam_color, foam) * (1.0 - 0.6 * cloud_shadow.w * cover);
	// Matte wet sand at the waterline, glossy water beyond it, rougher far away
	// where the ripples are smaller than a pixel.
	float gloss = mix(0.55, 0.09, smoothstep(0.0, 0.25, depth));
	gloss = mix(gloss, 0.22, smoothstep(60.0, 400.0, dist));
	// Under a cloud the sun glitter is gone: spread the highlight until it vanishes.
	gloss = mix(gloss, 0.5, cover * cloud_shadow.w);
	ROUGHNESS = mix(gloss, 0.85, foam);
	SPECULAR = 0.8;
	METALLIC = 0.0;
}
