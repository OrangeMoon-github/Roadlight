shader_type spatial;
// Unified clear glass: subtle screen-space refraction + moderate mirror reflections of the
// street/buildings + glossy direct-sunlight glints/sheen; transparent with fresnel edge.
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
uniform float reflection : hint_range(0.0,4.0) = 1.5;
uniform float sky_variation : hint_range(0.0,1.0) = 0.5;
uniform float sun_glint : hint_range(0.0,4.0) = 1.0;
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap, repeat_disable;
global uniform vec3 glass_sun_dir;
global uniform vec3 glass_sun_color;
global uniform float glass_sun_power;
global uniform mat4 glass_view_m;
global uniform mat4 glass_proj_m;
varying vec3 local_pos;
varying vec3 world_pos;
void vertex(){ local_pos=VERTEX; world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }

// ---- Shared screen-space mirror reflection (buildings / street / lamps / trees) ----
uniform float ssr_strength : hint_range(0.0, 3.0) = 1.0;
uniform sampler2D ssr_depth : hint_depth_texture, filter_nearest, repeat_disable;
vec3 glass_ssr(vec3 wpos, vec3 rdir, mat4 view_m, mat4 proj_m, mat4 inv_proj, int max_steps, float step_mul, out float hit_out) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// GLES declares depth/screen samplers after helper functions. Keep sky glints.
	hit_out = 0.0;
	return vec3(0.0);
#else
	hit_out = 0.0;
	if (max_steps <= 0) { return vec3(0.0); }
	vec3 ro = wpos + rdir * 0.05;
	float t = 0.32;
	for (int i = 0; i < 18; i++) {
		if (i >= max_steps) { break; }
		vec3 p = ro + rdir * t;
		vec4 pv = view_m * vec4(p, 1.0);
		vec4 clip = proj_m * pv;
		if (clip.w <= 0.0001) { break; }
		vec2 uv = clip.xy / clip.w * 0.5 + 0.5;
		if (uv.x < 0.002 || uv.x > 0.998 || uv.y < 0.002 || uv.y > 0.998) { break; }
		float dr = texture(ssr_depth, uv).x;
		vec4 sv = inv_proj * vec4(uv * 2.0 - 1.0, dr, 1.0);
		sv /= sv.w;
		// Ignore the first-person player (held tool / viewmodel) which sits very close to the camera:
		// near-camera depth hits are skipped so player geometry never appears in glass reflections.
		if (sv.z > -1.35) {
			t += max(0.42, t * 0.20);
			continue;
		}
		float diff = pv.z - sv.z;
		float thick = max(0.30, t * 0.14);
		if (diff < thick && diff > -max(1.2, t * 0.45)) {
			float edge = smoothstep(0.0, 0.075, uv.x) * smoothstep(1.0, 0.925, uv.x)
				* smoothstep(0.0, 0.075, uv.y) * smoothstep(1.0, 0.925, uv.y);
			hit_out = edge;
			return textureLod(screen_texture, uv, 0.6).rgb * edge;
		}
		t += max(0.42, t * 0.20) * step_mul;
	}
	return vec3(0.0);
#endif
}

