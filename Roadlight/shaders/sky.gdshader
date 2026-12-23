shader_type sky;
uniform vec3 zenith : source_color = vec3(0.12,0.5,0.86);
uniform vec3 horizon : source_color = vec3(0.96,0.92,0.74);
uniform vec3 cloud : source_color = vec3(1.);
uniform vec3 shade : source_color = vec3(.65,.82,.91);
uniform vec3 sun;
uniform vec3 sun_tint : source_color = vec3(1.);
uniform float drift;
float hash(vec2 p) {
 vec3 a=fract(p.xyx*vec3(.1031,.103,.0973)); a+=dot(a,a.yzx+33.33);return fract((a.x+a.y)*a.z);
}
float n(vec2 p){
 vec2 i=floor(p),u=fract(p);u=u*u*(3.-2.*u);
 return mix(mix(hash(i),hash(i+vec2(1,0)),u.x),mix(hash(i+vec2(0,1)),hash(i+1.),u.x),u.y);
}
float clouds(vec2 p){
 return .55*n(p)+.28*n(p*2.35)+.12*n(p*5.2)+.05*n(p*12.);
}
void sky(){
 vec3 v=EYEDIR;
 float t=max(0.,v.y);
 vec3 c=mix(horizon,zenith,smoothstep(-.07,.68,pow(t,.64)));
 float s=max(dot(v,sun),0.);
 c+=sun_tint*(.36*pow(s,10.)+.82*pow(s,155.)+4.3*smoothstep(.99965,.99988,s));
 vec2 p=v.xz/(t+.055)*.92+vec2(drift,2.);
 float b=clouds(p);
 float h=clouds(p+sun.xz*.13);
 vec3 puff=mix(shade,cloud*1.24,smoothstep(.43,.64,h));
 puff+=sun_tint*(.16+1.25*pow(s,8.))*(1.-smoothstep(.535,.596,b));
 c=mix(c,puff,smoothstep(.523,.551,b)*smoothstep(.012,.16,t));
 COLOR=c;
}
