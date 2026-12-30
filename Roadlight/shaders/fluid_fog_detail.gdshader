shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Right half of the persistent atlas. Store a signed residual in metres,
// not absolute world UVs (small sub-cell motions otherwise round to zero).
uniform sampler2D previous : hint_screen_texture, filter_linear, repeat_disable;
uniform vec2 sim_size;
uniform vec2 shift_uv;
uniform vec2 wind_vel;
uniform float dt;
uniform float reset_flag;
void fragment(){
	vec2 uv=UV+shift_uv;
	vec2 pad=SCREEN_PIXEL_SIZE*vec2(1.,.5);
	vec2 offset=vec2(0.);
	if(reset_flag<.5 && all(greaterThan(uv,pad)) && all(lessThan(uv,1.-pad))){
		vec2 vel=(textureLod(previous,uv*vec2(.5,1.),0.).gb-.5)*8.;
		vec2 back=clamp(uv-vel*dt/sim_size,pad,1.-pad);
		vec2 old=(textureLod(previous,vec2(.5,0.)+back*vec2(.5,1.),0.).rg-.5)*8.;
		offset=(old+(wind_vel-vel)*dt)*exp(-dt*.49);
	}
	COLOR=vec4(clamp(.5+offset*.125,vec2(0.),vec2(1.)),0.,1.);
}
