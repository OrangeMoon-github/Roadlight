shader_type spatial;
global uniform float night_amount;
render_mode cull_disabled, blend_mix, depth_draw_always;
// Stylised lake / sea / tarn / river water.
// - Real geometric wave displacement in the vertex shader (camera-following tessellated water
//   disc) + analytic per-pixel wave normals: surface light/dark, crest/trough shading and wave
//   shadows all come from the wave field itself, not from scrolling normal/wave textures.
// - Planar scene reflection (rendered from a mirrored camera into a SubViewport) reflects the
//   actual snowy mountains, sky clouds, trees and grass; wave normals distort the reflection.
// - Soft transparent shallow shore, wet pebble lakebed, slow tide and gentle lapping foam.
uniform sampler2D height_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D shore_tex : filter_linear_mipmap, repeat_disable;
uniform vec4 map_rect = vec4(-7950.0, -2912.5, 0.0000625, 0.0001);
const vec2 HGRID = vec2(1600.0, 1000.0);
const float CELL = 20.833333;
uniform int mode = 0;          // 0 lake, 1 sea, 2 tarn, 3 river, 4 fountain pools, 5 jets
uniform int sdf_channel = 0;   // 0 none, 1 waka, 2 glacier, 3 mist, 4 river
uniform vec3 shallow_color : source_color = vec3(0.30, 0.60, 0.52);
uniform vec3 deep_color : source_color = vec3(0.05, 0.22, 0.27);
uniform vec3 sand_color : source_color = vec3(0.64, 0.61, 0.53);
uniform vec3 foam_color : source_color = vec3(0.93, 0.95, 0.94);
uniform float depth_scale = 1.0;
uniform float wave_scale = 1.0;
// One tide height for visual water and CPU contact tests.
uniform float tide_offset = 0.0;
uniform int wake_count = 0;
uniform vec4 wake_bounds;
uniform vec4 wake_data[20]; // world xz, age in seconds, strength
uniform vec4 wake_vel[20];  // travel dir.xy, speed m/s (0 = circular splash), source width
uniform int trail_count = 0;
uniform vec4 trail_bounds;
uniform vec4 trail_data[12]; // current world xz, travel dir.xy
uniform vec4 trail_vel[12];  // speed, strength, source width, stop age
uniform float trail_len[12]; // wake length actually laid down by travel distance (m)

uniform float shore_softness = 0.10;
uniform vec2 flow_dir = vec2(1.0, 0.0);
uniform float flow_speed = 2.4;
uniform vec3 cloud_sun = vec3(0.0, 1.0, 0.0);
uniform vec4 cloud_shadow = vec4(0.0002, 0.32, 1200.0, 0.5);
uniform vec2 cloud_wind = vec2(11.0, -7.0);
uniform float cloud_time = 0.0;
uniform vec3 sky_zenith : source_color = vec3(0.07, 0.45, 0.80);
uniform vec3 sky_horizon : source_color = vec3(0.68, 0.85, 0.94);
uniform vec3 sky_cloud : source_color = vec3(1.0, 0.97, 0.90);
uniform vec3 sky_shade : source_color = vec3(0.55, 0.68, 0.78);
uniform vec3 sun_dir = vec3(0.45, 0.62, 0.35);
uniform vec3 sun_color : source_color = vec3(1.0, 0.95, 0.85);
uniform float sun_power = 1.0;
uniform float reflection_strength = 1.0;
uniform float fresnel_f0 = 0.02;
uniform float wind_wave = 1.0;
// unused legacy uniforms kept so existing material configuration stays compatible
uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;
uniform sampler3D cloud_volume : repeat_enable, filter_linear;
uniform sampler3D cloud_detail : repeat_enable, filter_linear;
uniform float cloud_detail_ready = 0.0;
uniform vec4 cloud_scales = vec4(0.0001613, 0.0009091, 0.30, 0.16);
uniform vec4 cloud_style = vec4(0.95, 0.36, 0.52, 0.004);
uniform float weather_scale = 0.000052;
uniform sampler2D wave_grad : repeat_enable, filter_linear_mipmap;
// planar reflection
uniform sampler2D reflection_tex : source_color, filter_linear, repeat_disable;
uniform mat4 refl_vp = mat4(1.0);
uniform float reflection_ready = 0.0;
uniform float reflection_gain = 0.72;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform vec3 tarn_mask = vec3(0.0, 0.0, 0.0); // xy = centre, z = radius

varying vec3 wpos;
varying vec2 ruv;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 u = fract(p);
	u = u * u * (3.0 - 2.0 * u);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}
float caustic_wave(vec2 p, float t) {
	vec2 q = p * 0.38 + vec2(t * 0.035, -t * 0.028);
	float w1 = vnoise(q + vec2(vnoise(q * 1.35 + vec2(t * 0.05, 0.0)), 0.0));
	float w2 = vnoise(q * 1.85 + vec2(0.0, vnoise(q * 1.15 - vec2(0.0, t * 0.04))));
	float r1 = 1.0 - abs(w1 * 2.0 - 1.0);
	float r2 = 1.0 - abs(w2 * 2.0 - 1.0);
	return pow(clamp(r1 * 0.62 + r2 * 0.38, 0.0, 1.0), 6.0);
}

