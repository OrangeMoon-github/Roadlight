shader_type spatial;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec2 road;
void vertex() {
	road = (MODEL_MATRIX * vec4(VERTEX,1.)).xz;
}
void fragment() {
	float edge = abs(road.x);
	float shoulder = smoothstep(5.49,5.51,edge);
	float stone = texture(grain,road*1.71).r;
	float wear = texture(grain,road*.22).r;
	float patches = texture(grain,road*vec2(.061,.038)).r;
	float track = 1.-smoothstep(.12,.67,abs(abs(edge-2.5)-.92)+.13*(wear-.5));
	float stripe = step(.79,COLOR.r)*(1.-shoulder);
	float chip = smoothstep(.22,.45,stone+.3*(wear-.5));
	vec3 pavement = vec3(.112,.139,.158) * (.68+.46*stone+.18*wear+.16*(patches-.5)-.105*track);
	vec3 paint = pow(COLOR.rgb,vec3(2.2)) * (.68+.48*stone);
	ALBEDO = mix(pavement,paint,max(shoulder,stripe*chip));
	ALBEDO = mix(ALBEDO,vec3(.38,.30,.18),.42*smoothstep(4.7,5.8,edge+wear*.4));
	ROUGHNESS = .91-.09*track-.16*stripe+.12*(stone-.5);
	vec2 bump = vec2(dFdx(stone),-dFdy(stone))*.24*(1.-.6*stripe);
	NORMAL = normalize(NORMAL+vec3(bump,0.));
}
