shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear;
uniform float force : hint_range(0.0,1.0) = 0.7;
uniform float phase = 0.0;
uniform vec3 field_color : source_color = vec3(0.2,0.96,0.83);
void fragment(){
	vec2 q = UV*2.0-1.0;
	float r = length(q);
	float a = atan(q.y,q.x+0.00001);
	float spin = 2.0*a - phase*2.15;
	float wave = r + 0.034*sin(3.0*a+phase*2.8)+0.02*sin(5.0*a-phase*1.9);
	float band = smoothstep(0.37,0.69,wave)*(1.0-smoothstep(0.72,0.98,wave));
	float edge = exp(-abs(wave-0.723)*74.0);
	float ribs = pow(0.5+0.5*cos(wave*46.0+phase*5.5+1.7*sin(spin)),7.0);
	float sweep = 0.5+0.5*cos(spin+2.7*wave);
	float mask = band*(0.27+0.73*sweep)*force;
	vec2 axis = vec2(q.x,-q.y)/max(0.01,r);
	vec2 bend = (axis*(0.75+0.25*cos(spin))+vec2(axis.y,-axis.x)*0.32*sin(spin))*mask/VIEWPORT_SIZE;
	vec2 lens = SCREEN_UV + bend*5.4;
	vec3 refracted = vec3(texture(scene,lens+3.3*bend).r,texture(scene,lens).g,texture(scene,lens-3.3*bend).b);
	ALBEDO = refracted+field_color*(0.085+0.55*ribs+1.55*edge)*mask;
	ALPHA = min(0.91,mask*1.85);
}
