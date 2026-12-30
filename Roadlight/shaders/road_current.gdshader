shader_type spatial;
render_mode cull_disabled;
// Current unified road material for all NZ map roads and town street ribbons.
// Matches the new Lakeside Quay ground shader (shaders/quay.gdshader, finish 8 asphalt):
// same paint -> linear conversion, same broad/tooth/fine wash grain, roughness, sky-bounce
// emission and palette, so map highways flow seamlessly into the town asphalt.
// Legacy shaders/map_road.gdshader and its ground PBR textures are kept untouched in the project.
uniform int mode = 0; // 0 highway, 1 sealed, 2 gravel, 3 4wd, 4 trail, 5 junction asphalt
uniform vec3 base_tint : source_color = vec3(1.0);
uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;
uniform vec3 cloud_sun = vec3(0.0, 1.0, 0.0);
uniform vec4 cloud_shadow = vec4(0.0002, 0.42, 1125.0, 0.5);
uniform vec2 cloud_wind = vec2(11.0, -7.0);
uniform float cloud_time = 0.0;
uniform float night_wet : hint_range(0.0, 1.0) = 0.0;
uniform float moon_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec3 moon_dir = vec3(-0.22, 0.36, -0.68);
uniform vec3 moon_tint = vec3(0.62, 0.80, 1.15);

varying vec2 ruv;
varying vec3 wpos;

