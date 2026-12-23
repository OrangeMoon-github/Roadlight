shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_never, specular_schlick_ggx;
uniform bool lens=false;
uniform bool illuminated=false;
varying vec3 local_pos;
void vertex(){local_pos=VERTEX;}
void fragment(){
	float f=pow(1.-max(dot(NORMAL, VIEW),0.),3.0);
	vec3 world_n=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
	vec3 r=reflect(-normalize((INV_VIEW_MATRIX*vec4(VIEW,0.)).xyz),world_n);
	vec3 sky=mix(vec3(.07,.16,.17),vec3(.54,.79,.93),smoothstep(-.13,.43,r.y));
	float band=smoothstep(.91,1.,cos(r.y*16.+r.x*3.2));
	float prism=lens ? .5+.5*cos(local_pos.x*360.+local_pos.z*73.) : 0.;
	ALBEDO=mix(vec3(.055,.17,.205),sky,.17+.5*f);
	ROUGHNESS=.09+.065*prism;
	SPECULAR=.78;
	CLEARCOAT=.9;
	CLEARCOAT_ROUGHNESS=.105;
	EMISSION=sky*(.06+.16*band+.12*f);
	ALPHA=.135+.44*f+.04*band;
	if(lens){
		ALBEDO=mix(vec3(.19,.29,.34),vec3(.9,.92,.84),prism*.55);
		ALPHA=.31+.22*prism+.22*f;
		if(illuminated)EMISSION+=vec3(1.,.86,.60)*(.85+prism*.8);
	}
}
