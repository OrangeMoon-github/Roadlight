#!/usr/bin/env python3
"""Build manifest.json for the refined Lakeside Tavern component kit (Godot local placements)."""
import json
OUT='assets/models/lakeside/tavern/components'
st=json.load(open(OUT+'/components_stats.json'))
def place(comp,bx,by,bz,rot=0.0): return {'component':comp,'pos':[round(bx,3),round(bz,3),round(-by,3)],'rot_y':rot}
def aligned(comp,ocx,ocy,ozmin,rot=0.0):
    mn,mx=st[comp]['bbox']; cx=(mn[0]+mx[0])/2; cy=(mn[1]+mx[1])/2
    return place(comp,ocx-cx,ocy-cy,ozmin-mn[2],rot)
pl=[]
pl.append(aligned('bar_counter',-4.72,-2.95,0.30))
pl.append(aligned('beer_tap_row',-4.82,-2.89,1.37))
pl.append(aligned('backbar',-6.22,5.35,0.30))
for x,y in [(-7.02,-3.80),(-6.14,-3.87),(-5.26,-3.90),(-4.38,-3.89),(-3.50,-3.79),(-2.62,-3.61)]:
    pl.append(aligned('bar_stool',x,y,0.30))
for x,y in [(-4.30,-5.45),(8.89,-5.46),(-6.50,-5.48),(6.88,-5.47)]:
    pl.append(aligned('planter_box',x,y,0.30))
for x,y in [(3.82,-5.09),(4.48,-5.04),(9.19,-1.14),(10.23,3.61),(10.23,2.91)]:
    pl.append(aligned('keg',x,y,0.30))
pl.append(aligned('smoker',8.38,-3.99,0.30))
pl.append(aligned('copper_still',-10.51,0.29,0.0))
pl.append(aligned('roof_beer_mug',-5.895,0.595,8.66))
pl.append(aligned('roof_cat',-6.08,4.01,8.66))
# --- dining tables + separate chairs ---
def chairs_for_table(table_x,table_y,offsets,side_off=0.72):
    out=[]
    for dx in offsets:
        # front side (lower Y in Blender) -> faces +Y => Godot yaw 180
        out.append(aligned('dining_chair',table_x+dx,table_y-side_off,0.30,180.0))
        # back side -> faces -Y => yaw 0
        out.append(aligned('dining_chair',table_x+dx,table_y+side_off,0.30,0.0))
    return out
for tx,ty in [(0.49,2.01),(4.28,2.01)]:
    pl.append(aligned('dining_table',tx,ty,0.30))
    pl.extend(chairs_for_table(tx,ty,[-0.56,0.56]))
pl.append(aligned('dining_table_long',1.59,-2.79,0.30))
pl.extend(chairs_for_table(1.59,-2.79,[-1.02,0.0,1.02]))
for x in [-0.12,1.09,3.68,4.88]:
    pl.append(place('pendant_lamp',x,2.01,3.60))
for x in [-8.47,-3.04]:
    pl.append(place('wall_lantern',x,-0.72,2.41))
pl.append(aligned('back_counter',-6.22,3.82,0.30))
pl.append(aligned('service_counter',8.18,4.61,0.30))
for x,y in [(-9.38,-0.26),(-9.38,5.57),(-3.05,5.57)]:
    pl.append(aligned('downspout',x,y,0.38))
pl.append(aligned('roof_firepit_lounge',3.28,2.41,3.90))
pl.append(aligned('roof_umbrella_set',7.59,2.41,3.90))
pl.append(aligned('roof_planter_trough',-2.35,2.41,3.90))
manifest={
  'format':'roadlight.tavern.components.v2',
  'note':'Components authored in tavern-model local space (Blender X width / Y depth(front=-Y) / Z up, base z=0). pos is Godot local position (x, BlenderZ, -BlenderY) relative to tavern root; rot_y in degrees.',
  'shell':'../lakeside_tavern_shell.glb',
  'components_dir':'.',
  'components':{n:{'file':i['file'],'tris':i['tris'],'materials':i['materials']} for n,i in st.items()},
  'placements':pl
}
json.dump(manifest,open(OUT+'/manifest.json','w'),indent=1,ensure_ascii=False)
print('components',len(st),'placements',len(pl))
