shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
varying vec3 local;
varying vec3 normal_local;
varying flat float finish;

uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;
uniform vec4 cloud_shadow = vec4(0.000052, 0.40, 2250.0, 0.72);
uniform vec2 cloud_wind = vec2(11.0, -7.0);
uniform float local_hour = 9.0;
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
    if(UV.x>12.5 && UV.x<14.5){
        vec3 centre=vec3(0.,19.331,-3.27);
        vec3 delta=VERTEX-centre;
        vec3 axis=abs(delta.x)>abs(delta.z)?vec3(sign(delta.x),0.,0.):vec3(0.,0.,sign(delta.z));
        float phi=-TAU*local_hour*(UV.x<13.5?1.:1./12.);
        VERTEX=centre+delta*cos(phi)+cross(axis,delta)*sin(phi)+axis*dot(axis,delta)*(1.-cos(phi));
        NORMAL=NORMAL*cos(phi)+cross(axis,NORMAL)*sin(phi)+axis*dot(axis,NORMAL)*(1.-cos(phi));
    }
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
    }else if(finish_id==15.){
        // Marine enamel gets duller at the waterline.
        float dry = smoothstep(.01,.19,local.y+.028*tooth);
        rough = .19+.13*dry+.022*tooth;
        metal = .21;
        grain *= .76+.24*dry;
        grain+=.06*pow(1.-max(0.,dot(VIEW,NORMAL)),3.);
    }else if(finish_id==16.){
        float weave=wash(p*141.)-.5;
        grain+=weave*.092;
        rough=.81;
        glow=.046;
    }else if(finish_id==11.){
        float phase=fract(.17*TIME-.062*local.x+.031*local.y-.046*local.z);
        float sweep=1.-smoothstep(.0,.147,abs(phase-.5));
        glow=1.02+.16*sin(TIME*2.11)+2.38*sweep;
        rough=.25;
    }else if(finish_id==12.){
        metal=.32;
        rough=.447+.044*tooth;
        grain+=.063*cos(local.y*27.+.08*tooth);
    }else if(finish_id==2.||finish_id==9.){
        glow=finish_id==2.?2.15:.49;
        rough=.31;
    }else if(finish_id==3.||finish_id==4.||finish_id==7.){
        bool brick=finish_id==3.;
        vec2 uv=p/(brick?vec2(.47,.205):vec2(finish_id==4.?.64:1.24));
        float blur=max(length(dFdx(uv)),length(dFdy(uv)));
        uv.x+=brick?mod(floor(uv.y),2.)*.5:0.;
        vec2 st=fract(uv);
        vec2 d=min(st,1.-st)*(brick?vec2(2.3,1.):vec2(finish_id==7.?1.34:1.,1.));
        float r=min(d.x,d.y);
        float width=brick?.042:.012;
        float fade=1.-smoothstep(.16,1.,blur);
        float joint=1.-smoothstep(width*.43,width*.98+blur*.29,r);
        float rand=hash(floor(uv));
        // Localised lime bloom in mortar, runoff under ledges and aged courses at the foot.
        if(brick){
            float patina=smoothstep(.42,.77,wash(p*vec2(.63,.16)+4.2));
            float soot=patina*(1.-smoothstep(.14,2.35,local.y));
            paint=mix(paint,paint*vec3(.77,.78,.79),soot);
            grain+=.067*patina*(wash(p*vec2(7.,.46))-.48);
            grain+=.024*joint*patina;
        }
        grain+=((rand-.5)*(brick?.168:.084))*fade;
        // Broad chamfer and recessed matte mortar. Fade sub-pixel relief before it shimmers.
        float chamfer=brick?.094:.024;
        float ridge=(1.-smoothstep(width*.55,chamfer+blur*.38,r))*fade;
        grain+=.072*ridge-.34*joint*fade;
        paint=mix(paint,vec3(.35,.241,.167),joint*fade*(brick?.42:.15));
        rough=(finish_id==4.?.285:.69)+.16*joint+.066*tooth;
        vec2 b=sign(st-.5)*(1.-smoothstep(vec2(width*.48),vec2(chamfer+blur*.28),d));
        b*=fade*(1.-.92*joint)*(brick?.54:.35);
        b+=vec2(tooth,broad)*.044*fade;
        vec3 offset=n.y>.7?vec3(b.x,0.,b.y):(n.x>.7?vec3(0.,b.y,b.x):vec3(b,0.));
        NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*MODEL_NORMAL_MATRIX*offset);
    }else if(finish_id==5.||finish_id==17.){
        bool longitudinal=finish_id==17. && n.y>.7;
        vec2 uv=longitudinal?p.yx:p;
        float line=uv.y*36.+1.16*wash(uv*vec2(.85,6.7));
        float fade=1.-smoothstep(.24,1.16,fwidth(line));
        float fibre=(wash(vec2(uv.x*2.31,line*2.31))-.5)*fade;
        grain+=.195*(wash(vec2(uv.x*1.37,line))-.5)*(.52+.48*fade)+fibre*.11;
        rough=.482+.146*fibre;
        vec3 tangent=longitudinal?vec3(1,0,0):(n.y>.7?vec3(0,0,1):vec3(0,1,0));
        NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*MODEL_NORMAL_MATRIX*tangent*fibre*.096);
    }else if(finish_id==22.){
        // Water at the fountain. Jets use their own local vertical coordinate.
        float radius=length(local.xz);
        float waves=sin(radius*32.-TIME*4.4+.7*wash(local.xz*6.));
        float spill=sin(local.y*39.+TIME*10.+7.*wash(local.xz*11.));
        float upright=1.-smoothstep(.38,.88,n.y);
        float ripple=mix(waves,spill,upright);
        NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*MODEL_NORMAL_MATRIX*
            vec3(local.x,.18,local.z)*ripple*.05);
        paint=mix(paint,vec3(.77,.94,.89),.11+.13*max(ripple,0.));
        rough=.17;
        glow=.082+.072*ripple;
    }else if(finish_id==21.){
        // Beacon masonry, continuous around the tower and its sloping plinth.
        vec2 radial=local.xz-vec2(-18.84,10.);
        float y=local.y-.068;
        float a=atan(radial.y,radial.x)/TAU;
        float count=y<1.59?32.:24.;
        vec2 u=vec2(a*count,y/.246);
        vec2 footprint=vec2(length(fwidth(radial))*count/(TAU*max(.5,length(radial))),fwidth(u.y));
        u.x+=.5*mod(floor(u.y),2.);
        vec2 edge=fract(u)-.5;
        float fade=1.-smoothstep(.25,.95,length(footprint));
        vec2 rim=smoothstep(vec2(.419,.382),vec2(.498),abs(edge));
        float joint=max(rim.x,rim.y);
        float tile=hash(vec2(mod(floor(u.x),count),floor(u.y)));
        paint*=mix(vec3(.725,.649,.567),vec3(1.),smoothstep(1.36,1.69,y));
        grain=1.+fade*(.099*(tile-.5)-.32*joint)+.051*(wash(vec2(length(radial),y)*24.)-.5);
        vec3 tangent=normalize(vec3(-radial.y,0.,radial.x));
        NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*MODEL_NORMAL_MATRIX*
            (edge.x*rim.x*tangent+vec3(0.,edge.y*rim.y,0.))*.41*fade);
        rough=.72+.12*joint;
    }else if(finish_id==19.){
        // Two alternating half-bonds of sandblasted stone in a herringbone pattern.
        // Rotate into the laying direction before evaluating the bevel and joints.
        mat2 bond=mat2(vec2(.707107,.707107),vec2(-.707107,.707107));
        vec2 q=bond*p/.236;
        float blur=length(fwidth(q));
        float fade=1.-smoothstep(.17,1.24,blur);
        vec2 id=floor(q);
        float lane=mod(id.x-id.y,4.);
        bool vertical=lane>1.5;
        vec2 edge=fract(q)-.5;
        if(vertical){
            edge.y+=lane<2.5?.5:-.5;
            if(lane<2.5)id.y-=1.;
        }else{
            edge.x+=lane<.5?-.5:.5;
            if(lane>.5)id.x-=1.;
        }
        vec2 bevel=smoothstep(vec2(.401),vec2(.49),
            abs(edge)-(vertical?vec2(0.,.5):vec2(.5,0.))+.017*tooth);
        vec2 slope=transpose(bond)*(sign(edge)*bevel);
        grain+=fade*(.123*(hash(id)-.5)-max(bevel.x,bevel.y)*.231);
        NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*MODEL_NORMAL_MATRIX*vec3(slope.x,0.,slope.y)*.143*fade);
        rough=.713+.083*tooth;
    }else if(finish_id==20.){
        // Fine aggregate with a damp, darker rim inside the edging stones.
        grain+=.19*(wash(p*41.)-.5)+.094*(wash(p*5.3)-.5);
        rough=.915;
    }else if(finish_id==18.){
        // Staggered dressed setts. Break up edges, keeping hue variation small.
        vec2 u=p*vec2(3.81,6.1);
        float lod=1.-smoothstep(.24,.91,length(fwidth(u)));
        u.x+=.5*mod(floor(u.y),2.);
        vec2 edge=fract(u)-.5;
        vec2 bevel=smoothstep(vec2(.35),vec2(.49),abs(edge)+.026*tooth);
        float mortar=max(bevel.x,bevel.y);
        grain+=lod*(.158*(hash(floor(u))-.5)-.278*mortar);
        NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*MODEL_NORMAL_MATRIX*vec3(edge.x*bevel.x,0.,edge.y*bevel.y)*.47*lod);
        rough=.64+.14*mortar;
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
