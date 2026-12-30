shader_type spatial;
render_mode cull_disabled, depth_draw_never, blend_mix;
// Quay storefront glass: teal glass + moderate street mirror reflections + sunlight glare.
uniform float reflection : hint_range(0.0,4.0) = 1.85;
uniform float sun_glint : hint_range(0.0,4.0) = 1.0;
uniform float night : hint_range(0.0,1.0) = 0.0;
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap, repeat_disable;
global uniform vec3 glass_sun_dir;
global uniform vec3 glass_sun_color;
global uniform float glass_sun_power;
global uniform mat4 glass_view_m;
global uniform mat4 glass_proj_m;
varying vec3 world_pos;
void vertex(){ world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }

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
	if(dot(n,v)<0.0)n=-n;
	float ndv=clamp(dot(n,v),0.0,1.0);
	float edge=pow(1.0-ndv,3.0);
	vec3 nw=normalize((INV_VIEW_MATRIX*vec4(n,0.0)).xyz);
	vec3 vw=normalize(world_pos-CAMERA_POSITION_WORLD);
	vec3 r=reflect(vw,nw);
	float sky=smoothstep(-.14,.24,r.y);
	vec3 sky_col=mix(vec3(.034,.076,.12),vec3(.44,.71,.94),sky);
	// moderate mirror reflection of street / opposite buildings / trees (original strength)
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
	vec3 refl=mix(sky_col*1.35,sr_col*vec3(1.02,1.04,1.07),sr_hit);
	// reflected sunlight glints + broad glossy sheen
	vec3 to_cam=normalize(CAMERA_POSITION_WORLD-world_pos);
	vec3 hv=normalize(to_cam+normalize(glass_sun_dir));
	float ndh=max(dot(nw,hv),0.0);
	float core=pow(ndh,150.0);
	float gloss=pow(ndh,9.0);
	float sfres=pow(1.0-ndv,2.5);
	float sun_pw=glass_sun_power*sun_glint;
	float sun_face=0.32+0.68*sfres;
	float glint=(core*4.6+gloss*0.82)*sun_face*sun_pw;
	vec3 sun_em=glass_sun_color*(glint*1.75+(0.12+0.42*sfres)*sun_pw*0.72);
	ALBEDO=vec3(.058,.19,.24);
	ROUGHNESS=.095;
	METALLIC=.26;
	EMISSION=sky_col*(.17+.45*edge)*0.72 + refl*reflection*(0.22+0.60*edge) + sr_col*sr_hit*ssr_strength*1.08 + sun_em
		+ vec3(.24,.13,.06)*night*(.18+.82*edge)*0.42;
	ALPHA=clamp(.16+.45*edge+sr_hit*ssr_strength*0.12+core*sun_face*sun_pw*0.32,0.0,0.93);
}
