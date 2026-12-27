shader_type spatial;
// Volumetric tavern brick: parallax-occlusion height relief + tangent normal + coarse stone roughness + cavity AO.
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D height_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ao_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float height_scale : hint_range(0.0,0.08) = 0.030;
uniform float normal_strength : hint_range(0.0,2.0) = 1.05;
uniform float rough_bias : hint_range(-0.5,0.5) = 0.05;
varying vec3 wpos;
varying vec3 wnrm;
void vertex(){
	wpos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	wnrm=normalize((MODEL_MATRIX*vec4(NORMAL,0.0)).xyz);
}
void fragment(){
	vec3 Nw=normalize(wnrm);
	vec3 cam=(INV_VIEW_MATRIX*vec4(0.0,0.0,0.0,1.0)).xyz;
	vec3 Vw=normalize(cam-wpos);
	if(dot(Nw,Vw)<0.0)Nw=-Nw;
	// derivative tangent frame (walls have no exported tangents)
	vec3 dpdx=dFdx(wpos);vec3 dpdy=dFdy(wpos);
	vec2 duvdx=dFdx(UV);vec2 duvdy=dFdy(UV);
	float det=duvdx.x*duvdy.y-duvdy.x*duvdx.y;
	float sgn=det<0.0?-1.0:1.0;
	float idet=sgn/max(abs(det),1e-7);
	vec3 T=(dpdx*duvdy.y-dpdy*duvdx.y)*idet;
	vec3 B=(dpdy*duvdx.x-dpdx*duvdy.x)*idet;
	T=normalize(T-Nw*dot(Nw,T));
	B=normalize(B-Nw*dot(Nw,B)-T*dot(T,B));
	if(dot(cross(T,B),Nw)<0.0)B=-B;
	vec3 Vt=vec3(dot(Vw,T),dot(Vw,B),dot(Vw,Nw));
	// parallax-occlusion ray march into the recessed mortar
	vec2 cur=UV;
	float ray_d=0.0;
	float layer=1.0/10.0;
	vec2 delta=-(Vt.xy/max(Vt.z,0.36))*(height_scale*layer);
	float h=texture(height_tex,cur).r;
	float prev_h=h;
	float prev_d=0.0;
	bool hit=false;
	for(int i=0;i<10;i++){
		prev_h=h;prev_d=ray_d;
		ray_d+=layer;
		cur+=delta;
		h=texture(height_tex,cur).r;
		if(1.0-ray_d<=h){hit=true;break;}
	}
	vec2 uvp=UV;
	if(hit){
		float d0=1.0-prev_d-prev_h;
		float d1=1.0-ray_d-h;
		float t=clamp(d0/max(d0-d1,1e-5),0.0,1.0);
		uvp=mix(cur-delta,cur,t);
	}
	vec3 base=texture(albedo_tex,uvp).rgb;
	float rgh=texture(rough_tex,uvp).r;
	float ao=texture(ao_tex,uvp).r;
	vec3 nm=texture(normal_tex,uvp).rgb*2.0-1.0;
	nm.xy*=normal_strength;
	vec3 nt=normalize(vec3(nm.x,nm.y,max(nm.z,0.05)));
	vec3 nworld=normalize(T*nt.x+B*nt.y+Nw*nt.z);
	NORMAL=normalize((VIEW_MATRIX*vec4(nworld,0.0)).xyz);
	ALBEDO=base*mix(0.94,1.0,ao);
	ROUGHNESS=clamp(rgh+rough_bias,0.0,1.0);
	METALLIC=0.0;
	SPECULAR=0.30;
	AO=ao;
	AO_LIGHT_AFFECT=0.22;
}
