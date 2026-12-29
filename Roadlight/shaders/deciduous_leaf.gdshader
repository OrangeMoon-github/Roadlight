shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

uniform sampler2D leaf_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 leaf_tint : source_color = vec3(0.93, 0.97, 0.88);
uniform vec3 backlight_tint : source_color = vec3(0.86, 1.0, 0.68);
uniform float tree_height = 6.4;
uniform float wind_strength = 1.0;
uniform float flutter = 1.0;
varying vec3 crown_normal;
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
	crown_normal = MODELVIEW_NORMAL_MATRIX * NORMAL;
	canopy_depth = min(0.19,0.15 * length(MODEL_MATRIX[1].xyz)) * smoothstep(0.,0.48,h);
}

void fragment() {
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
	ALBEDO = paint * vec3(0.56,0.84,1.04) + vec3(0.001,0.018,0.045);
	ROUGHNESS = 0.93;
	SPECULAR = 0.04;
}

void light() {
	float d = dot(NORMAL,LIGHT) + (wash-.5)*.27;
	float broad = smoothstep(-.24,.47,d);
	float tips = smoothstep(.41,.83,d);
	float through = pow(max(dot(-VIEW,LIGHT),0.),3.);
	vec3 key = vec3(.11,.19,.22) + vec3(.91,.43,.13)*broad + vec3(.64,.23,.04)*tips;
	key += backlight_tint*vec3(1.75,.92,.14)*through*(.46+wash);
	// Approximate the diffuse sky bounce between thin leaves. Keep local
	// lamps fully occluded and retain strong shade inside the crown.
	float fill = LIGHT_IS_DIRECTIONAL ? 0.13 + 0.19*broad : 0.0;
	vec3 transmitted = mix(vec3(fill)*vec3(.54,.93,1.23),vec3(1.),ATTENUATION);
	DIFFUSE_LIGHT += key*LIGHT_COLOR*transmitted/PI;
}
