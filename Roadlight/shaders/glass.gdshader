shader_type spatial;
// Unified clear glass: subtle screen-space refraction + fresnel transparency + natural sky/horizon reflection.
render_mode blend_mix, cull_disabled, depth_draw_never, specular_schlick_ggx;
uniform bool lens=false;
uniform bool illuminated=false;
uniform vec3 tint : source_color = vec3(0.78,0.92,0.95);
uniform float tint_strength : hint_range(0.0,1.0) = 0.40;
uniform float opacity : hint_range(0.0,1.0) = 0.065;
uniform float edge_opacity : hint_range(0.0,1.0) = 0.34;
uniform float fresnel_power : hint_range(1.0,8.0) = 3.2;
uniform float roughness : hint_range(0.0,1.0) = 0.040;
uniform float refraction : hint_range(0.0,0.08) = 0.012;
uniform float reflection : hint_range(0.0,4.0) = 1.4;
uniform float sky_variation : hint_range(0.0,1.0) = 0.5;
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap, repeat_disable;
varying vec3 local_pos;
void vertex(){ local_pos=VERTEX; }
void fragment(){
	vec3 n=normalize(NORMAL);
	vec3 v=normalize(VIEW);
	float ndv=clamp(dot(n,v),0.0,1.0);
	float f=pow(1.0-ndv,fresnel_power);
	float R=0.065+0.935*f; // glass fresnel response: ~6.5% face reflection, strong at grazing angles
	// world-space normal & reflection -> soft sky / warm horizon gradient
	vec3 nw=normalize((INV_VIEW_MATRIX*vec4(n,0.0)).xyz);
	vec3 vw=normalize((INV_VIEW_MATRIX*vec4(v,0.0)).xyz);
	vec3 r=reflect(-vw,nw);
	float up=clamp(r.y*0.5+0.5,0.0,1.0);
	vec3 sky=mix(vec3(0.18,0.25,0.29),vec3(0.52,0.77,0.95),smoothstep(0.32,0.85,up));
	// warm horizon band (properly bounded smoothstep)
	sky=mix(sky,vec3(1.0,0.85,0.64),(1.0-smoothstep(0.0,0.30,abs(r.y)))*0.42);
	// soft sky/cloud variation for large panes: brighter cool sky patches
	float cloud=smoothstep(0.18,0.82,sin(r.x*4.9+0.7)*0.5+0.5)*smoothstep(0.22,0.86,sin(r.z*4.1-0.5)*0.5+0.5);
	sky=mix(sky,vec3(0.93,0.97,1.0),cloud*sky_variation*smoothstep(0.20,0.72,up));
	// subtle top-sky sheen + broad warm highlight
	float sheen=smoothstep(0.66,1.0,r.y)*0.45 + cloud*sky_variation*0.18;
	// slight screen-space refraction through the glass, stronger toward edges
	vec2 offset=n.xy*refraction*(0.50+R*0.60);
	vec3 behind=texture(screen_texture,SCREEN_UV+offset).rgb;
	vec3 glass_tint=mix(vec3(1.0),tint,tint_strength);
	vec3 base=behind*glass_tint;
	vec3 em=sky*reflection*R*(1.0+sheen);
	float a=opacity+R*edge_opacity;
	if(lens){
		float prism=0.5+0.5*cos(local_pos.x*360.0+local_pos.z*73.0);
		base=mix(vec3(0.36,0.48,0.52),vec3(0.92,0.95,0.90),prism*0.55);
		a=0.34+0.18*prism+R*0.38;
		em=sky*(0.12+R*0.35);
		if(illuminated){
			base=mix(base,vec3(0.96,0.90,0.76),0.35);
			em+=vec3(1.0,0.86,0.58)*(0.95+prism*0.75);
			a=max(a,0.72);
		}
	}
	ALBEDO=base;
	ALPHA=clamp(a,0.0,0.96);
	ROUGHNESS=roughness;
	SPECULAR=0.68;
	METALLIC=0.0;
	CLEARCOAT=0.6;
	CLEARCOAT_ROUGHNESS=max(roughness*0.5,0.015);
	EMISSION=em;
}
