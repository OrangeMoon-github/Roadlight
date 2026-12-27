## Strip the original tavern GLB into:
##  - lakeside_tavern_shell.glb : architecture (walls/roof/windows/doors/deck structure/pergola/railings/glass/stairs/signs)
##    with the merged Decor object and the roof-terrace furniture components removed (replaced by refined component GLBs).
import bpy, bmesh, math, os, json
from mathutils import Vector
SRC='/Users/orangemoon/Desktop/lakeside_tavern.glb'
ROOT='/Users/orangemoon/roadlight-m7-furniture'
DST=os.path.join(ROOT,'assets/models/lakeside/tavern/lakeside_tavern_shell.glb')
os.makedirs(os.path.dirname(DST),exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
# remove the merged Decor object entirely (all refined components replace it)
d=bpy.data.objects.get('Decor')
if d: bpy.data.objects.remove(d,do_unlink=True)
# remove roof-terrace furniture connected components from Deck, keep structural railing/posts/floor slats
deck=bpy.data.objects['Deck']
bm=bmesh.new(); bm.from_mesh(deck.data); bm.verts.ensure_lookup_table(); bm.faces.ensure_lookup_table()
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0015); bm.verts.ensure_lookup_table()
seen=set(); kill_faces=set(); removed=0
def comp_center(pts): return sum(pts,Vector((0,0,0)))/len(pts)
for v in bm.verts:
    if v.index in seen: continue
    st=[v]; seen.add(v.index); vs=[]
    while st:
        c=st.pop(); vs.append(c)
        for e in c.link_edges:
            w=e.other_vert(c)
            if w.index not in seen: seen.add(w.index); st.append(w)
    pts=[deck.matrix_world @ p.co for p in vs]
    mn=Vector((min(p.x for p in pts),min(p.y for p in pts),min(p.z for p in pts)))
    mx=Vector((max(p.x for p in pts),max(p.y for p in pts),max(p.z for p in pts)))
    cx,cy,cz=(mn+mx)*.5
    mats=set()
    for p in vs:
        for f in p.link_faces:
            if f.material_index<len(deck.material_slots) and deck.material_slots[f.material_index].material:
                mats.add(deck.material_slots[f.material_index].material.name)
    drop=False
    # firepit lounge zone (firepit bowl/flames/inner ring + two benches + legs)
    if 0.55<=cx<=6.05 and 0.65<=cy<=4.15 and cz>3.85: drop=True
    # umbrella/table/stools zone
    if 5.65<=cx<=9.75 and 0.35<=cy<=4.45 and cz>3.85: drop=True
    # planter trough (keep perimeter railing at x=-2.64)
    if -2.57<=cx<=-2.02 and 0.20<=cy<=4.60 and 3.85<=cz<=4.90 and ('leaf' in mats or (mx.y-mn.y)<4.3): drop=True
    if drop:
        removed+=1
        for p in vs:
            for f in p.link_faces: kill_faces.add(f)
print('DECK_COMPONENTS_REMOVED',removed,'faces',len(kill_faces))
if kill_faces: bmesh.ops.delete(bm,geom=list(kill_faces),context='FACES')
bm.to_mesh(deck.data); bm.free(); deck.data.update()
# export shell
bpy.ops.object.select_all(action='DESELECT')
bpy.ops.export_scene.gltf(filepath=DST,export_format='GLB',use_selection=False,export_apply=True,export_yup=True)
print('SHELL_EXPORTED',DST,os.path.getsize(DST))
