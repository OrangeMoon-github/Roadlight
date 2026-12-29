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
	float gust = 0.82;
	float wave = 0.5 + 0.5 * sin(phase + h * 1.6);
	vec3 wdir = normalize(vec3(0.72, 0.0, -0.62));
	VERTEX += wdir * (0.015 + 0.054 * wave) * bend * gust;
	VERTEX += vec3(wdir.z, 0.0, -wdir.x) * sin(phase * 1.4 + h * 4.0) * 0.006 * bend;
}

void fragment() {
	vec3 tex = texture(bark_tex,UV).rgb;
	vec3 base = tex * bark_tint;
	float ridges = dot(tex,vec3(.3,.55,.15));
	// Break the moss edge in world space so it wraps all the way around
	// the collar and stays fixed in both the sun and reflection passes.
	vec2 q=wpos.xz*vec2(7.3,6.1);
	float moss_line=.29+.12*sin(q.x+1.7*cos(q.y))+.074*cos(3.2*q.y-q.x);
	float fleck=texture(bark_tex,UV*vec2(2.,3.)+vec2(.23,.12)).g;
	float moss=1.-smoothstep(moss_line-.07,moss_line+.07,local_y+.34*fleck-.17*ridges);
	vec3 patina=mix(vec3(.024,.072,.049),vec3(.28,.35,.063),smoothstep(.05,.48,fleck));
	base=mix(base,patina,moss*min(1.,base_moss*1.75));
	float soil=smoothstep(-.05,.31,local_y);
	ALBEDO=(base*vec3(.95,.91,1.02)+vec3(.008,.012,.024))*(.59+.41*soil);
	ROUGHNESS=min(1.,bark_roughness+moss*.08);
	SPECULAR=.16;
	NORMAL_MAP=texture(bark_nor,UV).rgb;
	NORMAL_MAP_DEPTH=normal_scale;
}
