shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform float lake_level;
varying vec3 p;
void vertex(){
	p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec2 d=vec2(.844,-.537);
	float gust=sin(dot(p.xz,d)*.67-TIME*1.36)+.38*sin(p.x*.81+p.z*.33-TIME*2.13);
	VERTEX+=(inverse(mat3(MODEL_MATRIX))*vec3(d.x,0.,d.y))*UV.x*gust;
}
void fragment(){
	float splash=1.-smoothstep(.02,.42,p.y-lake_level);
	float stone=UV.y;
	float vein=sin(p.y*16.+p.x*2.3+p.z*1.4+sin(p.z*4.+p.x*.7));
	float fleck=smoothstep(.89,1.,vein);
	vec3 color=pow(max(COLOR.rgb,vec3(.0)),vec3(2.2));
	ALBEDO=color*(1.+stone*(.08*vein+.16*fleck))*(1.-.42*stone*splash);
	ROUGHNESS=mix(.86,.30,stone*splash);
	BACKLIGHT=color*(1.-stone)*.36;
}
