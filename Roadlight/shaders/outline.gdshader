shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
void vertex(){
 vec4 clip=PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX,1.);
 vec2 dir=(MODELVIEW_NORMAL_MATRIX*NORMAL).xy;
 clip.xy+=dir/max(length(dir),.001)*vec2(8.)*clip.w/VIEWPORT_SIZE;
 POSITION=clip;
}
void fragment(){ALBEDO=vec3(.24,1.,.78);EMISSION=vec3(.16,.72,.49);}