vec2 h_uv(vec2 xz) {
	vec2 uv = (xz - map_rect.xy) * map_rect.zw;
	return (uv * (HGRID - vec2(1.0)) + vec2(0.5)) / HGRID;
}
float h_sample(vec2 xz) {
	return texture(height_tex, h_uv(xz)).r;
}
vec4 s_sample(vec2 xz) {
	vec2 uv = (xz - map_rect.xy) * map_rect.zw;
	return texture(shore_tex, uv);
}
float shore_channel(vec4 s) {
	float ch = s.r;
	if (sdf_channel == 2) ch = s.g;
	else if (sdf_channel == 3) ch = s.b;
	else if (sdf_channel == 4) ch = s.a;
	return ch;
}
// Contact ripple packets: real height (metres) + exact slope gradient + crest foam.
// - Circular pulses (entry / exit splashes): expanding ring train of crests and troughs.
// - Directional pulses (moving feet / objects / wheels): expanding V-shaped Kelvin wake cone
//   trailing behind the motion direction, with diverging arm wave packets and transverse waves.
const float WAKE_H_RING = 0.045;
const float WAKE_H_WAKE = 0.022;
const float WAKE_H_TRAIL = 0.068;
void contact_waves(vec2 p, float footprint, out vec2 grad, out float height, out float foam) {
	grad = vec2(0.0); height = 0.0; foam = 0.0;
	bool in_pulses = wake_count > 0 && footprint <= .39 &&
		!any(lessThan(p,wake_bounds.xy)) && !any(greaterThan(p,wake_bounds.zw));
	bool in_trails = trail_count > 0 && footprint <= .39 &&
		!any(lessThan(p,trail_bounds.xy)) && !any(greaterThan(p,trail_bounds.zw));
	if (!in_pulses && !in_trails) return;
	// ---------------- continuous V wake trails of moving bodies ----------------
	if (in_trails) {
		for (int j=0; j<trail_count; j++) {
			vec4 td=trail_data[j];
			vec4 tv=trail_vel[j];
			vec2 dir=td.zw;
			float dl=length(dir);
			if (dl < 0.5) continue;
			dir/=dl;
			vec2 perp=vec2(-dir.y,dir.x);
			vec2 d=p-td.xy;
			float behind=-dot(d,dir);
			float travel=tv.x;
			float strength=tv.y;
			float width=tv.z;
			float stop_age=tv.w;
			float L=clamp(trail_len[j], 0.0, 6.0);
			if (L < 0.08 || behind < 0.0 || behind > L) continue;
			float stop_fade=1.0-smoothstep(0.10,1.25,stop_age);
			if (stop_fade <= 0.001) continue;
			float spd=clamp(travel/4.0, 0.0, 1.0);
			// The whole wake grows from a tiny nascent ripple into the full V wedge as the body
			// travels: short/narrow/low waves near the start, scaling up over the first ~2.4m.
			float grow=smoothstep(0.0, 2.4, L);
			float size_mul=mix(0.26, 1.0, grow);
			float side=dot(d,perp);
			float lat=abs(side);
			// slower motion -> narrower V and tighter ripples; faster -> wider wedge, longer waves
			float cone_w=(0.045 + width*0.55)*size_mul + (0.30 + 0.075*spd)*behind*(0.52 + 0.48*grow);
			float along_env=smoothstep(0.0,0.16,behind)*(1.0-smoothstep(L*0.55,L,behind));
			float decay=1.0/(1.0+behind*0.18);
			float amp=strength*stop_fade*along_env*decay*(0.68 + 0.32*spd)*mix(0.20,1.0,grow);
			if (amp < 0.0005) continue;
			// organic amplitude/foam variation so the V ridges never look like ruler-straight strips
			float n1=vnoise(vec2(behind*1.65 + float(j)*4.3, lat*1.45 + 1.7));
			float n2=vnoise(vec2(behind*4.10 + float(j)*2.1, lat*3.20 + TIME*0.35));
			float break_arm=0.58 + 0.42*n1;
			// diverging V arms: continuous raised bow ridge modulated by travelling wave crests
			float edge=cone_w-lat;
			float arm_w=(0.095 + width*0.16)*mix(0.45,1.0,grow) + 0.040*behind;
			float arm_field=exp(-(edge*edge)/(arm_w*arm_w));
			float arm_k=6.283185/((0.34 + 0.065*travel + width*0.16)*mix(0.42,1.0,grow));
			float arm_phase=arm_k*(behind*0.88 + lat*0.47) - TIME*(2.6 + 1.2*travel) + float(j)*0.8 + n1*1.1;
			float arm_sin=sin(arm_phase);
			float arm_cos=cos(arm_phase);
			float ridge_amp=amp*0.96*break_arm;
			float osc_amp=amp*0.34*break_arm;
			vec2 lat_dir=perp*sign(side + 0.00001);
			vec2 arm_env_grad=arm_field*(2.0*edge/(arm_w*arm_w))*lat_dir;
			vec2 arm_gdir=dir*(0.88*arm_k) + lat_dir*(0.47*arm_k);
			grad+=(arm_env_grad*ridge_amp + arm_gdir*arm_cos*arm_field*osc_amp)*WAKE_H_TRAIL;
			height+=arm_field*(ridge_amp + arm_sin*osc_amp)*WAKE_H_TRAIL;
			// secondary inner featherlet ridge (Kelvin cusp line)
			float edge2=edge - (0.22 + width*0.16);
			float arm2_w=arm_w*1.35;
			float arm2=exp(-(edge2*edge2)/(arm2_w*arm2_w));
			float arm2_phase=arm_phase*1.17 + 1.1;
			float arm2_ridge=amp*0.38*break_arm;
			float arm2_osc=amp*0.17*break_arm;
			vec2 arm2_env_grad=arm2*(2.0*edge2/(arm2_w*arm2_w))*lat_dir;
			grad+=(arm2_env_grad*arm2_ridge + arm_gdir*cos(arm2_phase)*arm2*arm2_osc)*WAKE_H_TRAIL;
			height+=arm2*(arm2_ridge + sin(arm2_phase)*arm2_osc)*WAKE_H_TRAIL;
			// Kelvin transverse wave train arcing across the inside of the wedge
			float trans_mask=(1.0-smoothstep(cone_w*0.18,cone_w*0.97,lat))*smoothstep(0.08,0.50,behind);
			float kt=6.283185/((0.46 + 0.085*travel + 0.14*width)*mix(0.42,1.0,grow));
			float pt=kt*behind + sin(lat*2.5 + float(j)*1.7)*0.55 - TIME*(1.5 + 0.8*travel) + float(j)*0.45;
			float trans_amp=amp*0.80*trans_mask*(0.70 + 0.30*n1);
			grad+=(-dir*kt)*cos(pt)*trans_amp*WAKE_H_TRAIL;
			height+=sin(pt)*trans_amp*WAKE_H_TRAIL;
			// frothy turbulent trail hugging the centreline right behind the body
			float turb_w=0.034 + width*width*0.20;
			float turb=exp(-lat*lat/(turb_w*turb_w*2.0))*smoothstep(0.0,0.18,behind)*(1.0-smoothstep(0.9+width*2.2,2.4+width*2.6,behind));
			float tnoise=vnoise(vec2(behind*8.0 + TIME*0.8, lat*12.0 + float(j)*3.0));
			height+=turb*amp*(tnoise-0.5)*0.012;
			// wispy broken foam along arms + turbulent centreline froth
			float arm_crest=smoothstep(0.20,0.88,arm_sin*0.5+0.5);
			float arm_foam_gate=smoothstep(0.18,0.78,n2 + 0.28*n1);
			foam=max(foam,arm_field*(0.12+0.24*arm_crest)*amp*0.72*arm_foam_gate*mix(0.35,1.0,grow));
			foam=max(foam,arm2*(0.08+0.14*arm_crest)*amp*0.48*arm_foam_gate*mix(0.35,1.0,grow));
			foam=max(foam,turb*amp*(0.20+0.58*tnoise)*0.86*mix(0.45,1.0,grow));
		}
	}
	if (!in_pulses) { grad=clamp(grad,vec2(-.65),vec2(.65)); height=clamp(height,-.085,.085); foam=clamp(foam,0.0,1.0); return; }
	for (int i=0; i<wake_count; i++) {
		vec4 pulse=wake_data[i];
		vec4 vel=wake_vel[i];
		float age=pulse.z;
		float force=pulse.w;
		vec2 d=p-pulse.xy;
		vec2 dir=vel.xy;
		float travel=vel.z;
		float width=vel.w;
		if (travel > 0.05 && dot(dir,dir) > 0.25) {
			// ---------------- directional V wake cone ----------------
			vec2 perp=vec2(-dir.y,dir.x);
			float behind=-dot(d,dir);
			if (behind < -0.35 || behind > 11.0) continue;
			float side=dot(d,perp);
			float lat=abs(side);
			float spread=0.35 + 0.03*force;
			float cone_w=0.050 + width*0.28 + spread*max(behind,0.0);
			float body_len=0.35 + age*(0.75 + travel*0.34) + width*0.7;
			float fade=(1.0-smoothstep(.55,2.15,age))*smoothstep(.0,.07,age);
			if (fade<=0.001) continue;
			float behind_mask=smoothstep(0.0,.10,behind)*(1.0-smoothstep(body_len*.62,body_len,behind));
			float decay=1.0/(1.0+behind*0.42+age*0.55);
			float amp=force*fade*behind_mask*decay;
			if (amp < 0.0005) continue;
			// two diverging arm wave packets along the cone edges
			float edge=cone_w-lat;
			float arm_w=0.032 + width*0.07 + age*0.020;
			float arm_mask=exp(-(edge*edge)/(arm_w*arm_w));
			float arm_k=6.283185/(0.42 + 0.08*force + 0.020*width);
			float arm_phase=arm_k*(behind*0.88 + lat*0.47) - age*(3.0 + 1.4*travel) + float(i)*0.60;
			float arm_sin=sin(arm_phase);
			float arm_cos=cos(arm_phase);
			float arm_amp=amp*0.72;
			vec2 lat_dir=perp*sign(side + 0.00001);
			vec2 arm_gdir=dir*(0.88*arm_k) + lat_dir*(0.47*arm_k);
			grad+=arm_gdir*arm_cos*arm_mask*arm_amp*WAKE_H_WAKE;
			height+=arm_sin*arm_mask*arm_amp;
			// Kelvin transverse wave train inside the wedge
			float trans_mask=(1.0-smoothstep(cone_w*0.35,cone_w*0.95,lat))*smoothstep(0.04,0.42,behind);
			float kt=6.283185/(0.55 + 0.12*force);
			float pt=kt*behind - age*(2.0 + 1.1*travel);
			float trans_amp=amp*0.32*trans_mask;
			grad+=(-dir*kt)*cos(pt)*trans_amp*WAKE_H_WAKE;
			height+=sin(pt)*trans_amp;
			// breaking crest foam on the arms + churn near the source
			float arm_crest=smoothstep(0.25,0.85,arm_sin*0.5+0.5);
			float foam_arm=arm_mask*arm_crest*amp*0.55;
			float churn=(1.0-smoothstep(0.0,0.28+width*0.4,behind))*amp*0.42*smoothstep(0.0,0.05,behind);
			foam=max(foam,(foam_arm+churn)*0.62);
		} else {
			// ---------------- circular splash ring train ----------------
			if (mode==3) d-=flow_dir*age*.42;
			float radius=.065+age*(1.38+.88*force);
			float r0=length(d);
			float ang=atan(d.y,d.x);
			float wobble=0.028*sin(ang*3.0+age*1.6+float(i)*1.3)+0.018*sin(ang*5.0-age*2.2+float(i));
			float r=r0+wobble*(0.40+radius*0.35);
			float x=r-radius;
			float spacing=.245+.16*force+.039*age;
			if (x>.66*spacing || x< -2.7*spacing) continue;
			float u=x/spacing;
			float envelope=(1.-smoothstep(.03,.65,u))*smoothstep(-2.7,-.05,u);
			float fade=(1.-smoothstep(.28,2.15,age))*smoothstep(.0,.055,age);
			float amp=force*envelope*fade*smoothstep(.0,.09,r)/(1.+.66*radius);
			float phase=6.283185*u;
			float cpi=cos(phase);
			float spi=sin(phase);
			float hscale=amp*WAKE_H_RING;
			height+=cpi*hscale;
			grad+=d/max(r0,.001)*(-spi*hscale*(6.283185/spacing));
			// secondary capillary ring train between main crests
			float spacing2=spacing*.52;
			float u2=(x+spacing*.24)/spacing2;
			if (u2<.60 && u2> -3.4) {
				float env2=(1.-smoothstep(.08,.55,u2))*smoothstep(-3.4,-.05,u2);
				float amp2=force*env2*fade*smoothstep(.0,.07,r0)/(1.+.80*radius)*.24;
				float ph2=6.283185*u2;
				float h2=cos(ph2)*amp2*WAKE_H_RING*.72;
				height+=h2;
				grad+=d/max(r0,.001)*(-sin(ph2)*h2*(6.283185/spacing2));
			}
			float front=(1.-smoothstep(.08,.42,u))*smoothstep(-1.0,.0,u);
			float crest=smoothstep(.28,.85,cpi);
			foam=max(foam,crest*front*amp*.10);
		}
	}
	float footprint_fade=1.0-smoothstep(.085,.39,footprint);
	grad=clamp(grad,vec2(-.50),vec2(.50))*footprint_fade;
	height=clamp(height*footprint_fade,-.060,.060);
	foam=clamp(foam,0.0,1.0)*footprint_fade;
}

