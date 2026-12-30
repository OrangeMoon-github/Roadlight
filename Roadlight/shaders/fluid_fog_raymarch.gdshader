shader_type spatial;
// Fluid fog renderer (Ocarina-style): ray-marches a 2D shallow-water thickness map.
// Each pixel walks 32 segments from the fog box top/entry to the scene depth; each segment's
// fog thickness is interpolated linearly from the two endpoint samples and integrated
// analytically (no random jitter, no stair-step slices). The fog top has a soft ramp whose
// width grows with thickness, thick overhead fog self-shadows, and the fluid detail texture
// follows the simulated flow coordinates.
render_mode unshaded, blend_mix, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D sim_state_tex : filter_linear, repeat_disable;
uniform sampler3D mist_noise : repeat_enable, filter_linear;
uniform vec2 drift;
uniform float sim_time;
uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D height_tex : filter_linear, repeat_disable;
uniform vec4 map_rect = vec4(-7950.0, -2912.5, 0.0000625, 0.0001);

uniform vec2 sim_origin = vec2(-64.0, -156.0);
uniform vec2 sim_size = vec2(132.0, 236.0);
uniform float max_height = 5.5;
uniform float fog_amount = 0.0;
uniform float density_per_m = 0.56;
uniform float soft_top_fraction = 0.5;
uniform float min_soft_top = 0.30;
uniform float near_fade_start = 0.5;
uniform float near_fade_end = 2.4;
uniform float fog_y_min = -2.0;
uniform float fog_y_max = 12.0;
uniform float max_distance = 72.0;

uniform vec3 fog_tint = vec3(0.29, 0.41, 0.67);
uniform vec3 moon_tint = vec3(0.56, 0.72, 1.02);
uniform vec3 moon_dir = vec3(-0.22, 0.36, -0.68);
uniform float moon_strength = 0.0;
uniform float ambient_power = 0.14;
uniform float moon_power = 0.42;
uniform float lamp_power = 1.65;

uniform vec4 fluid_lamp_pos[4];
uniform vec4 fluid_lamp_col[4];
uniform int fluid_lamp_count = 0;

float terrain_h(vec2 xz) {
	vec2 uv = (xz - map_rect.xy) * map_rect.zw;
	if (uv.x > 0.001 && uv.x < 0.999 && uv.y > 0.001 && uv.y < 0.999) {
		return textureLod(height_tex,(uv*vec2(1599.,999.)+.5)/vec2(1600.,1000.),0.).r;
	}
	return 0.0;
}

// sample thickness (metres) and flowing detail noise at a world xz
vec4 fog_sample(vec2 xz, out vec2 parcel) {
	parcel=xz-drift;
	vec2 uv=clamp((xz-sim_origin)/sim_size,vec2(.003),vec2(.997));
	vec2 left=uv*vec2(.5,1.);
	vec3 field=textureLod(sim_state_tex,left,0.).rgb;
	float floor_y=terrain_h(xz);
	if(field.r<.031) return vec4(0.,0.,0.,floor_y);
	vec2 label=(textureLod(sim_state_tex,left+vec2(.5,0.),0.).rg-.5)*8.;
	vec2 flow=xz-drift+label;
	parcel=flow;
	vec2 vel=(field.gb-.5)*8.;
	float billow=textureLod(cloud_noise,flow*.038+vec2(0.,sim_time*.0011),0.).r;
	vec2 curled=flow+vec2(.94,-.68)*(billow-.5)-vel*.12;
	float fringe=textureLod(cloud_noise,curled*.117+vec2(.31,.63),.65).r;
	float body=smoothstep(.036,.27,field.r+.22*(billow-.51)+.08*(fringe-.5));
	float top=max(0.,field.r*(.61+.89*billow)+.115*(fringe-.5))*body;
	// Keep the crest under eye level even where colliding wakes pile up.
	float metres=top*max_height;
	metres=min(metres,.94)+.48*(1.-exp(-max(0.,metres-.94)/.48));
	return vec4(metres,billow,fringe,floor_y);
}

// antiderivative of clamp(x, 0, 1): G'(x) = clamp(x, 0, 1)
float clamp_antideriv(float x) {
	float c = clamp(x, 0.0, 1.0);
	return x * c - 0.5 * c * c;
}

// exact average of clamp(mix(g0, g1, s), 0, 1) over s in [0, 1]
float ramp_integral(float g0, float g1) {
	float d = g1 - g0;
	if (abs(d) < 1.0e-4) { return clamp((g0 + g1) * 0.5, 0.0, 1.0); }
	return (clamp_antideriv(g1) - clamp_antideriv(g0)) / d;
}

