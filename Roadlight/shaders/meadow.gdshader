shader_type spatial;
render_mode cull_disabled;
uniform int kind;
varying vec3 pos;
varying vec3 norm;
void vertex(){
 pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 norm=normalize(MODEL_NORMAL_MATRIX*NORMAL);
 if(kind==1 || kind==2){
  float wind=sin(pos.x*.85+pos.z*.38-TIME*2.3)+sin(pos.z*2.1-TIME*3.+pos.x*1.5)*.35;
  VERTEX.xz+=kind==1 ? vec2(.33,.15)*wind*UV.y*UV.y : vec2(.023,.011)*wind;
 }
}
void fragment(){
 vec3 c=pow(COLOR.rgb,vec3(2.2));
 if(kind<=2) {
  float m=sin(pos.x*.32+pos.z*.21+sin(pos.z*.57))*.06+sin(pos.z*.86+pos.x*.82)*.03;
  float w=sin(pos.x*.123+pos.z*.079-TIME*.23+sin(pos.z*.164)*.78);
  c*=1.+m-.28*smoothstep(.35,.96,w);
  if(kind==1){
   c*=mix(vec3(.46,.58,.54),vec3(1.13,1.08,.78),UV.y);
   NORMAL=normalize((VIEW_MATRIX*vec4(.09,1.,.12,0.)).xyz);
  }
  if(kind==2){
   float k=sin(pos.x*13.+pos.y*7.)*sin(pos.z*9.+pos.y*14.);
   c*=mix(vec3(.38,.62,.72),vec3(1.19,1.1,.74),smoothstep(-.25,.72,norm.y+k*.21));
  }
 }
 if(kind==3){
  c=vec3(.026,.37,.48);
  vec2 a=pos.xz*vec2(.49,3.);
  float r=sin(a.y+sin(a.x+TIME)+TIME)*sin(a.x*.47+a.y*1.6+TIME*.7);
  c+=vec3(.53,.66,.64)*smoothstep(.9,.97,r);
 }
 ALBEDO=c;
 ROUGHNESS=1.;
}
void light(){
 float d=dot(NORMAL,LIGHT);
 float f=.13*smoothstep(-.4,.25,d)+.53*smoothstep(-.06,.12,d)+.34*max(d,0.);
 DIFFUSE_LIGHT+=ALBEDO*LIGHT_COLOR*f*ATTENUATION/PI;
}