// ---------------- analytic wave field (shared by vertex geometry & fragment normals) ----------------
void wave_h(inout vec2 g, inout float h, vec2 p, vec2 dir, float wl, float amp, float speed, float t) {
	float k = 6.28318 / wl;
	float ph = dot(dir, p) * k + t * speed;
	g += dir * (k * amp * cos(ph));
	h += amp * sin(ph);
}
void lake_wave_field(vec2 p, float t, float ws, float fine_amt, float gust, out vec2 g, out float h) {
	g = vec2(0.0); h = 0.0;
	vec2 wd = normalize(cloud_wind + vec2(0.0001));
	vec2 wp = vec2(-wd.y, wd.x);
	// long gentle swell -> medium wind waves; all real analytic geometry near the camera
	wave_h(g, h, p, normalize(wd * 0.95 + wp * 0.30), 23.0 * ws, 0.150, 0.58, t + 0.4);
	wave_h(g, h, p, normalize(wd * 0.95 + wp * 0.30), 14.5 * ws, 0.110, 0.80, t);
	wave_h(g, h, p, normalize(wd * 0.80 + wp * 0.58), 9.0 * ws, 0.070, 1.02, t);
	wave_h(g, h, p, normalize(wd * 0.92 - wp * 0.38), 5.6 * ws, 0.034, 1.30, t);
	wave_h(g, h, p, normalize(wd * 0.55 + wp * 0.82), 3.5 * ws, 0.015 * (0.35 + 0.65 * fine_amt), 1.72, t);
	wave_h(g, h, p, normalize(wd * 0.72 - wp * 0.65), 2.2 * ws, 0.007 * fine_amt, 2.20, t);
	wave_h(g, h, p, normalize(wd * 0.35 + wp * 0.93), 1.4 * ws, 0.0035 * fine_amt, 2.80, t + 1.7);
	wave_h(g, h, p, normalize(wd * 0.85 - wp * 0.25), 0.85 * ws, 0.0018 * fine_amt, 3.50, t + 0.6);
	g *= gust;
	h *= gust;
}
// Waka has a short fetch. Only the broad swells displace the radial mesh.
// A moving, curved wind front breaks the smaller crests into short groups.
// The pixel footprint filters the normal spectrum before it can shimmer.
void waka_waves(vec2 p, float t, float gust, float pixel, out vec2 g, out float h) {
	vec2 wind = normalize(cloud_wind + vec2(0.0001));
	vec2 side = vec2(-wind.y, wind.x);
	vec2 uv = vec2(dot(p,wind),dot(p,side));
	vec2 drift = uv - vec2(t * 0.69, 0.0);
	float patch = vnoise(drift * vec2(0.023,0.046));
	float bend = vnoise(drift * vec2(0.058,0.091) + vec2(4.9,2.2));
	vec2 q = uv + vec2(3.8 * patch + 1.36 * bend, 2.1 * bend);
	float wind_gain = mix(0.42,1.18,smoothstep(0.20,0.81,patch)) * gust * clamp(wind_wave,.70,1.35);
	vec2 slope = vec2(0.);
	h = 0.;
	wave_h(slope,h,q,vec2(.985,.173),17.6,.054,-1.85,t);
	wave_h(slope,h,q,vec2(.861,-.509),10.3,.033,-2.42,t);
	wave_h(slope,h,q,vec2(.712,.702),6.9,.014,-2.98,t);
	h *= wind_gain;
	slope *= wind_gain * (1. - smoothstep(1.5,7.,pixel));
	if (pixel < 1.65) {
		float micro = vnoise(drift * vec2(.29,.53) + t*.039);
		// Short ripples lose phase across the wind. Two cross-running
		// noise bands break up long edges even in oblique reflections.
		vec2 crosswind = vec2(.84*uv.x+.54*uv.y, -.54*uv.x+.84*uv.y);
		float eddy = vnoise(crosswind*vec2(.54,.87) - vec2(t*.45,t*.07));
		vec2 r = q + vec2(1.28 * micro,.78 * eddy);
		vec2 ripple = vec2(0.);
		float fine = 0.;
		wave_h(ripple,fine,r,vec2(.972,-.235),3.18,.013,-4.16,t);
		wave_h(ripple,fine,r,vec2(.902,.432),1.74,.007,-5.42,t);
		vec2 fine_flow = uv - vec2(t*.94,t*.08);
		float short_wave = vnoise(fine_flow*vec2(2.5,1.1) + micro*2.) - .5;
		float crossed = vnoise(crosswind*vec2(3.85,1.9) + eddy*1.6 - vec2(t*2.68,t*.14)) - .5;
		vec2 capillary = vec2(.068*short_wave+.045*crossed,.038*crossed-.014*short_wave);
		ripple *= .48 + .71*eddy;
		slope += wind_gain * (.53 + .74 * micro) * (
			ripple * (1. - smoothstep(.29,1.65,pixel)) +
			capillary * (1. - smoothstep(.048,.32,pixel)));
	}
	g = wind*slope.x + side*slope.y;
}

