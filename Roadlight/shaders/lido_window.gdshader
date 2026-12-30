shader_type spatial;
render_mode specular_schlick_ggx;
// A ray entering the pane intersects a recessed room, then furniture at
// two depths. No view-dependent geometry or second camera required.
uniform float night : hint_range(0.,1.) = 0.;
float rect(vec2 q,vec2 center,vec2 half_extent){
	vec2 d=abs(q-center)-half_extent;
	return 1.-smoothstep(-.006,.006,max(d.x,d.y));
}
void fragment(){
	vec3 up=(VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz;
	vec3 right=cross(up,NORMAL);
	float facing=clamp(dot(VIEW,NORMAL),.001,1.);
	vec3 ray=vec3(-dot(VIEW,right),-dot(VIEW,up),facing);
	vec3 start=vec3(UV,0.);
	vec3 bounds=vec3(1.15,1.12,1.32);
	vec3 wall=mix(vec3(-.15,-.12,0.),bounds,step(vec3(0.),ray));
	// The chosen wall and the divisor must agree even at normal incidence.
	vec3 divisor=mix(vec3(-1.),vec3(1.),step(vec3(0.),ray))*max(abs(ray),vec3(.0001));
	vec3 t=(wall-start)/divisor;
	float dist=min(t.x,min(t.y,t.z));
	vec3 hit=start+dist*ray;
	// Keep the curtains and warm lights stable for each building instance.
	float address=fract(dot(MODEL_MATRIX[3].xz,vec2(.1837,.2941)));
	float variant=fract(dot(COLOR.rgb,vec3(13.2,9.34,1.97))+address);
	float lit=mix(.18,.94,smoothstep(.22,.5,variant))*night;
	vec3 wood=vec3(.088,.043,.034);
	vec3 room=mix(vec3(.32,.218,.156),COLOR.rgb*.56,.54);
	if(COLOR.a<.5){
		// Industrial glazing overlooks an upper service walk and strip lights.
		vec2 st=vec2(t.x<t.z?hit.z:hit.x,hit.y);
		vec3 steel=vec3(.034,.046,.066);
		room=mix(vec3(.095,.128,.151),vec3(.24,.286,.302),smoothstep(.1,.82,st.y));
		room*=.72+.28*step(t.z,min(t.x,t.y));
		room=mix(room,steel,rect(st,vec2(.5,.68),vec2(2.,.051)));
		room=mix(room,steel,rect(st,vec2(.22,.5),vec2(.045,1.)));
		if(dist*facing>.56){
			vec2 walk=UV+ray.xy/facing*.56;
			float strip=rect(walk,vec2(.53,.815),vec2(.341,.031));
			room=mix(room,vec3(1.21,1.09,.765),strip);
			room=mix(room,steel,rect(walk,vec2(.5,.22),vec2(1.,.056)));
			room=mix(room,steel,rect(walk,vec2(.5,.439),vec2(1.,.015)));
			for(int i=0;i<5;i++){
				room=mix(room,steel,rect(walk,vec2(.055+float(i)*.236,.34),vec2(.009,.119)));
			}
		}
		lit=night*.66;
	}else{
		if(t.y<min(t.x,t.z)){
			room=hit.y<.5?wood*1.25:vec3(.36,.269,.183);
		}else{
			vec2 st=vec2(t.x<t.z?hit.z:hit.x,hit.y);
			room*=t.x<t.z?.68:1.;
			room=mix(room,wood,rect(st,vec2(.5,.05),vec2(2.,.169)));
			room=mix(room,wood,rect(st,vec2(.5,.642),vec2(.246,.175)));
			room=mix(room,COLOR.bgr*.32,rect(st,vec2(.5,.642),vec2(.221,.15)));
			room*=.87+.13*smoothstep(.01,.09,abs(hit.y-.883));
		}
		// Darken seams between the walls, floor and ceiling.
		vec2 sides=min(hit.xy+vec2(.15,.12),bounds.xy-hit.xy);
		float seam=min(max(sides.x,sides.y),max(min(sides.x,sides.y),bounds.z-hit.z));
		room*=mix(.76,1.,smoothstep(.0,.19,seam));
		vec2 a=UV+ray.xy/facing*.64;
		if(dist*facing>.64){
			float x=variant>.5?.71:.225;
			room=mix(room,wood,rect(a,vec2(x,.122),vec2(.267,.236)));
			for(int i=0;i<4;i++){
				vec2 b=a-vec2(x-.144+float(i)*.066,.36);
				room=mix(room,COLOR.rgb*(.18+.09*float(i)),rect(b,vec2(0.,.054),vec2(.026,.069+.018*sin(float(i)*7.))));
			}
			if(variant>.32){
				float u=variant>.64?.374:.602;
				room=mix(room,wood,rect(a,vec2(u,.96),vec2(.008,.256)));
				float shade=rect(a,vec2(u,.717),vec2(.076+(.72-a.y)*.42,.062));
				room=mix(room,vec3(1.4,.713,.266),shade);
			}
		}
		vec2 b=UV+ray.xy/facing*.06;
		float fold=min(b.x,1.-b.x);
		float width=.042+.112*variant+.135*b.y*b.y;
		// Some suites have a lowered fabric shade and a rolled piping hem.
		float hem=.87-.31*fract(variant*8.);
		float shade_mask=smoothstep(hem-.009,hem+.009,b.y)*step(.68,variant);
		room=mix(room,vec3(.34,.221,.138)*(.85+.12*cos(b.y*48.)),shade_mask*.86);
		room=mix(room,wood,shade_mask*(1.-smoothstep(.014,.036,b.y-hem)));
		room=mix(room,COLOR.rgb*(.24+.08*cos(fold*106.)),1.-smoothstep(width,width+.017,fold));
	}
	room*=.61+.39*smoothstep(.0,.12,min(min(UV.x,1.-UV.x),min(UV.y,1.-UV.y)));
	float reflection=pow(1.-facing,3.);
	vec3 sky=vec3(.156,.261,.378)*(.32+.68*smoothstep(-.33,.32,-dot(VIEW,up)));
	ALBEDO=room*.24+sky*.23;
	EMISSION=mix(room*(vec3(.235)+lit*vec3(1.78,1.12,0.62)),sky,.085+.54*reflection);
	ROUGHNESS=.164;
	SPECULAR=.53;
}