float hash(vec2 p) {
	vec3 p3 = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float wash(vec2 q) {
	vec2 a = floor(q), b = fract(q);
	b = b * b * (3.0 - 2.0 * b);
	return mix(mix(hash(a), hash(a + vec2(1.0, 0.0)), b.x), mix(hash(a + vec2(0.0, 1.0)), hash(a + 1.0), b.x), b.y);
}
// Fine asphalt aggregate height used for wet micro-normal + roughness sparkle.
float wet_bump(vec2 q) {
	return wash(q * 43.0 + vec2(0.7, 2.1)) * 0.55 + wash(q * 17.3 + vec2(4.3, 1.2)) * 0.30 + wash(q * 6.1 + vec2(2.8, 0.4)) * 0.15;
}
float cloud_cover(vec3 p) {
	vec3 dir = normalize(cloud_sun);
	float t = (cloud_shadow.z - p.y) / max(dir.y, 0.15);
	vec2 q = (p.xz + dir.xz * t + cloud_wind * cloud_time) * cloud_shadow.x;
	float shape = textureLod(cloud_noise, q, 2.0).r * 0.72 + textureLod(cloud_noise, q * 3.7 + vec2(0.31, 0.77), 3.5).r * 0.56 - 0.12;
	return clamp((shape - (1.0 - cloud_shadow.y)) * 7.0, 0.0, 1.0) * smoothstep(0.0, 0.14, dir.y);
}
vec3 srgb(float r, float g, float b) {
	return pow(vec3(r, g, b) / 255.0, vec3(2.2));
}
void vertex() {
	ruv = UV;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float u = ruv.x;
	float along = ruv.y;
	float edge = min(u, 1.0 - u);
	vec2 p = wpos.xz;
	// identical base grain to shaders/quay.gdshader
	float tooth = wash(p * 9.0) - 0.5;
	float broad = wash(p * 1.3 + tooth * 0.055) - 0.5;
	float grain = 1.0 + broad * 0.102 + tooth * 0.047;
	vec3 paint;
	vec3 col;
	vec3 bounce;
	float rough = 0.87;
	float line_a = 0.0;
	vec3 line_paint = srgb(244.0, 230.0, 201.0); // quay marking cream
	float shoulder = 0.0;
	float bounce_strength = 1.0;
	if (mode <= 1 || mode == 5) {
		if (mode == 0) paint = srgb(85.0, 80.0, 91.0);       // #55505b avenue main street
		else if (mode == 1) paint = srgb(93.0, 88.0, 97.0);  // #5d5861 service lane
		else paint = srgb(87.0, 83.0, 97.0);                  // #575361 cross street / junction
		float g8 = grain + 0.12 * (wash(p * 77.0) - 0.5);
		col = paint * g8;
		rough = 0.87;
		// clean painted shoulder near the road edge (quay paving/gravel tone, no old worn textures)
		if (mode != 5) {
			float sw = smoothstep(0.006, 0.044, edge + 0.009 * (wash(p * 0.85) - 0.5));
			shoulder = 1.0 - sw;
			vec3 shc = srgb(137.0, 122.0, 111.0) * (1.0 + 0.08 * (wash(p * 23.0) - 0.5)); // #897a6f
			col = mix(col, shc, shoulder * 0.76);
		}
		// clean lane markings: quay-style warm yellow dashed centre + cream edge lines
		float edge_a = 0.0;
		float centre_a = 0.0;
		if (mode == 0) {
			edge_a = 1.0 - smoothstep(0.034, 0.052, edge);
			float centre = 1.0 - smoothstep(0.018, 0.032, abs(u - 0.5));
			float dash = step(0.48, fract(along * 0.082 + 0.12));
			centre_a = centre * dash;
		} else if (mode == 1) {
			edge_a = 1.0 - smoothstep(0.038, 0.056, edge);
		}
		float wear = 0.88 + 0.12 * wash(vec2(dot(p, vec2(0.37, 0.12)), u * 2.0));
		edge_a *= wear * (1.0 - shoulder * 0.30);
		centre_a *= wear;
		vec3 edge_col = srgb(244.0, 230.0, 201.0) * (0.96 + 0.04 * wash(p * 0.7)); // #f4e6c9
		vec3 centre_col = srgb(243.0, 198.0, 121.0) * (0.96 + 0.04 * wash(p * 0.8)); // #f3c679
		line_a = max(edge_a, centre_a);
		col = mix(col, edge_col, edge_a * 0.94);
		col = mix(col, centre_col, centre_a * 0.94);
		rough = mix(rough, 0.78, line_a * 0.9);
		rough = mix(rough, 0.90, shoulder);
		bounce = paint * vec3(0.092, 0.096, 0.118) * grain;
		bounce = mix(bounce, edge_col * vec3(0.092, 0.096, 0.118) * grain, edge_a * 0.94);
		bounce = mix(bounce, centre_col * vec3(0.092, 0.096, 0.118) * grain, centre_a * 0.94);
	} else if (mode == 2) {
		// gravel back-country road: quay outskirts gravel palette (#9a886f)
		paint = srgb(154.0, 136.0, 111.0);
		float g = 1.0 + broad * 0.13 + tooth * 0.085 + 0.16 * (wash(p * 37.0) - 0.5) + 0.08 * (wash(p * 13.0) - 0.5);
		col = paint * g;
		float rut = exp(-pow((u - 0.25) / 0.085, 2.0)) + exp(-pow((u - 0.75) / 0.085, 2.0));
		col *= 1.0 - 0.050 * rut;
		float grassy = smoothstep(0.33, 0.48, abs(u - 0.5) + 0.035 * (wash(p * 0.8) - 0.5));
		vec3 gc = srgb(128.0, 147.0, 77.0) * (0.92 + 0.16 * wash(p * 2.1));
		col = mix(col, gc, grassy * 0.60);
		rough = mix(0.92, 0.90, grassy);
		bounce = paint * vec3(0.060, 0.064, 0.080) * grain;
		bounce_strength = 0.85;
	} else if (mode == 3) {
		// 4WD dirt track: quay earth palette (#8b7a66)
		paint = srgb(139.0, 122.0, 102.0);
		float g = 1.0 + broad * 0.12 + tooth * 0.10 + 0.13 * (wash(p * 29.0) - 0.5);
		col = paint * g;
		float rut = exp(-pow((u - 0.26) / 0.085, 2.0)) + exp(-pow((u - 0.74) / 0.085, 2.0));
		col *= 1.0 - 0.058 * rut;
		float grassy = smoothstep(0.32, 0.46, abs(u - 0.5) + 0.040 * (wash(p * 0.9) - 0.5));
		vec3 gc = srgb(128.0, 147.0, 77.0) * (0.92 + 0.16 * wash(p * 2.1));
		col = mix(col, gc, grassy * 0.64);
		rough = mix(0.93, 0.90, grassy);
		bounce = paint * vec3(0.055, 0.060, 0.074) * grain;
		bounce_strength = 0.80;
	} else {
		// walking trail: worn warm dirt (#a08e76) with grassy edges
		paint = srgb(160.0, 142.0, 118.0);
		float g = 1.0 + broad * 0.10 + tooth * 0.08 + 0.11 * (wash(p * 35.0) - 0.5);
		col = paint * g;
		float grassy = smoothstep(0.22, 0.46, abs(u - 0.5) + 0.060 * (wash(p * 0.9) - 0.5));
		vec3 gc = srgb(128.0, 147.0, 77.0) * (0.92 + 0.16 * wash(p * 2.1));
		col = mix(col, gc, grassy * 0.74);
		rough = mix(0.93, 0.90, grassy);
		bounce = paint * vec3(0.050, 0.055, 0.068) * grain;
		bounce_strength = 0.75;
	}
	// Night wet PBR: a damp film over rough asphalt + patchy shallow puddles.
	// Micro aggregate normal breaks lamp/SSR reflections into fine sparkle; puddles are
	// smoother and slightly darker. Dry daytime (night_wet=0) skips all of this.
	float wet = clamp(night_wet, 0.0, 1.0) * ((mode <= 1 || mode == 5) ? 1.0 : 0.0);
	vec2 road_bump = vec2(0.0);
	if (wet > 0.001) {
		float puddle = wash(p * 0.47 + vec2(3.1, 7.3)) * 0.62 + wash(p * 1.9 + vec2(1.7, 4.2)) * 0.38;
		puddle = smoothstep(0.34, 0.70, puddle);
		float wetness = wet * (0.62 + 0.38 * puddle);
		col *= 1.0 - mix(0.22, 0.34, puddle) * wetness;
		float micro = wash(p * 53.0 + vec2(1.3, 3.7));
		float rough_wet = mix(0.38 + 0.12 * micro, 0.16 + 0.08 * (1.0 - puddle), puddle);
		rough = mix(rough, rough_wet + 0.07 * (micro - 0.5), wetness);
		// finite-difference aggregate micro-normal (fades with screen footprint to avoid shimmer)
		float e = 0.035;
		float bh = wet_bump(p);
		vec2 bg = vec2(wet_bump(p + vec2(e, 0.0)) - bh, wet_bump(p + vec2(0.0, e)) - bh) / e;
		float fp = length(fwidth(p));
		float fade = 1.0 - smoothstep(0.07, 0.45, fp);
		road_bump = vec2(-bg.x, -bg.y) * (0.010 + 0.006 * (1.0 - puddle)) * wetness * (0.35 + 0.65 * fade);
	}
	float cover = cloud_cover(wpos);
	float shade = 1.0 - 0.18 * cloud_shadow.w * cover;
	cover = clamp(cover, 0.0, 1.0);
	// explicit up normal (+ wet aggregate micro-normal) so the road always receives the same
	// sun/sky lighting as the Quay ground while wet highlights sparkle
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(road_bump.x, 1.0, road_bump.y)), 0.0)).xyz);
	ALBEDO = col * base_tint * shade;
	ROUGHNESS = clamp(rough, 0.095, 0.99);
	METALLIC = mix(0.04, 0.07, wet);
	SPECULAR = mix(0.5, 0.56, wet);
	// Moonlight specular path on paved roads: a cool silver-blue reflection streak toward the
	// moon, broken up by the wet aggregate micro-normal and boosted on wetter puddle patches.
	vec3 moon_spec = vec3(0.0);
	if (moon_strength > 0.001 && (mode <= 1 || mode == 5)) {
		vec3 vw = normalize(CAMERA_POSITION_WORLD - wpos);
		vec3 md = normalize(moon_dir);
		vec3 rn = normalize(vec3(road_bump.x * 2.0, 1.0, road_bump.y * 2.0));
		vec3 rd = reflect(-vw, rn);
		float rmd = max(dot(rd, md), 0.0);
		float micro = wash(p * 53.0 + vec2(1.3, 3.7));
		float sparkle = 0.50 + 0.50 * micro;
		float broad = pow(rmd, 4.0) * 0.055;
		float mid = pow(rmd, 24.0) * 0.16;
		float crisp = pow(rmd, 120.0) * 0.45 * sparkle;
		float graze = 0.55 + 0.45 * (1.0 - clamp(dot(rn, vw), 0.0, 1.0));
		float wet_boost = mix(0.55, 1.30, clamp(wet, 0.0, 1.0));
		moon_spec = moon_tint * moon_strength * wet_boost * graze * (broad + mid + crisp) * 0.82;
	}
	// quay-style restrained sky bounce keeps dark enamel paint readable (also cloud-shadowed)
	EMISSION = bounce * bounce_strength * base_tint * shade + moon_spec;
}