float gust_at(vec2 p, float t) {
	vec2 wd = normalize(cloud_wind + vec2(0.0001));
	vec2 wp = vec2(-wd.y, wd.x);
	return 0.80 + 0.26 * vnoise(p * 0.038 + wd * t * 0.038) + 0.10 * vnoise(p * 0.105 - wp * t * 0.028);
}
float lake_ws() {
	return wave_scale * (mode == 1 ? 1.35 : (mode == 2 ? 0.72 : 1.0));
}

// Solaria. UV.x is the receiving tier, XZ are metres from the pedestal.
// The same field displaces the mesh and perturbs transmission and reflections.
void fountain_field(vec2 q, float tier, float t, float px, out vec2 g, out float h, out float spray) {
	waka_waves(q*5.2,t,.82,px*5.2,g,h);
	h *= .102;
	g *= .5304;
	spray = 0.;
	if (tier > 1.5) return;
	float radius = tier < .5 ? 2.120 : 1.316;
	float reach = tier < .5 ? .78 : .44;
	float k = tier < .5 ? 25. : 36.;
	float aa = 1.-smoothstep(.032,.116,px);
	for(int i=0;i<8;i++){
		float a = float(i)*.7853981634;
		vec2 delta = q - vec2(sin(a),cos(a))*radius;
		float d = length(delta);
		if(d>reach) continue;
		float phase = k*d - t*9.4 + sin(a*3.+t*1.8)*.56;
		float fade = 1.-d/reach;
		float amp = .012*aa*fade*fade;
		h += amp*sin(phase);
		g += (delta/max(.025,d))*amp*(k*cos(phase)-2.*sin(phase)/max(.001,reach-d));
		spray = max(spray, (1.-smoothstep(.026,.195,d))*(.78+.22*cos(phase)));
	}
}

void vertex() {
	vec2 p_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	float t = TIME;
	float tide = tide_offset;
	float base_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	float bed0 = mode>=4 ? base_y-.32 : h_sample(p_world);
	float depth0 = base_y + tide - bed0;
	float disp = 0.0;
	if (mode == 4) {
		vec2 slope;
		float spray;
		fountain_field(VERTEX.xz,UV.x,t,0.,slope,disp,spray);
	} else if (mode < 3) {
		float sdf = 1.0;
		if (sdf_channel > 0) sdf = smoothstep(0.408, 0.520, shore_channel(s_sample(p_world)));
		// waves are attenuated in very shallow water and far from camera (tessellation gets coarse)
		float shore_atten = smoothstep(0.0, 1.8, depth0) * mix(0.55, 1.0, sdf);
		float cam_dist = length(p_world - CAMERA_POSITION_WORLD.xz);
		float geo_atten = 1.0 - smoothstep(35.0, 150.0, cam_dist);
		vec2 g; float h;
		if (mode == 0 && sdf_channel == 1) {
			waka_waves(p_world,t,gust_at(p_world,t),2.,g,h);
			geo_atten = 1. - smoothstep(12.,49.,cam_dist);
		} else {
			lake_wave_field(p_world, t, lake_ws(), 0.0, gust_at(p_world, t), g, h);
		}
		disp = tide + h * shore_atten * geo_atten;
	}
	// real geometric contact ripple / V-wake relief near the camera (same height field as the fragment shading)
	float wake_disp = 0.0;
	if (wake_count > 0 || trail_count > 0) {
		float cam_w = length(p_world - CAMERA_POSITION_WORLD.xz);
		float geo_w = (1.0 - smoothstep(3.5, 9.5, cam_w)) * smoothstep(0.012, 0.13, depth0);
		if (geo_w > 0.002) {
			vec2 wg; float wh; float wf;
			contact_waves(p_world, 0.0, wg, wh, wf);
			wake_disp = wh * geo_w;
		}
	}
	VERTEX.y += disp + wake_disp;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ruv = UV;
}

