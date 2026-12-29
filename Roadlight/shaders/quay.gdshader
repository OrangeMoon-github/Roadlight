shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
varying vec3 local;
varying vec3 normal_local;
varying flat float finish;

uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;
uniform vec4 cloud_shadow = vec4(0.000052, 0.40, 2250.0, 0.72);
uniform vec2 cloud_wind = vec2(11.0, -7.0);
uniform float cloud_time = 0.0;
uniform vec3 cloud_sun = vec3(0.45, 0.62, 0.35);
varying float cloud_cov;
float cloud_cover_at(vec3 p) {
	vec3 dir = normalize(cloud_sun);
	float t = (cloud_shadow.z - p.y) / max(dir.y, 0.15);
	vec2 q = (p.xz + dir.xz * t + cloud_wind * cloud_time) * cloud_shadow.x;
	float shape = textureLod(cloud_noise, q, 2.0).r * 0.72 + textureLod(cloud_noise, q * 3.7 + vec2(0.31, 0.77), 3.5).r * 0.56 - 0.12;
	return clamp((shape - (1.0 - cloud_shadow.y)) * 6.0, 0.0, 1.0) * smoothstep(0.0, 0.14, dir.y);
}

float hash(vec2 p){
    vec3 p3=fract(p.xyx*vec3(0.1031,0.1030,0.0973));
    p3+=dot(p3,p3.yzx+33.33);
    return fract((p3.x+p3.y)*p3.z);
}
float wash(vec2 q){
    vec2 a=floor(q),b=fract(q);
    b=b*b*(3.0-2.0*b);
    return mix(mix(hash(a),hash(a+vec2(1,0)),b.x),mix(hash(a+vec2(0,1)),hash(a+1.0),b.x),b.y);
}
void vertex(){
    local=VERTEX;
    normal_local=NORMAL;
    finish=UV.x;
    cloud_cov=cloud_cover_at((MODEL_MATRIX*vec4(VERTEX,1.0)).xyz);
}
void fragment(){
    vec3 n=abs(normal_local);
    vec2 p=n.y>.7?local.xz:(n.x>.7?local.zy:local.xy);
    vec3 paint=pow(COLOR.rgb,vec3(2.2));
    float finish_id=round(finish);
    float tooth=wash(p*9.)-.5;
    float broad=wash(p*1.3+tooth*.055)-.5;
    float grain=1.+broad*.102+tooth*.047;
    float rough=.63;
    float metal=.04;
    float glow=.0;
    if(finish_id==1.){
        rough=.315+tooth*.065;
        metal=.52;
        grain+=.045*sin(p.y*16.+broad);
    }else if(finish_id==2.||finish_id==9.){
        glow=finish_id==2.?2.15:.49;
        rough=.31;
    }else if(finish_id==3.||finish_id==4.||finish_id==7.){
        bool brick=finish_id==3.;
        vec2 uv=p/(brick?vec2(.47,.205):vec2(finish_id==4.?.64:1.24));
        float blur=max(length(dFdx(uv)),length(dFdy(uv)));
        uv.x+=brick?mod(floor(uv.y),2.)*.5:0.;
        vec2 st=fract(uv);
        vec2 d=min(st,1.-st)*(brick?vec2(2.3,1.):vec2(1.));
        float r=min(d.x,d.y);
        float width=brick?.029:.006;
        float fade=1.-smoothstep(.16,1.,blur);
        float joint=1.-smoothstep(width*.43,width*.98+blur*.29,r);
        float rand=hash(floor(uv));
        grain+=((rand-.5)*(brick?.265:.088))*fade;
        grain+=fade*(smoothstep(.96,1.,st.y)*.28+smoothstep(.965,1.,st.x)*.13-joint*.49);
        paint=mix(paint,vec3(.57,.398,.293),joint*fade*(brick?.26:0.));
        rough=finish_id==4.?.285:.78;
        vec2 b=sign(st-.5)*(1.-smoothstep(vec2(0.),vec2(width+blur*.31),d));
        NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*MODEL_NORMAL_MATRIX*(n.y>.7?vec3(b.x,0.,b.y):(n.x>.7?vec3(0.,b.y,b.x):vec3(b,0.)))*.17*fade);
    }else if(finish_id==5.){
        grain+=.14*(wash(vec2(p.x*1.66,p.y*41.+broad*1.81))-.5);
        rough=.42;
    }else if(finish_id==8.){
        grain+=.12*(wash(p*77.)-.5);
        rough=.87;
    }else if(finish_id==10.){rough=.21;}
    // Restrained sky bounce keeps dark enamel readable in the shaded arcade.
    float cloud_shade=clamp(cloud_cov*cloud_shadow.w,0.0,1.0);
    ALBEDO=paint*grain*mix(.5,1.,UV.y)*mix(vec3(1.0), vec3(0.62, 0.68, 0.84), cloud_shade);
    ROUGHNESS=rough;
    METALLIC=metal;
    EMISSION=paint*(glow+vec3(.092,.096,.118)*grain);
}
