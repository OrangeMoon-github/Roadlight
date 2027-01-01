shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled;
// Each burst uses one surface. UV2 selects a pressure puff, liquid, or ionised core.
float hash21(vec2 p) {
	p=fract(p*vec2(123.34,456.21));
	p+=dot(p,p+45.32);
	return fract(p.x*p.y);
}
float cloud(vec2 p){
	vec2 i=floor(p),f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash21(i),hash21(i+vec2(1.,0.)),f.x),
		mix(hash21(i+vec2(0.,1.)),hash21(i+1.),f.x),f.y);
}
void fragment(){
	vec2 p=UV*2.-1.;
	float d=dot(p,p);
	vec3 col=COLOR.rgb;
	float a=COLOR.a;
	if (UV2.x<.5){
		vec2 f=p*2.1+UV2.y;
		float w=cloud(f)*.68+cloud(f*2.34)*.32;
		a*=1.-smoothstep(.08,.96,d+.55-w);
		col*=.58+w*.72;
	}else if(UV2.x<1.5){
		// Small glossy beads with a shaded belly and a broken specular rim.
		a*=1.-smoothstep(.69,1.,d);
		vec2 s=p+vec2(.26,.33);
		col=col*(.54+.87*(1.-d)+.28*p.y)+vec3(1.8)*exp(-dot(s,s)*23.);
	}else if(UV2.x<2.5){
		float core=exp(-d*8.);
		a*=max(0.,1.-sqrt(d));
		col=col*2.4+vec3(core*2.);
	}else{
		float r=sqrt(d);
		a*=exp(-abs(r-.76)*16.)*smoothstep(-.5,.8,sin(atan(p.y,p.x+.0001)*3.+UV2.y));
		col*=1.7;
	}
	ALBEDO=col;
	ALPHA=a;
}