void fragment() {
	vec2 p = wpos.xz;
	float t = TIME;
	float tide = tide_offset;
	bool pool = mode == 4;
	bool jet = mode == 5;
	bool fountain = pool || jet;
	bool waka = fountain || (mode == 0 && sdf_channel == 1);
	vec3 local = wpos - NODE_POSITION_WORLD;
	float pixel = max(length(dFdx(p)),length(dFdy(p)));
	float bed = fountain ? wpos.y - (jet ? .082 : (ruv.x < .5 ? .399 : .18)) : h_sample(p);
	// actual displaced surface height carries waves + tide; waterline is the real geometric intersection
	float depth = wpos.y - bed;
	float shore_ch = 1.0;
	if (sdf_channel > 0) shore_ch = shore_channel(s_sample(p));
	float sdf_alpha = 1.0;
	if (sdf_channel > 0) {
		if (shore_ch < 0.402) discard;
		sdf_alpha = smoothstep(0.406, 0.452, shore_ch);
	}
	if (mode == 2 && tarn_mask.z > 0.0) {
		float td = length(p - tarn_mask.xy);
		if (td > tarn_mask.z) discard;
		sdf_alpha *= 1.0 - smoothstep(tarn_mask.z * 0.84, tarn_mask.z, td);
	}
	if (mode == 3) {
		if (ruv.x < 0.01 || ruv.x > 0.99) discard;
	}
	if (depth < -0.42) discard;
	float shore_fac = 1.0;
	if (sdf_channel > 0) shore_fac = smoothstep(0.430, 0.575, shore_ch);
	// mirror the vertex attenuation so shading/wave fields match the geometry
	float ws_geo = lake_ws();
	float gust = gust_at(p, t);
	float geo_depth = max(depth - tide, 0.0);
	float wave_atten = 1.0;
	if (mode != 3) wave_atten = smoothstep(0.0, 1.8, geo_depth) * mix(0.55, 1.0, shore_fac);
	float eff_depth = max(depth, 0.0) * mix(0.38, 1.0, shore_fac);
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	float detail = clamp(1.0 - dist / 240.0, 0.0, 1.0);
	vec2 wd = normalize(cloud_wind + vec2(0.0001));
	vec2 wp = vec2(-wd.y, wd.x);

	// ---------------- analytic wave normals / height (no wave textures) ----------------
	vec2 g = vec2(0.0);
	vec2 g_refr = vec2(0.0);
	float h = 0.0;
	float hn = 0.0;
	float spray = 0.;
	if (pool) {
		fountain_field(local.xz,ruv.x,t,pixel,g,h,spray);
		g_refr = g;
		hn = h/.02;
	} else if (jet) {
		// Accelerating strands: equal phases travel with equal flight time.
		float fall = (ruv.x < 1.5 ? 1.680 : 2.756)-local.y;
		float flight = sqrt(max(.001,fall)/4.905);
		hn = sin((flight-t)*43.+vnoise(p*4.)*6.);
	} else if (mode == 3) {
		// river: analytic flow-aligned ripples
		vec2 fd = normalize(flow_dir + vec2(0.0001));
		vec2 cd = vec2(-fd.y, fd.x);
		float phase = t * flow_speed;
		wave_h(g, h, p, fd, 6.5, 0.034, 1.8, phase);
		wave_h(g, h, p, normalize(fd * 0.5 + cd), 3.1, 0.018, 2.6, phase * 1.35);
		wave_h(g, h, p, normalize(fd * 0.7 - cd), 1.8, 0.010, 3.4, phase * 1.8);
		wave_h(g, h, p, cd, 1.05, 0.005 * detail, 2.8, t * 3.0);
		wave_h(g, h, p, normalize(fd + cd * 0.4), 0.56, 0.0024 * detail, 4.2, t * 4.6);
		g *= gust * wave_scale * mix(0.35, 1.0, smoothstep(0.0, 0.35, eff_depth));
		h *= gust * wave_scale;
		hn = h / max(0.06 * gust * wave_scale, 0.02);
	} else {
		if (waka) {
			waka_waves(p,t,gust,pixel,g,h);
			g_refr = g;
		} else {
			lake_wave_field(p,t,ws_geo,1.0,gust,g,h);
		}
		h *= wave_atten;
		g *= mix(0.30, 1.0, smoothstep(0.0, 0.75, eff_depth)) * mix(0.35, 1.0, mix(0.45, 1.0, wave_atten));
		hn = h / max((waka ? .115 : .30) * gust * ws_geo, 0.05);
	}
	vec3 Nw = normalize(vec3(-g.x, 1.0, -g.y));

	// natural wave-driven shading: wave self-shadow toward sun + crest/trough relief from normals
	vec3 sun_d = normalize(sun_dir);
	vec3 to_cam = normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 V = -to_cam;
	float wave_shadow = 1.0;
	float relief = 1.0;
	if (waka) {
		// Preserve the reflected landscape instead of painting dark bands
		// under every travelling crest in deep water.
		float facing = dot(Nw.xz, sun_d.xz);
		wave_shadow = .97 + .03 * smoothstep(-.085,.085,facing);
		relief = 1. + .48*facing + .045*hn;
	} else if (mode != 3) {
		vec2 sdir = normalize(sun_d.xz + vec2(0.0001));
		vec2 gp; float gp_h;
		lake_wave_field(p + sdir * 3.2, t, ws_geo, 0.35, gust, gp, gp_h);
		gp_h *= wave_atten;
		wave_shadow = mix(0.60, 1.0, smoothstep(-0.10, 0.115, h - gp_h));
		float sun_slope = dot(Nw.xz, sdir);
		relief = clamp(0.84 + 0.16 * Nw.y + 0.42 * sun_slope + 0.22 * smoothstep(-0.12, 0.16, hn), 0.58, 1.26);
		g = g * mix(0.55, 1.0, wave_atten);
		Nw = normalize(vec3(-g.x, 1.0, -g.y));
	}
	vec2 wake_g=vec2(0.0); float wake_h=0.0; float wake_foam=0.0;
	contact_waves(p,pixel,wake_g,wake_h,wake_foam);
	float wake_depth=smoothstep(.012,.13,depth);
	wake_g*=wake_depth; wake_h*=wake_depth; wake_foam*=smoothstep(.02,.12,depth);
	g += wake_g;
	g_refr += wake_g * 1.18;
	Nw = normalize(vec3(-g.x, 1., -g.y));
	if (jet) {
		vec3 skin = mat3(INV_VIEW_MATRIX)*NORMAL;
		Nw = normalize(skin + vec3(.06,.17,.05)*hn);
		if(dot(Nw,V)<0.) Nw = -Nw;
		g_refr = Nw.xz*.15;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(Nw, 0.0)).xyz);

	// ---------------- optical depth: clear shallow over pebble bed -> deep green-teal ----------
	float dsc = eff_depth * depth_scale;
	float k = 1.0 - exp(-dsc * 0.95);
	vec3 wet_sand = sand_color * mix(0.34, 0.72, smoothstep(0.0, 0.30, eff_depth));
	vec3 bottom = wet_sand * exp(-dsc * vec3(0.84, 0.33, 0.23));
	float ca = caustic_wave(fountain ? local.xz*7.+Nw.xz*.6 : p + Nw.xz*.7, t);
	float ca_mask = smoothstep(0.06, 0.62, exp(-dsc * 0.48)) * smoothstep(0.04, 0.36, eff_depth);
	bottom *= 0.94 + 0.16 * ca * ca_mask;
	vec3 body = mix(shallow_color, deep_color, clamp(pow(k, 0.78) * 0.94 + 0.03, 0.0, 1.0));
	body *= 0.95 + 0.08 * vnoise(p * 0.010 + vec2(t * 0.006, -t * 0.004));
	vec3 water_col = mix(bottom, body, smoothstep(0.0, 0.40, k));
	// ---------------- shallow refraction + chromatic dispersion ----------------
	// The real opaque lakebed/scene (screen texture) is refracted through the wavy water surface:
	// R/G/B sample at slightly different offsets, creating natural dispersion fringes in the shallows.
	if (mode != 3) {
		float refr_fac = 1.0 - smoothstep(0.04, 3.5, depth);
		if (refr_fac > 0.001) {
			// use the full analytic wave slope for refraction even in shallow water (where the
			// surface normal itself is calmed), so pebbles visibly wobble under the waves
			vec2 rn = normalize(g_refr * 1.35 + g * 0.45 + vec2(0.0001));
			vec2 rdir = (rn + vec2(Nw.x, Nw.z) * 0.55) * (0.195 + 0.070 * wave_scale) * refr_fac;
			rdir += vec2(vnoise(p * 2.6 + wd * t * 0.9) - 0.5, vnoise(p * 2.6 - wp * t * 0.8 + 3.7) - 0.5) * 0.032 * refr_fac;
			if (waka) {
				// A bounded offset keeps the RGB split over the actual stones.
				vec2 slope_view = (mat3(VIEW_MATRIX)*vec3(g_refr.x,0.,g_refr.y)).xy;
				rdir = slope_view * vec2(.100,-.165) * refr_fac * smoothstep(.0,.13,depth);
			}
			if (fountain) {
				// Keep refraction inside the narrow lip, even in wide shots.
				rdir *= .46*clamp(3.5/max(dist,.1),.10,1.);
				if (jet) rdir = (mat3(VIEW_MATRIX)*Nw).xy*vec2(.006,-.009)*min(1.,3./max(.1,dist));
			}
			vec2 suv = SCREEN_UV;
			vec3 refr;
			refr.r = texture(screen_tex, clamp(suv + rdir * 0.48, vec2(0.002), vec2(0.998))).r;
			refr.g = texture(screen_tex, clamp(suv + rdir * 1.00, vec2(0.002), vec2(0.998))).g;
			refr.b = texture(screen_tex, clamp(suv + rdir * 1.66, vec2(0.002), vec2(0.998))).b;
			// stronger water absorption & scatter: red absorbed fastest -> rich clear teal-jade
			// shallows over pale pebbles (also gives white shore foam clear contrast)
			vec3 absorb = exp(-max(depth, 0.0) * depth_scale * vec3(1.42, 0.38, 0.24));
			vec3 refr_col = refr * absorb * 0.95 + shallow_color * 0.09 + shallow_color * (1.0 - exp(-max(depth, 0.0) * depth_scale * 2.2)) * 0.48;
			// progressively replace fake bottom/sand body with true refracted scene in shallows
			float refr_mix = refr_fac * (1.0 - smoothstep(1.15, 3.00, depth) * 0.40);
			water_col = mix(water_col, refr_col, clamp(refr_mix, 0.0, 0.95));
			// chromatic dispersion accent along pebble/channel edges in very shallow water
			vec3 fr_r = texture(screen_tex, clamp(suv + rdir * 0.42, vec2(0.002), vec2(0.998))).rgb;
			vec3 fr_b = texture(screen_tex, clamp(suv + rdir * 1.75, vec2(0.002), vec2(0.998))).rgb;
			float disp_w = (1.0 - smoothstep(0.06, 1.55, depth)) * (0.26 + 0.22 * smoothstep(0.02, 0.14, length(Nw.xz)));
			water_col += (fr_r - fr_b) * vec3(0.28, 0.02, -0.20) * disp_w;
		}
	}
	if (fountain) {
		water_col = mix(water_col,body,jet ? .36 : .25);
		water_col += vec3(.35,.68,.62)*ca*sun_power*(jet ? .055 : .23);
	}
	// wave-generated light/dark: crests catch warm light, troughs & sun-shadowed faces darken
	float wake_hn=clamp(wake_h/.034,-1.5,1.5);
	float wake_crest=smoothstep(.08,.80,wake_hn);
	float wake_trough=smoothstep(.05,.80,-wake_hn);
	float wake_sun=clamp(dot(Nw,sun_d),0.0,1.0);
	water_col *= wave_shadow * relief * (1.0 + wake_hn*.36 - wake_trough*.22 + wake_foam*.045);
	// physical crest scattering + sunlit tips of the ripple geometry
	water_col += vec3(.34,.68,.68) * wake_crest * (.08 + .16*wake_sun) * wake_depth;
	water_col *= 1.0 - wake_foam*.045;
	// wet, darker teal rim right at the waterline gives the white lapping foam clear contrast
	float foam_slope_f = 1.0;
	if (mode < 3) {
		float hx0 = h_sample(p + vec2(1.4, 0.0)) - h_sample(p - vec2(1.4, 0.0));
		float hz0 = h_sample(p + vec2(0.0, 1.4)) - h_sample(p - vec2(0.0, 1.4));
		foam_slope_f = clamp(length(vec2(hx0, hz0)) / 2.8 / 0.055, 0.36, 1.35);
		float we_w = max((0.075 + 0.026 * sin(t * 1.15 + vnoise(p * 0.24) * 4.5 + tide * 6.0)) * foam_slope_f, 0.018);
		// darker wet-teal halo just inside the waterline so the white foam pops clearly
		float wet_edge = smoothstep(-0.006, max(0.002, we_w * 0.15), depth) * (1.0 - smoothstep(we_w * 1.3, we_w * 6.5, max(depth, 0.0)));
		water_col = mix(water_col, water_col * vec3(0.58, 0.78, 0.80), wet_edge * 0.62);
	}
	float crest = smoothstep(0.18, 0.82, hn) * smoothstep(0.06, 0.42, eff_depth);
	float backlit = max(dot(to_cam, sun_d), 0.0);
	water_col += mix(shallow_color, vec3(0.72, 1.0, 0.86), 0.45) * crest * (0.14 + 0.48 * backlit) * wave_scale * 0.22 * wave_shadow;

	// ---------------- foam: soft lapping shore bands + thin waterline lace ----------------
	float foam = 0.0;
	float foam_lace = 0.0;
	if (fountain) {
		foam_lace = vnoise(local.xz*38.+vec2(t*2.,-t*1.7));
		foam = spray*(.35+.63*foam_lace);
		if(jet) foam = .08+.1*hn*hn;
	} else if (mode == 3) {
		float edge = 1.0 - smoothstep(0.0, 0.34, eff_depth);
		float along = dot(p, normalize(flow_dir + vec2(0.0001)));
		float across = dot(p, vec2(-flow_dir.y, flow_dir.x));
		float lace = vnoise(vec2(across * 0.55, along * 0.45 - t * flow_speed * 0.9));
		float lace2 = vnoise(vec2(across * 1.6, along * 1.3 - t * flow_speed * 1.8));
		float streak = smoothstep(0.70, 0.92, lace * 0.65 + lace2 * 0.35);
		float riffle = smoothstep(0.25, 0.6, eff_depth) * streak;
		foam = max(smoothstep(0.55, 0.92, edge) * (0.35 + 0.65 * lace2), riffle * 0.72);
		foam_lace = lace2;
		foam *= 0.86;
	} else {
		float foam_w = mode == 1 ? 1.0 : (mode == 2 ? 0.20 : 0.16);
		float shore = 1.0 - smoothstep(0.0, foam_w, eff_depth);
		float band = sin(eff_depth * 34.0 - t * 1.85 + vnoise(p * 0.30) * 3.6 + tide * 7.0 + hn * 2.5) * 0.5 + 0.5;
		float band2 = sin(eff_depth * 15.0 - t * 1.10 + 1.7 + vnoise(p * 0.19 + 4.0) * 3.0 + tide * 3.0 + hn * 1.5) * 0.5 + 0.5;
		float lace1 = vnoise(p * 3.2 + vec2(t * 0.28, -t * 0.19));
		float lace2 = vnoise(p * 8.2 - vec2(t * 0.42, t * 0.27));
		float lace_fine = lace1 * 0.58 + lace2 * 0.42;
		float swash = smoothstep(0.34, 0.90, band * 0.60 + band2 * 0.24 + lace1 * 0.20 + max(hn, 0.0) * 0.12);
		float cells = smoothstep(0.30, 0.78, lace_fine + shore * 0.22);
		float sh_foam = shore * shore * (0.10 + 0.34 * swash) * cells;
		// clear white waterline contact foam: a crisp foam rim + irregular breaking lace that
		// moves up/down the shore with tide, waves and lapping swell
		float rim_w = 0.062 + 0.022 * sin(t * 0.9 + vnoise(p * 0.21) * 4.0) + tide * 0.07;
		float rim_line = smoothstep(0.0, 0.010, depth) * (1.0 - smoothstep(rim_w, rim_w + 0.080, eff_depth));
		float rim_break = smoothstep(0.20, 0.80, vnoise(p * 0.50 + vec2(t * 0.10, -t * 0.075)) * 0.55 + lace_fine * 0.45);
		float contact = rim_line * (0.78 + 0.24 * rim_break) * (0.92 + 0.08 * swash);
		float second_line = 1.0 - smoothstep(0.0, 0.035, abs(eff_depth - (0.16 + 0.06 * sin(t * 1.35 + vnoise(p * 0.35) * 5.0 + tide * 6.0))));
		second_line *= smoothstep(0.34, 0.82, lace_fine) * smoothstep(0.08, 0.22, depth);
		sh_foam = max(sh_foam, max(contact, second_line * 0.58));
		foam = clamp(sh_foam * (mode == 1 ? 1.0 : 0.96), 0.0, 0.92);
		if (mode != 1) {
			// robust white surf band right at the geometric waterline (true depth, waves & tide driven).
			// Local bed slope scales the depth threshold so the foam keeps a consistent ~1-2 m
			// spatial width on ultra-flat shelves instead of flooding huge pale areas.
			float df = max(depth, 0.0);
			float sw_w = max((0.075 + 0.026 * sin(t * 1.15 + vnoise(p * 0.24) * 4.5 + tide * 6.0)) * foam_slope_f, 0.018);
			float lace_c = vnoise(p * 4.2 + vec2(t * 0.34, -t * 0.24)) * 0.58 + vnoise(p * 11.5 - vec2(t * 0.55, t * 0.40)) * 0.42;
			float breakup = smoothstep(0.10, 0.60, lace_c + 0.22 * sin(df * 85.0 - t * 2.8 + tide * 10.0 + hn * 2.5));
			float band_m = smoothstep(0.0, max(0.003, sw_w * 0.14), depth) * (1.0 - smoothstep(sw_w * 0.55, sw_w * 1.25, df));
			float white_band = band_m * (0.84 + 0.16 * breakup);
			// extra crisp bright rim right on the waterline contact
			float rim_hi = smoothstep(0.0, max(0.002, sw_w * 0.08), depth) * (1.0 - smoothstep(sw_w * 0.22, sw_w * 0.62, df));
			white_band = max(white_band, rim_hi * 0.97);
			foam = max(foam, white_band * 0.97);
		}
		foam_lace = lace_fine;
		if (mode == 1) {
			float cap = smoothstep(0.65, 0.96, hn * 0.65 + (lace1 - 0.5) * 0.70);
			foam = max(foam, cap * smoothstep(0.15, 0.5, eff_depth) * 0.55);
		} else if (mode == 0) {
			// tiny wind ripples on crests only (from real wave height, not speckle noise)
			float cap = smoothstep(0.55, 0.95, hn) * smoothstep(0.9, 1.1, gust) * smoothstep(0.3, 0.7, eff_depth);
			foam = max(foam, cap * 0.05);
		}
		foam *= smoothstep(0.0, 0.16, detail + 0.25);
	}

	// contact ripple / wake crest foam (whitecaps on leading fronts and V arms)
	if (wake_foam>0.002) {
		float wl=vnoise(p*7.0+vec2(t*.70,-t*.52))*.55+vnoise(p*17.0-vec2(t*1.10,t*.33))*.45;
		float wfoam=clamp(wake_foam*(.10+.90*smoothstep(.26,.80,wl)),0.0,.68);
		foam=max(foam,wfoam);
		foam_lace=max(foam_lace,wl);
	}

	// ---------------- Fresnel + planar scene reflection (mountains / clouds / trees / grass) ----------
	float NdotV = clamp(dot(Nw, V), 0.0, 1.0);
	vec3 R = reflect(-V, Nw);
	R.y = abs(R.y) + 0.012;
	R = normalize(R);
	float F = fresnel_f0 + (1.0 - fresnel_f0) * pow(1.0 - NdotV, 5.0);
	// fallback sky (only when planar reflection texture is unavailable)
	vec3 refl_col = mix(sky_horizon * 0.78 + sky_zenith * 0.12, sky_zenith, clamp(pow(max(R.y, 0.0), 0.48) * 0.88 + 0.20, 0.0, 1.0)) * vec3(0.80, 0.92, 1.07);
	float rsd = max(dot(R, sun_d), 0.0);
	refl_col += sun_color * sun_power * (0.14 * pow(rsd, 5.0) + 0.34 * pow(rsd, 42.0) + 0.30 * pow(rsd, 180.0));
	if (reflection_ready > 0.5) {
		vec4 rp = refl_vp * vec4(wpos, 1.0);
		vec2 puv = (rp.xy / max(rp.w, 0.0001)) * 0.5 + 0.5;
		puv.y = 1.0 - puv.y;
		// wave-normal distortion (stronger for steep slopes, calmer in very shallow water)
		vec2 dist = vec2(Nw.x, Nw.z) * wave_scale * mix(0.055, 0.095, smoothstep(0.15, 0.8, eff_depth));
		dist *= mix(0.45, 1.0, smoothstep(0.0, 0.5, depth));
		if (waka) {
			vec3 view_slope = mat3(VIEW_MATRIX) * vec3(Nw.x,0.,Nw.z);
			dist = vec2(view_slope.x,-view_slope.y+view_slope.z*.76)
				* vec2(.086,.218) * mix(.32,1.,smoothstep(.12,1.75,depth));
		}
		// glossy ripple/wake slopes displace the planar reflection more strongly -> readable 3D ridges
		dist += vec2(wake_g.x, wake_g.y) * wake_depth * 0.085;
		vec2 duv = puv + dist * vec2(1.0, 0.85);
		vec2 px = vec2(0.0038, 0.0023);
		vec3 rs = texture(reflection_tex, clamp(duv, vec2(0.002), vec2(0.998))).rgb * 0.40;
		rs += texture(reflection_tex, clamp(duv + vec2(px.x, px.y), vec2(0.002), vec2(0.998))).rgb * 0.15;
		rs += texture(reflection_tex, clamp(duv - vec2(px.x, px.y), vec2(0.002), vec2(0.998))).rgb * 0.15;
		rs += texture(reflection_tex, clamp(duv + vec2(-px.x, px.y * 1.6), vec2(0.002), vec2(0.998))).rgb * 0.15;
		rs += texture(reflection_tex, clamp(duv + vec2(px.x, -px.y * 1.6), vec2(0.002), vec2(0.998))).rgb * 0.15;
		// natural wave shading modulates the reflection: troughs & shadowed faces darker
		refl_col = rs * reflection_gain * mix(0.60, 1.0, wave_shadow) * mix(0.72, 1.10, smoothstep(0.58, 1.22, relief));
		refl_col *= mix(vec3(1.0), vec3(0.66, 0.86, 0.90), smoothstep(0.25, 1.35, eff_depth) * 0.62);
		refl_col += sun_color * sun_power * (0.10 * pow(rsd, 60.0) + 0.28 * pow(rsd, 260.0));
	}
	if (waka) {
		float sun_path = pow(clamp(rsd,0.,1.),460.);
		float sparkle = pow(clamp(rsd,0.,1.),1550.) * (1.-smoothstep(.10,.68,pixel));
		refl_col += sun_color * sun_power * (sun_path*.20 + sparkle*1.34) * smoothstep(.08,.85,depth);
	}
	float depth_fres = mix(0.56, 1.0, smoothstep(0.04, 0.85, depth));
	float F_eff = clamp(F * reflection_strength * 0.90 * depth_fres, 0.03, 0.66);
	// darker body in troughs, slightly clearer in crests
	float alpha = 1.0;
	if (mode == 3) {
		alpha = 1.0;
	} else {
		// shallow water is composited opaquely from refracted screen colour; only the outermost
		// waterline edge fades for clean anti-aliased shore blending
		float edge_a = smoothstep(-0.010, min(max(shore_softness, 0.022), 0.040), depth);
		alpha = clamp(sdf_alpha * edge_a, 0.0, 1.0);
		alpha = max(alpha, clamp(sdf_alpha * foam * 1.15, 0.0, 1.0));
	}
	if (alpha < 0.012) discard;
	ALPHA = alpha;
	vec3 foam_rgb = vec3(0.985, 0.992, 0.985) * (0.97 + 0.05 * foam_lace);
	// Night: deep navy moonlit water instead of glowing teal body; keep cool sky/moon reflection.
	float nw = clamp(night_amount, 0.0, 1.0);
	vec3 body_n = mix(water_col * (1.0 - F_eff * 0.40), water_col * vec3(0.30, 0.40, 0.58) + vec3(0.0, 0.002, 0.008), nw);
	ALBEDO = mix(body_n, foam_rgb * mix(1.0, 0.55, nw), foam);
	EMISSION = refl_col * F_eff * (1.0 - foam) * mix(1.0, 0.58, nw) + foam_rgb * foam * 0.30 * mix(1.0, 0.50, nw);
	ROUGHNESS = clamp(mix(0.42, 0.86, foam) - wake_crest * wake_depth * 0.07, 0.28, 0.90);
	if (fountain) {
		ROUGHNESS = mix(.145,.58,foam);
		EMISSION += sun_color*sun_power*pow(clamp(rsd,0.,1.),96.)*.29;
	}
	SPECULAR = 0.0;
	METALLIC = 0.0;
}
