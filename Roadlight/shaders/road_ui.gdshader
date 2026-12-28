shader_type canvas_item;
render_mode unshaded;

uniform vec2 extent = vec2(300.,160.);
uniform vec2 contact = vec2(0.);
uniform vec2 lean = vec2(0.);
uniform float energy = 0.;
uniform float curve = 14.;
uniform float press = 0.;
uniform vec4 ink : source_color = vec4(.05,.13,.18,.99);
uniform vec4 accent : source_color = vec4(.48,.92,.81,1.);
uniform bool lettering = false;
varying vec2 local_pt;

void vertex(){
	vec2 half_size=extent*.5;
	vec2 p=VERTEX-half_size;
	local_pt=p;
	// Both the face and the type share the same perspective plane.
	vec2 t=p/half_size;
	float depth=1.+dot(t,lean)*.034;
	p*=1.-abs(lean)*.016-press*.018;
	VERTEX=half_size+p/depth+lean*2.2;
}

float rounded(vec2 p,vec2 half_size,float r){
	vec2 d=abs(p)-half_size+r;
	return length(max(d,vec2(0.)))+min(max(d.x,d.y),0.)-r;
}

void fragment(){
	if(!lettering){
		vec2 p=local_pt;
		vec2 h=extent*.5;
		float d=rounded(p,h,curve);
		float coverage=1.-smoothstep(-.72,.72,d);
		vec2 shift=vec2(0.,6.)-lean*4.;
		float shadow=rounded(p-shift,h,curve);
		float shade=(1.-smoothstep(-3.,12.,shadow))*.43;
		vec2 q=p/h;
		vec2 delta=p-contact*h;
		float halo=exp(-dot(delta,delta)/17500.)*energy;
		float coast=smoothstep(-.2,1.35,q.x-q.y*.52);
		// A stationary diagonal screen. Only the dot radius and sheen follow the user.
		vec2 grid=mat2(vec2(.94,.342),vec2(-.342,.94))*p;
		vec2 cell=mod(grid+4.,8.)-4.;
		float spot=max(halo,coast*.58);
		float dots=(1.-smoothstep(spot*2.25-.52,spot*2.25+.52,length(cell)))*spot;
		float sheen=.024*(1.-q.y)+.055*coast+.072*halo+.22*dots;
		vec3 fill=mix(ink.rgb,accent.rgb,sheen);
		float rim=smoothstep(-1.65,-.4,d);
		fill=mix(fill,accent.rgb,rim*(.16+.48*halo+.08*max(0.,-q.y)));
		float alpha=coverage*ink.a+(1.-coverage)*shade;
		vec3 rgb=mix(vec3(.016,.046,.065),fill,coverage*ink.a/max(.001,alpha));
		COLOR=vec4(rgb,alpha)*COLOR;
	}
}
