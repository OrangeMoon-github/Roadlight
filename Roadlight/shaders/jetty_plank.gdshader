shader_type spatial;
render_mode diffuse_burley;
uniform bool along_z=false;
varying vec2 wood;
varying flat float board;
float hash(vec2 v){
	vec3 q=fract(v.xyx*.1031);
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float noise2(vec2 p){
	vec2 a=floor(p),u=fract(p);
	u=u*u*(3.-2.*u);
	return mix(mix(hash(a),hash(a+vec2(1,0)),u.x),mix(hash(a+vec2(0,1)),hash(a+1.),u.x),u.y);
}
void vertex(){
	// Unit boards in local mesh space. The pier can rotate without rotating the grain across a plank.
	wood=along_z?VERTEX.zx:VERTEX.xz;
	board=hash(floor(MODEL_MATRIX[3].xz*16.));
}
void fragment(){
	vec2 p=wood*vec2(4.,.32)+board*43.;
	float bend=noise2(p*vec2(1.4,8.));
	float band=p.y*35.+bend*.83;
	float fade=1.-smoothstep(.19,1.2,fwidth(band));
	float fibre=(noise2(vec2(p.x*2.2,band*2.9))-.5)*fade;
	float grain=(noise2(vec2(p.x,band))-.5)*(.65+.35*fade);
	float seams=smoothstep(.46,.498,abs(wood.y));
	ALBEDO=mix(vec3(.39,.165,.071),vec3(.56,.301,.149),board)*(.99+.27*grain+.19*fibre-.23*seams);
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*normalize(MODEL_MATRIX[along_z?0:2].xyz)*(.07*fibre+.065*grain));
	ROUGHNESS=.53+.15*grain;
}
