shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform sampler2D rear : source_color, filter_linear, repeat_disable;
void fragment(){
	vec2 p=UV-.5;
	vec2 corner=abs(p)-vec2(.42);
	if(length(max(corner,vec2(0.)))>.08)discard;
	vec2 uv=p*vec2(-1.,1.)*(.92+.16*dot(p,p))+.5;
	vec3 col=texture(rear,uv).rgb;
	ALBEDO=col*vec3(.89,.95,1.)*(1.-.26*dot(p,p))+.018;
}
