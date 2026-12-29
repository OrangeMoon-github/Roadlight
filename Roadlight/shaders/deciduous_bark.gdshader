shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Hand-painted deciduous street-tree bark (birch / aspen / linden / rowan) with tiling
// normal maps, broad brush variation, damp/moss darkening at the root collar.
uniform sampler2D bark_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bark_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 bark_tint : source_color = vec3(1.0, 0.99, 0.96);
uniform float tree_height = 6.4;
uniform float wind_strength = 1.0;
uniform float normal_scale = 1.35;
uniform float bark_roughness = 0.84;
uniform float base_moss = 0.45;

varying float local_y;
varying vec3 wpos;

void vertex() {
	local_y = VERTEX.y;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float phase = origin.x * 0.37 + origin.z * 0.53;
	float h = clamp(VERTEX.y / max(tree_height, 0.1), 0.0, 1.0);
	float bend = pow(h, 1.55) * wind_strength;
	float gust = 0.72 + 0.28 * sin(TIME * 0.24 + phase * 0.6);
	float wave = 0.5 + 0.5 * sin(TIME * 0.74 + phase + h * 1.6);
	vec3 wdir = normalize(vec3(0.72, 0.0, -0.62));
	VERTEX += wdir * (0.015 + 0.054 * wave) * bend * gust;
	VERTEX += vec3(wdir.z, 0.0, -wdir.x) * sin(TIME * 1.15 + phase * 1.4 + h * 4.0) * 0.006 * bend;
}

void fragment() {
	// Periodic around the trunk seam. Follow the axial grain around the forks.
	float angle = UV.x * 6.283185;
	float sweep = sin(3.0*angle + UV.y*4.7) + 0.34*sin(angle*6.0-UV.y*8.2);
	vec2 uv = UV * vec2(1.0, 0.63) + vec2(0.015*sweep,0.014*sin(angle*2.0));
	vec3 tex = texture(bark_tex, uv).rgb;
	float streak = smoothstep(-0.27,0.22,sin(angle*7.0+sweep*0.86));
	float wash = smoothstep(-0.5,0.72,cos(angle*3.0 + 0.92*sweep + local_y));
	vec3 c = (tex*0.78 + vec3(0.043,0.026,0.023)) * bark_tint * COLOR.rgb;
	c *= mix(vec3(0.73,0.74,0.86),vec3(1.06,0.98,0.92),wash) * (0.91+0.12*streak);
	float moss = base_moss*(1.0-smoothstep(0.04,0.55+0.38*wash+0.23*streak,local_y));
	ALBEDO = mix(c,c*vec3(0.51,0.74,0.40)+vec3(0.029,0.042,0.015),moss);
	ROUGHNESS = bark_roughness;
	NORMAL_MAP = texture(bark_nor,uv).rgb;
	NORMAL_MAP_DEPTH = normal_scale * 0.24;
}

void light() {
	float d = dot(NORMAL,LIGHT);
	vec3 paint = mix(vec3(0.09,0.10,0.16),vec3(0.55,0.51,0.44),smoothstep(-0.22,0.34,d));
	paint += vec3(0.32,0.29,0.24)*smoothstep(0.49,0.91,d);
	DIFFUSE_LIGHT += paint * LIGHT_COLOR * ATTENUATION / PI;
}
