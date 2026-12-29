shader_type spatial;
render_mode cull_disabled;

uniform int kind;
uniform float water_y = -2.6;
uniform vec2 grass_fade = vec2(44.0, 62.0);
uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;
uniform vec3 cloud_sun = vec3(0.0, 1.0, 0.0);
uniform vec4 cloud_shadow = vec4(0.0002, 0.42, 1125.0, 0.5);
uniform vec2 cloud_wind = vec2(11.0, -7.0);
uniform float cloud_time = 0.0;

varying vec3 pos;
varying vec3 norm;
varying float blade;
varying float cover;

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
	pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	norm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	blade = UV.y;
	cover = 0.0;
	if (kind == 1) {
		// Gust bands roll across the verge and every blade keeps its own phase.
		float gust = 0.5 + 0.5 * sin(pos.x * 0.11 + pos.z * 0.07 + TIME * 0.9);
		float sway = sin(pos.x * 0.85 + pos.z * 0.38 + TIME * 2.3) + 0.35 * sin(pos.z * 2.1 + TIME * 3.0 + pos.x * 1.5);
		float flutter = sin(TIME * 4.3 + UV.x * 6.28318 + pos.x * 2.7);
		float bend = (sway * (0.35 + 0.65 * gust) + 0.14 * flutter * gust) * UV.y * UV.y;
		// Wind blows one way in world space: undo the instance rotation so the
		// whole verge leans together instead of each clump in its own direction.
		vec3 w = vec3(-0.24, 0.0, -0.11) * bend;
		vec3 c0 = MODEL_MATRIX[0].xyz;
		vec3 c1 = MODEL_MATRIX[1].xyz;
		vec3 c2 = MODEL_MATRIX[2].xyz;
		VERTEX += vec3(dot(c0, w) / dot(c0, c0), dot(c1, w) / dot(c1, c1), dot(c2, w) / dot(c2, c2));
		// Bending lowers the tip instead of stretching the blade.
		VERTEX.y -= 0.16 * bend * bend * UV.y;
		// Blades sink into the ground before the section leaves its visibility range.
		float dist = length(pos.xz - CAMERA_POSITION_WORLD.xz);
		VERTEX.y *= 1.0 - smoothstep(grass_fade.x, grass_fade.y, dist);
	} else if (kind == 2) {
		// Blobs in the same 5 m cell share a phase, so one canopy sways as a whole.
		vec3 origin = MODEL_MATRIX[3].xyz;
		float phase = floor(origin.x * 0.2) * 1.7 + floor(origin.z * 0.2) * 2.3;
		float size = length(MODEL_MATRIX[1].xyz);
		vec3 w = vec3(sin(TIME * 0.8 + phase), 0.0, cos(TIME * 0.63 + phase * 1.3)) * (0.03 * size);
		vec3 c0 = MODEL_MATRIX[0].xyz;
		vec3 c1 = MODEL_MATRIX[1].xyz;
		vec3 c2 = MODEL_MATRIX[2].xyz;
		VERTEX += vec3(dot(c0, w) / dot(c0, c0), dot(c1, w) / dot(c1, c1), dot(c2, w) / dot(c2, c2));
		// Leaves rustle on top of the sway.
		float wind = sin(pos.x * 0.85 + pos.z * 0.38 - TIME * 2.3) + 0.35 * sin(pos.z * 2.1 - TIME * 3.0 + pos.x * 1.5);
		VERTEX.xz += vec2(0.023, 0.011) * wind;
	}
	// Blades and leaves read the cloud shadow per vertex; the ground needs it per pixel.
	if (kind != 0) {
		cover = cloud_cover(pos);
	}
}

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	float cloud = cover;
	if (kind == 0) {
		cloud = cloud_cover(pos);
	}
	if (kind <= 2) {
		float m = sin(pos.x * 0.32 + pos.z * 0.21 + sin(pos.z * 0.57)) * 0.06 + sin(pos.z * 0.86 + pos.x * 0.82) * 0.03;
		c *= 1.0 + m;
		if (kind == 1) {
			float rnd = fract(sin(UV.x * 91.7) * 43758.5453);
			float rnd2 = fract(sin(UV.x * 47.3 + 1.7) * 24634.6345);
			// Thatch at the foot of the tuft, leaf in the middle, a paler tip.
			vec3 g = mix(vec3(0.3, 0.42, 0.34), vec3(1.0), smoothstep(0.0, 0.42, blade));
			g *= mix(vec3(1.0), vec3(1.24, 1.17, 0.72), smoothstep(0.3, 1.0, blade));
			c *= g * (0.84 + 0.32 * rnd);
			// Some blades have dried to straw, more of them where the verge thins out.
			float thin = 0.5 + 0.5 * sin(pos.x * 0.55 + pos.z * 0.31 + sin(pos.z * 0.23) * 1.7) * sin(pos.z * 0.47 - pos.x * 0.38 + sin(pos.x * 0.19) * 1.9);
			float dry = smoothstep(0.82 - 0.3 * thin, 1.0, rnd2) * smoothstep(0.15, 0.8, blade);
			c = mix(c, vec3(0.56, 0.46, 0.22) * (0.55 + 0.6 * blade), dry * 0.8);
			// A lighter band rides the gusts across the field.
			float gust = 0.5 + 0.5 * sin(pos.x * 0.11 + pos.z * 0.07 + TIME * 0.9);
			c *= 1.0 + 0.22 * smoothstep(0.55, 1.0, gust) * blade;
			NORMAL = normalize((VIEW_MATRIX * vec4(norm, 0.0)).xyz);
		}
		if (kind == 2) {
			float k = sin(pos.x * 13.0 + pos.y * 7.0) * sin(pos.z * 9.0 + pos.y * 14.0);
			c *= mix(vec3(0.38, 0.62, 0.72), vec3(1.19, 1.1, 0.74), smoothstep(-0.25, 0.72, norm.y + k * 0.21));
		}
	}
	ROUGHNESS = (kind == 1) ? 0.6 : 0.91;
	SPECULAR = (kind == 1) ? 0.7 : 0.5;
	if (kind == 0) {
		// Close-up grain, and a darker, glossier band where the sand is wet.
		float grain = noise(pos.xz * 5.0) * 0.6 + noise(pos.xz * 17.0) * 0.4;
		float wet = 1.0 - smoothstep(0.0, 0.45, pos.y - water_y);
		c *= (0.9 + 0.2 * grain) * mix(1.0, 0.74, wet);
		ROUGHNESS = mix(0.91, 0.32, wet);
	}
	// Cloud shadow: a little of it also dims the ambient term.
	c *= 1.0 - 0.24 * cloud_shadow.w * cloud;
	float cs=clamp(cloud_shadow.w*cloud,0.0,1.0);
	c *= mix(vec3(1.0), vec3(0.70,0.78,0.92), cs*0.6);
	ALBEDO = c;
}