void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
	if (fog_amount > 0.001) {
		vec2 suv = SCREEN_UV;
		vec3 cam_pos = INV_VIEW_MATRIX[3].xyz;
		float depth_raw = texture(depth_tex, suv).x;
		#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		depth_raw=depth_raw*2.-1.;
		#endif
		vec4 ndc = vec4(suv * 2.0 - 1.0, depth_raw, 1.0);
		vec4 sview = INV_PROJECTION_MATRIX * ndc;
		sview /= max(.000001,sview.w);
		vec3 rd = normalize((INV_VIEW_MATRIX * vec4(normalize(sview.xyz), 0.0)).xyz);
		float raw_dist = length(sview.xyz);
		float scene_dist = min(raw_dist, max_distance);
		vec3 bmin = vec3(sim_origin.x, fog_y_min, sim_origin.y);
		vec3 bmax = vec3(sim_origin.x + sim_size.x, fog_y_max, sim_origin.y + sim_size.y);
		vec3 inv_rd = 1.0 / (rd + vec3(1.0e-5));
		vec3 ta = (bmin - cam_pos) * inv_rd;
		vec3 tb = (bmax - cam_pos) * inv_rd;
		vec3 tmn = min(ta, tb);
		vec3 tmx = max(ta, tb);
		float t0 = max(max(max(tmn.x, tmn.y), tmn.z), 0.0);
		float t1 = min(min(min(tmx.x, tmx.y), tmx.z), scene_dist);
		if (t1 > t0 + 0.12) {
			vec3 md = normalize(moon_dir);
			float cos_m = dot(rd, md);
			float phase = 0.32 + 0.72 * pow(clamp(cos_m, 0.0, 1.0), 3.0) + 0.28 * pow(clamp(-cos_m, 0.0, 1.0), 2.0);
			const int STEPS = 32;
			float span = t1 - t0;
			float dt_seg = span / float(STEPS);
			// endpoint samples (each interior point is shared by two segments -> STEPS+1 lookups)
			float t_cur = t0;
			vec3 p_cur = cam_pos + rd * t_cur;
			vec2 parcel, next_parcel;
			vec4 s_cur = fog_sample(p_cur.xz,parcel);
			float top_cur = s_cur.w + s_cur.x;
			vec3 acc = vec3(0.0);
			float trans = 1.0;
			for (int i = 0; i < STEPS; i++) {
				float u=float(i+1)/float(STEPS);
				float t_nxt=t0+span*u*(.32+.68*u);
				dt_seg=t_nxt-t_cur;
				vec3 p_nxt = cam_pos + rd * t_nxt;
				vec4 s_nxt = fog_sample(p_nxt.xz,next_parcel);
				float top_nxt = s_nxt.w + s_nxt.x;
				float thick_mid = max((s_cur.x + s_nxt.x) * 0.5, 0.02);
				float detail_mid = (s_cur.y + s_nxt.y) * 0.5;
				float detail_hi = (s_cur.z + s_nxt.z) * 0.5;
				float h0 = s_cur.w;
				float h1 = s_nxt.w;
				// Three vertical density layers built from the same thickness map, all integrated
				// analytically so there is no dithering or slicing:
				//  1) low ground-hugging veil up to ~50% thickness, soft top
				//  2) mid rolling bank (32%..78% thickness) gated by flowing detail d1
				//  3) upper curling wisps (60%..100% thickness) gated by flowing detail d2
				float soft1 = max(soft_top_fraction*thick_mid,min_soft_top);
				float g_low = ramp_integral((h0 + s_cur.x * 0.50 - p_cur.y) / soft1, (h1 + s_nxt.x * 0.50 - p_nxt.y) / soft1);
				float soft_mid = max(.15*thick_mid,.047);
				float mid_top = ramp_integral((h0 + s_cur.x * 0.78 - p_cur.y) / soft_mid, (h1 + s_nxt.x * 0.78 - p_nxt.y) / soft_mid);
				float mid_bot = ramp_integral((h0 + s_cur.x * 0.30 - p_cur.y) / soft_mid, (h1 + s_nxt.x * 0.30 - p_nxt.y) / soft_mid);
				float g_mid = max(mid_top - mid_bot, 0.0);
				float soft_hi = max(.124*thick_mid,.038);
				float hi_top = ramp_integral((h0 + s_cur.x - p_cur.y) / soft_hi, (h1 + s_nxt.x - p_nxt.y) / soft_hi);
				float hi_bot = ramp_integral((h0 + s_cur.x * 0.58 - p_cur.y) / soft_hi, (h1 + s_nxt.x * 0.58 - p_nxt.y) / soft_hi);
				float g_hi = max(hi_top - hi_bot, 0.0);
				float gate_mid = smoothstep(.25,.65,detail_hi);
				float gate_hi = smoothstep(.31,.70,detail_mid);
				float ramp = g_low * (0.78 + 0.28 * detail_mid)
					+ gate_mid * g_mid * 1.02 * (0.78 + 0.32 * detail_hi)
					+ gate_hi * g_hi * .94;
				// keep the ramp integral bounded like a density and preserve thick-fog opacity
				float below=ramp_integral((h0-p_cur.y)/soft1,(h1-p_nxt.y)/soft1);
				ramp=clamp(ramp-below,0.,1.25)*smoothstep(.025,.29,thick_mid);
				if (ramp > 0.0005) {
					float tm = t_cur + dt_seg * 0.5;
					float near_fade = smoothstep(near_fade_start, near_fade_end, tm);
					// Evaluate the actual 3D interior at the midpoint of this
					// interval. Drift follows the parcel; vertical shear turns
					// the upper lobes away from the base of each ridge.
					vec3 pm = (p_cur+p_nxt)*.5;
					float above=max(0.,pm.y-.5*(h0+h1));
					vec2 flow=(parcel+next_parcel)*.5;
					vec3 uvw=vec3(flow.x,above*1.85,flow.y)*.105;
					uvw.y-=sim_time*.007;
					uvw.xz+=vec2(detail_mid-.5,detail_hi-.5)*above*.114;
					float cell=textureLod(mist_noise,uvw,0.).r;
					float loft=smoothstep(.02,.84,above/thick_mid);
					float volume=mix(.82,1.15,cell)+loft*.64*(cell-.43);
					float seg_len = dt_seg*volume;
					float tau = density_per_m * seg_len * ramp * fog_amount * near_fade * (1.-smoothstep(33.,max_distance,tm));
					float a = 1.0 - exp(-tau);
					if (a > 0.0005) {
						float top_mid = 0.5 * (top_cur + top_nxt);
						float fmid = top_mid - pm.y; // height below fog top
						float depth = clamp(fmid / max(thick_mid, 0.15), 0.0, 1.0); // 0 top, 1 base
						// thick overhead fog self-shadows: deeper/under thicker mist = darker
						float side=(s_nxt.x-s_cur.x)/max(dt_seg,.035);
						float rim=clamp(side*cos_m*1.4,-.4,.7);
						// A short probe towards the moon shades the leeward
						// side even when the viewpoint turns along a bank.
						float cover=textureLod(mist_noise,uvw+md*.052,0.).r;
						float self_sh=exp(-depth*1.53)*(1.+rim)*clamp(1.+(cell-cover)*.79,.55,1.50);
						float top_w = 0.45 + 0.55 * (1.0 - depth);
						vec3 amb = fog_tint * ambient_power * top_w * (0.6 + 0.4 * self_sh);
						vec3 moon = moon_tint * moon_strength * moon_power * phase * top_w * (0.31 + 0.85 * self_sh);
						vec3 lamp = vec3(0.0);
						for (int li = 0; li < 4; li++) {
							if (li >= fluid_lamp_count) { break; }
							vec4 lp = fluid_lamp_pos[li];
							vec3 dl = pm - lp.xyz;
							float dd = length(dl);
							float att = clamp(1.0 - dd / max(lp.w, 0.5), 0.0, 1.0);
							att = att * att / (1.0 + dd * dd * 0.032);
							lamp += fluid_lamp_col[li].rgb * fluid_lamp_col[li].a * att;
						}
						vec3 light = amb + moon + lamp * lamp_power * top_w * (0.55 + 0.45 * self_sh);
						acc += trans * a * light;
						trans *= 1.0 - a;
						if (trans < 0.02) { break; }
					}
				}
				parcel=next_parcel;
				t_cur = t_nxt;
				p_cur = p_nxt;
				s_cur = s_nxt;
				top_cur = top_nxt;
			}
			float fog_a = clamp(1.0 - trans, 0.0, 0.79);
			if (fog_a > 0.001) {
				ALBEDO = acc / max(1.-trans, 0.001);
				if (OUTPUT_IS_SRGB) {
					// Scattering uses linear light. Compatibility blends in display space.
					vec3 c = max(ALBEDO,vec3(0.));
					ALBEDO = mix(12.92*c, 1.055*pow(c,vec3(1./2.4))-.055, step(vec3(.0031308),c));
				}
				ALPHA = fog_a;
			}
		}
	}
}
