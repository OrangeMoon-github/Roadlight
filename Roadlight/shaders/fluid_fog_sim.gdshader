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
	float eddy=textureLod(cloud_noise,p*.016+vec2(0.,sim_time*.0016),0.).r-.5;
	q.y+=eddy*3.7;
	float bank=textureLod(cloud_noise,q*vec2(.009,.026),0.).r;
	float curl=textureLod(cloud_noise,q*vec2(.022,.063)+vec2(.24,.73),0.).r;
	float sheet=smoothstep(.435,.635,bank*.62+curl*.38);
	vec2 terrain_uv=((wp-map_rect.xy)*map_rect.zw*vec2(1599.,999.)+.5)/vec2(1600.,1000.);
	float y=textureLod(height_tex,terrain_uv,0.).r;
	float humidity=mix(1.12,.83,smoothstep(-6.5,4.,y));
	float edge=smoothstep(.0,.052,border);
	float base=sheet*(.28+.36*curl)*humidity*edge;
	vec2 wind=wind_vel*(.92+eddy*.67)+n*(eddy*.76+.12*sin(dot(wp,w)*.48-sim_time*.92));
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
		float div=.5*((b.g-a.g)/cell.x+(d.b-c.b)/cell.y);
		v=adv.gb+dt*(.085*lap.gb-1.13*slope);
		v=mix(v,wind,1.-exp(-1.32*dt));
		h=adv.r*exp(clamp(-div*dt,-.26,.19))+.016*lap.r*dt;
		// Restore the moving banks, not a uniform minimum blanket.
		h=mix(max(h,0.),base,1.-exp(-dt*.28));
		for(int i=0;i<12;i++){
			if(i>=impulse_count) break;
			vec4 ip=impulse_pos[i];
			vec4 iv=impulse_vel[i];
			vec2 dir=iv.xy/max(length(iv.xy),.001);
			vec2 delta=wp-ip.xy;
			float along=dot(delta,dir);
			vec2 side=delta-along*dir;
			float r=length(delta)/ip.z;
			float core=1.-smoothstep(.12,.89,r);
			float lip=smoothstep(.42,.86,r)*(1.-smoothstep(.86,1.21,r));
			vec2 push=side+.46*max(along,0.)*dir;
			if(length(iv.xy)<.01) push=delta;
			v+=(ip.w*push/max(.23,length(push))+.17*iv.xy)*core*(1.-exp(-dt*4.2));
			h*=exp(-core*iv.z*dt*2.4);
			h+=lip*dt*ip.w*.22*min(.56,adv.r+base*.36);
		}
		h*=mix(.45,1.,edge);
	}
	COLOR=vec4(clamp(h,0.,.98),.5+clamp(v,vec2(-3.9),vec2(3.9))*.125,1.);
}
