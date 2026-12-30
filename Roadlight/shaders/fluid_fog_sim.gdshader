shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Read the last simulation frame (CLEAR_MODE_NEVER). The adjacent detail
// rectangle reads the same screen copy. Velocity is biased for RGB targets.
uniform sampler2D previous : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D height_tex : filter_linear, repeat_disable;
uniform vec4 map_rect;
uniform vec2 sim_origin;
uniform vec2 sim_size;
uniform vec2 shift_uv;
uniform vec2 wind_vel;
uniform vec2 drift;
uniform float reset_flag;
uniform float dt;
uniform float sim_time;
uniform vec4 impulse_pos[12];
uniform vec4 impulse_vel[12];
uniform int impulse_count;

vec3 read_cell(vec2 uv,vec2 pad) {
	vec3 raw=textureLod(previous,clamp(uv,pad,1.-pad)*vec2(.5,1.),0.).rgb;
	return vec3(raw.r,(raw.gb-.5)*8.);
}

// Both cells sharing an edge use the same upwind flux. Motion transports
// thickness across that edge instead of punching transparent holes.
float flux(float left, float right, float speed) {
	return speed*(speed>0. ? left : right);
}

void fragment() {
	vec2 wp=sim_origin+UV*sim_size;
	vec2 uv=UV+shift_uv;
	vec2 texel=SCREEN_PIXEL_SIZE*vec2(2.,1.);
	vec2 cell=sim_size*texel;
	vec2 pad=.5*texel;
	float border=min(min(UV.x,UV.y),min(1.-UV.x,1.-UV.y));
	vec2 w=normalize(wind_vel+vec2(.0001,0.));
	vec2 n=vec2(-w.y,w.x);
	vec2 p=wp-drift;
	vec2 q=vec2(dot(p,w),dot(p,n));
	float eddy=textureLod(cloud_noise,p*.016+vec2(0.,sim_time*.00065),0.).r-.5;
	q.y+=eddy*3.7;
	float bank=textureLod(cloud_noise,q*vec2(.009,.026),0.).r;
	float curl=textureLod(cloud_noise,q*vec2(.022,.063)+vec2(.24,.73),0.).r;
	float sheet=smoothstep(.461,.652,bank*.62+curl*.38);
	vec2 terrain_uv=((wp-map_rect.xy)*map_rect.zw*vec2(1599.,999.)+.5)/vec2(1600.,1000.);
	float y=textureLod(height_tex,terrain_uv,0.).r;
	float humidity=mix(1.12,.83,smoothstep(-6.5,4.,y));
	float edge=smoothstep(.0,.052,border);
	float base=sheet*(.31+.38*curl)*humidity*edge;
	vec2 wind=wind_vel*(.95+eddy*.38)+n*(eddy*.21+.035*sin(dot(wp,w)*.48-sim_time*.31));
	float h=base;
	vec2 v=wind;
	if(reset_flag<.5 && all(greaterThan(uv,pad)) && all(lessThan(uv,1.-pad))){
		vec3 s=read_cell(uv,pad);
		vec3 a=read_cell(uv-vec2(texel.x,0.),pad);
		vec3 b=read_cell(uv+vec2(texel.x,0.),pad);
		vec3 c=read_cell(uv-vec2(0.,texel.y),pad);
		vec3 d=read_cell(uv+vec2(0.,texel.y),pad);
		vec3 adv=read_cell(uv-s.gb*dt/sim_size,pad);
		vec3 lap=(a+b-2.*s)/(cell.x*cell.x)+(c+d-2.*s)/(cell.y*cell.y);
		vec2 slope=.5*vec2(b.r-a.r,d.r-c.r)/cell;
		// Conservative thickness transport. Semi-Lagrangian backtracking is
		// used only for velocity and for detail coordinates, never for mass.
		float fx=flux(s.r,b.r,.5*(s.g+b.g))-flux(a.r,s.r,.5*(a.g+s.g));
		float fz=flux(s.r,d.r,.5*(s.b+d.b))-flux(c.r,s.r,.5*(c.b+s.b));
		h=s.r-dt*(fx/cell.x+fz/cell.y);
		h=mix(max(h,0.),base,1.-exp(-dt*.17));
		v=adv.gb+dt*(.064*lap.gb-1.32*slope);
		v=mix(v,wind,1.-exp(-1.52*dt));
		for(int i=0;i<12;i++){
			if(i>=impulse_count) break;
			vec4 ip=impulse_pos[i];
			vec4 iv=impulse_vel[i];
			vec2 delta=wp-ip.xy;
			float speed=length(iv.xy);
			float radius=max(.15,ip.z);
			if(speed<.01){
				// A radial pressure wave. The centre drains into the rim.
				float r=length(delta);
				float pressure=(1.-smoothstep(.28,1.,r/radius))*max(ip.w,0.);
				v+=delta/max(.19,r)*pressure*dt*(2.6+.85*iv.z);
			}else{
				// Sweep the previous-to-current segment so a fast vehicle
				// doesn't leave isolated divots. A bow wave rolls into two
				// side banks, which remain in motion after the object passes.
				vec2 dir=iv.xy/speed;
				vec2 normal=vec2(-dir.y,dir.x);
				float front=dot(delta,dir);
				float across=dot(delta,normal);
				float along=front-clamp(front,-iv.w,0.);
				float rr=length(vec2(across,along*.84))/radius;
				float mask=1.-smoothstep(.26,1.,rr);
				float side=across/max(abs(across),radius*.18);
				float bow=smoothstep(-.18,.54,along/radius);
				float turn=smoothstep(.18,.88,abs(across)/radius);
				vec2 push=normal*side*(1.-.32*bow)+dir*(.51*bow-.24*turn);
				float thrust=min(3.45,.50*ip.w+.30*speed);
				v=mix(v,wind+push*thrust,1.-exp(-mask*dt*(6.+2.4*iv.z)));
			}
		}
		// Bound edge velocities for dt<=.067 and .5 m cells (CFL).
		v=clamp(v,vec2(-3.45),vec2(3.45));
		h*=mix(.45,1.,edge);
	}
	COLOR=vec4(clamp(h,0.,1.25),.5+v*.125,1.);
}