void light() {
	vec3 n = NORMAL;
	float cloud = cover;
	if (kind == 0) {
		cloud = cloud_cover(pos);
	} else if (kind == 1) {
		n = normalize((VIEW_MATRIX * vec4(norm, 0.0)).xyz);
	}
	float d = dot(n, LIGHT);
	float f = 0.13 * smoothstep(-0.4, 0.25, d) + 0.53 * smoothstep(-0.06, 0.12, d) + 0.34 * max(d, 0.0);
	// The cloud cuts the direct light; the ambient term only dims a little (see fragment()).
	float sun = ATTENUATION * (1.0 - cloud_shadow.w * cloud);
	if (kind == 1) {
		// The blades around it shade the foot of the tuft.
		float open = 0.3 + 0.7 * smoothstep(0.0, 0.55, blade);
		// With the sun behind the blade, light bleeds through the thin leaf.
		float back = pow(clamp(dot(-VIEW, LIGHT), 0.0, 1.0), 2.0);
		DIFFUSE_LIGHT += LIGHT_COLOR * (f * open + back * 0.9 * blade * vec3(0.95, 1.0, 0.45)) * sun / PI;
		// A soft sheen along the blade where it faces the sun.
		float glint = pow(max(dot(n, normalize(LIGHT + VIEW)), 0.0), 12.0) * blade * open;
		SPECULAR_LIGHT += LIGHT_COLOR * sun * glint * 0.9;
	} else {
		DIFFUSE_LIGHT += LIGHT_COLOR * f * sun / PI;
	}
}
