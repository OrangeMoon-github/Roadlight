shader_type spatial;
render_mode cull_disabled, depth_draw_never, blend_mix;
void fragment(){
    float edge=pow(1.-abs(dot(normalize(VIEW),NORMAL)),3.);
    vec3 r=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
    float sky=smoothstep(-.14,.24,r.y);
    ALBEDO=vec3(.058,.19,.24);
    ROUGHNESS=.13;
    METALLIC=.26;
    EMISSION=mix(vec3(.034,.076,.12),vec3(.44,.71,.94),sky)*(.17+.45*edge);
    ALPHA=.17+.49*edge;
}