void fragment(){
	vec3 n=normalize(NORMAL);
	vec3 v=normalize(VIEW);
	if(dot(n,v)<0.0)n=-n; // double-sided glass: normal always faces the viewer
	float ndv=clamp(dot(n,v),0.0,1.0);
	float f=pow(1.0-ndv,fresnel_power);
	float R=0.085+0.915*f;
	// world-space normal & reflection -> soft sky / warm horizon gradient
	vec3 nw=normalize((INV_VIEW_MATRIX*vec4(n,0.0)).xyz);
	vec3 vw=normalize((INV_VIEW_MATRIX*vec4(v,0.0)).xyz);
	vec3 r=reflect(-vw,nw);
	float up=clamp(r.y*0.5+0.5,0.0,1.0);
	vec3 sky=mix(vec3(0.18,0.25,0.29),vec3(0.52,0.77,0.95),smoothstep(0.32,0.85,up));
	sky=mix(sky,vec3(1.0,0.85,0.64),(1.0-smoothstep(0.0,0.30,abs(r.y)))*0.42);
	float cloud=smoothstep(0.18,0.82,sin(r.x*4.9+0.7)*0.5+0.5)*smoothstep(0.22,0.86,sin(r.z*4.1-0.5)*0.5+0.5);
	sky=mix(sky,vec3(0.93,0.97,1.0),cloud*sky_variation*smoothstep(0.20,0.72,up));
	float sheen=smoothstep(0.66,1.0,r.y)*0.45 + cloud*sky_variation*0.18;
	// moderate mirror reflection of nearby buildings / street / trees (original strength)
	// distance-adaptive SSR: full 18 steps near, coarse 9 steps at 42-68m, sky/sun-only beyond 68m
	float cam_dist=distance(world_pos,CAMERA_POSITION_WORLD);
	int sr_steps=18;float sr_step_mul=1.0;float sr_fade=1.0;
	if(cam_dist>42.0){sr_steps=9;sr_step_mul=1.55;sr_fade=0.80;}
	if(cam_dist>68.0){sr_steps=0;sr_fade=0.0;}
	float sr_hit=0.0;
	vec3 sr_col=vec3(0.0);
	if(sr_steps>0){
		sr_col=glass_ssr(world_pos,r,glass_view_m,glass_proj_m,INV_PROJECTION_MATRIX,sr_steps,sr_step_mul,sr_hit);
		sr_col*=sr_fade;sr_hit*=sr_fade;
	}
	vec3 env=mix(sky*(1.0+sheen),sr_col*vec3(1.01,1.03,1.05),sr_hit);
	// slight screen-space refraction through the glass, stronger toward edges
	vec2 offset=n.xy*refraction*(0.50+R*0.60);
	vec3 behind=texture(screen_texture,SCREEN_UV+offset).rgb;
	vec3 glass_tint=mix(vec3(1.0),tint,tint_strength);
	vec3 base=behind*glass_tint;
	// direct sunlight reflection: tight sun glint + broad glossy sheen driven by sun direction/colour
	vec3 to_cam=normalize(CAMERA_POSITION_WORLD-world_pos);
	float ndvw=max(dot(nw,to_cam),0.0);
	vec3 sun_d=normalize(glass_sun_dir);
	vec3 hv=normalize(to_cam+sun_d);
	float ndh=max(dot(nw,hv),0.0);
	float core=pow(ndh,180.0);
	float gloss=pow(ndh,10.0);
	float sfres=pow(1.0-ndvw,3.0);
	float sun_pw=glass_sun_power*sun_glint;
	float sun_face=0.30+0.70*sfres;
	float glint=(core*4.2+gloss*0.72)*sun_face*sun_pw;
	vec3 sun_em=glass_sun_color*(glint*1.65+(0.11+0.40*sfres)*sun_pw*0.62);
	vec3 em=env*reflection*R + sr_col*sr_hit*ssr_strength*1.08 + sun_em;
	float a=opacity+R*edge_opacity+sr_hit*ssr_strength*0.12+core*sun_face*sun_pw*0.34;
	if(lens){
		float prism=0.5+0.5*cos(local_pos.x*360.0+local_pos.z*73.0);
		base=mix(vec3(0.36,0.48,0.52),vec3(0.92,0.95,0.90),prism*0.55);
		a=0.34+0.18*prism+R*0.38;
		em=env*(0.12+R*0.35)+sr_col*sr_hit*ssr_strength*0.30+sun_em*0.55;
		if(illuminated){
			base=mix(base,vec3(0.96,0.90,0.76),0.35);
			em+=vec3(1.0,0.86,0.58)*(0.95+prism*0.75);
			a=max(a,0.72);
		}
	}
	ALBEDO=base;
	ALPHA=clamp(a,0.0,0.95);
	ROUGHNESS=roughness;
	SPECULAR=0.68;
	METALLIC=0.0;
	CLEARCOAT=0.6;
	CLEARCOAT_ROUGHNESS=max(roughness*0.5,0.015);
	EMISSION=em;
}
