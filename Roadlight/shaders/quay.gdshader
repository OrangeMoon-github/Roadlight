shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
varying vec3 local;
varying vec3 normal_local;
varying flat float finish;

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
    ALBEDO=paint*grain*mix(.5,1.,UV.y);
    ROUGHNESS=rough;
    METALLIC=metal;
    EMISSION=paint*(glow+vec3(.092,.096,.118)*grain);
}
