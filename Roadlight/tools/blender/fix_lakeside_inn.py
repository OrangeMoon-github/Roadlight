## Fix Lakeside Inn external staircase:
## - original stairs ended at a dead-end stone balcony with no doorway and cantilevered past the
##   building corner on a single post;
## - rebuild the stairs as a solid stone flight rising toward the building centre, landing flush
##   onto the existing wooden veranda deck (which has the real upper-floor door), with a sloped
##   stone balustrade and bottom/top newel piers;
## - add matching timber posts + beams under the right-hand veranda roof.
## Input : /Users/orangemoon/Desktop/lakeside_inn.glb
## Output: assets/models/lakeside/lakeside_inn.glb
import bpy, bmesh, math, os, sys
from mathutils import Vector
from math import radians, pi

SRC='/Users/orangemoon/Desktop/lakeside_inn.glb'
DST='/Users/orangemoon/roadlight-m7-furniture/assets/models/lakeside/lakeside_inn.glb'
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
# remove the faulty staircase (includes old landing, balustrade, thin post)
old=bpy.data.objects.get('Stairs')
if old:
    bpy.data.objects.remove(old,do_unlink=True)
M_STONE=bpy.data.materials['stone']
M_TRIM=bpy.data.materials['trim']
M_TRIM_L=bpy.data.materials['trim_light']
M_WOOD=bpy.data.materials['wood']
NEW_OBJS=[]

def link_obj(name,verts,faces,mat,uvs=None,smooth=False):
    me=bpy.data.meshes.new(name); me.from_pydata(verts,[],faces); me.update()
    if uvs:
        uvl=me.uv_layers.new(name='UVMap')
        for poly in me.polygons:
            for li in poly.loop_indices:
                vi=me.loops[li].vertex_index
                uvl.data[li].uv=uvs[vi]
    o=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(o)
    o.data.materials.append(mat)
    NEW_OBJS.append(o)
    if smooth:
        for p in me.polygons: p.use_smooth=True
    return o

def box(name,cx,cy,cz,sx,sy,sz,mat,bev=0.0):
    x0,x1=cx-sx/2,cx+sx/2; y0,y1=cy-sy/2,cy+sy/2; z0,z1=cz-sz/2,cz+sz/2
    v=[(x0,y0,z0),(x1,y0,z0),(x1,y1,z0),(x0,y1,z0),(x0,y0,z1),(x1,y0,z1),(x1,y1,z1),(x0,y1,z1)]
    f=[(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]
    # simple per-face UV in meters/2 so solid materials unaffected and stone/wood textures keep density
    uv=[(x/2.0,y/2.0) for x,y,z in v]
    # for solid-color mats UV irrelevant; for stone boxes use proportional coordinates handled by mat
    o=link_obj(name,v,f,mat,uv)
    if bev>0:
        b=o.modifiers.new('Bevel','BEVEL'); b.width=bev; b.segments=1; b.limit_method='ANGLE'; b.angle_limit=radians(40)
    return o

def bar_y(name,p1,p2,thick_y,thick_z,mat):
    # bar in XZ plane between p1=(x,z) and p2=(x,z), thickness along Y and perpendicular in XZ
    dx=p2[0]-p1[0]; dz=p2[1]-p1[1]; L=math.hypot(dx,dz)
    nx=-dz/L; nz=dx/L  # perpendicular in XZ
    hy=thick_y/2; hz=thick_z/2
    pts=[]
    for (px,pz) in (p1,p2):
        for sy in (-hy,hy):
            for sn in (-hz,hz):
                pts.append((px+nx*sn,sy,pz+nz*sn))
    # indexing: 0..3 at p1 (sy-,sn-, sy-,sn+, sy+,sn-, sy+,sn+); 4..7 at p2
    v=pts
    f=[(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)]
    uv=[(x/2.0,z/2.0) for x,y,z in v]
    return link_obj(name,v,f,mat,uv)

# ---------------- NEW STONE STAIRCASE ----------------
X_BOT=10.0; X_TOP=4.4; RISE_TOTAL=3.30; N=16
RUN=(X_BOT-X_TOP)/N; RISE=RISE_TOTAL/N
Y_FRONT=-6.62; Y_BACK=-4.94   # 1.68 m clear width, 4 cm off wall face (-4.90)
# profile polygon of the solid stepped stair in XZ
profile=[]
profile.append((X_BOT,0.0))
for i in range(N):
    top=(i+1)*RISE
    xr=X_BOT-i*RUN      # riser x
    xl=xr-RUN           # next riser x (toward -X / up)
    profile.append((xr,top))
    profile.append((xl,top))
# profile ends with (X_TOP, RISE_TOTAL); close down
profile.append((X_TOP,0.0))
# remove consecutive duplicates
prof=[]
for p in profile:
    if not prof or (abs(p[0]-prof[-1][0])>1e-5 or abs(p[1]-prof[-1][1])>1e-5): prof.append(p)
# extruded prism vertices: front ring (y=Y_FRONT) and back ring (y=Y_BACK)
verts=[]; uvs=[]
for y in (Y_FRONT,Y_BACK):
    for (x,z) in prof:
        verts.append((x,y,z)); uvs.append((x/2.0,z/2.0))
m=len(prof)
faces=[]
# front face (normal -Y): polygon order profile goes bottom->up along steps->bottom ; build fan from profile order
# profile order: starts (10,0) -> steps to (4.4,3.3) -> (4.4,0); that's CCW when viewed from -Y? We'll just create n-gon; Blender handles
faces.append(tuple(range(0,m)))            # front (y=Y_FRONT)
faces.append(tuple(reversed(range(m,2*m)))) # back (y=Y_BACK)
for i in range(m):
    j=(i+1)%m
    faces.append((i,m+i,m+j,j))
stair=link_obj('Stairs',verts,faces,M_STONE,uvs)
# make sure normals consistent
bpy.context.view_layer.objects.active=stair; stair.select_set(True)
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode='OBJECT'); stair.select_set(False)
# bevel subtle
b=stair.modifiers.new('Bevel','BEVEL'); b.width=0.012; b.segments=1; b.limit_method='ANGLE'; b.angle_limit=radians(35)
# white stone nosing strips on each tread (matches trim material)
for i in range(N):
    top=(i+1)*RISE
    xr=X_BOT-i*RUN; xl=xr-RUN
    box('StairNosing',(xl+xr)/2,(Y_FRONT+Y_BACK)/2,top+0.012,(RUN+0.035),(Y_BACK-Y_FRONT)+0.02,0.024,M_TRIM_L,bev=0.008)

# ---------------- SLOPED BALUSTRADE (outer / street side) ----------------
YB=-6.74   # balustrade centre line y (outside stair front edge -6.62)
def z_step(x):
    return max(0.0,min(RISE_TOTAL,(X_BOT-x)*RISE_TOTAL/(X_BOT-X_TOP)))
# bottom & top newel piers
box('StairNewelBot',X_BOT+0.08,YB,0.68,0.30,0.34,1.36,M_TRIM,bev=0.02)
box('StairNewelBotPanel',X_BOT+0.08,YB-0.175,0.72,0.17,0.035,0.86,M_TRIM_L,bev=0.01)
box('StairNewelBotCap',X_BOT+0.08,YB,1.43,0.44,0.46,0.11,M_TRIM,bev=0.02)
box('StairNewelBotBase',X_BOT+0.08,YB,0.10,0.40,0.44,0.20,M_TRIM_L,bev=0.015)

TOPX=X_TOP+0.03
box('StairNewelTop',TOPX,YB,3.30+0.62,0.30,0.34,1.24,M_TRIM,bev=0.02)
box('StairNewelTopPanel',TOPX,YB-0.175,3.30+0.64,0.17,0.035,0.78,M_TRIM_L,bev=0.01)
box('StairNewelTopCap',TOPX,YB,3.30+1.31,0.44,0.46,0.11,M_TRIM,bev=0.02)
box('StairNewelTopBase',TOPX,YB,3.30+0.09,0.40,0.44,0.18,M_TRIM_L,bev=0.015)
# handrail + shoe rail along slope
xA=X_BOT-0.08; xB=X_TOP+0.10
pA_top=(xA,z_step(xA)+1.04); pB_top=(xB,z_step(xB)+1.04)
pA_sh=(xA,z_step(xA)+0.18); pB_sh=(xB,z_step(xB)+0.18)
bar_y('StairHandrail',pA_top,pB_top,0.17,0.11,M_TRIM)
bar_y('StairShoeRail',pA_sh,pB_sh,0.14,0.09,M_TRIM)
# balusters
NB=14
for i in range(NB):
    f=(i+0.5)/NB
    x=xB+(xA-xB)*f
    zb=z_step(x)+0.23; zt=z_step(x)+0.98
    # turned square baluster: slim core + top/bottom blocks
    box('StairBaluster',x,YB,(zb+zt)/2,0.095,0.095,zt-zb,M_TRIM_L,bev=0.012)
    box('StairBalusterBase',x,YB,zb+0.05,0.14,0.14,0.10,M_TRIM_L,bev=0.012)
    box('StairBalusterNeck',x,YB,zt-0.06,0.14,0.14,0.09,M_TRIM_L,bev=0.012)

# ---------------- RIGHT VERANDA ROOF SUPPORTS (match left posts) ----------------
# existing left posts: wood 0.20x0.20 at y=-7.02 z0..5.95, cross beams y[-7.02,-4.20] z[5.99,6.15],
# left front beam x[-10.45,4.40] y[-7.14,-6.90] z[5.95,6.17]. right side had none.
for px in (5.90,9.40):
    box('RightPost',px,-7.02,2.975,0.20,0.20,5.95,M_WOOD,bev=0.02)
    box('RightCrossBeam',px,-5.61,6.07,0.14,2.82,0.16,M_WOOD,bev=0.015)
box('RightFrontBeam',(4.40+10.65)/2,-7.02,6.06,10.65-4.40,0.24,0.22,M_WOOD,bev=0.02)
# warm lantern under stair top edge? keep clean; add small stone cap details on stair outer edge bottom
# (optional) low retaining curb along stair front bottom edge
box('StairBaseCurb',7.2,Y_FRONT-0.03,0.06,5.6,0.10,0.12,M_TRIM_L,bev=0.015)

# ---------------- APPLY MODS + JOIN NEW PARTS INTO ONE MESH ----------------
bpy.ops.object.select_all(action='DESELECT')
for o in NEW_OBJS:
    if o.modifiers:
        bpy.context.view_layer.objects.active=o; o.select_set(True)
        for md in list(o.modifiers):
            try: bpy.ops.object.modifier_apply(modifier=md.name)
            except Exception as e: print('modapply fail',o.name,e)
        o.select_set(False)
bpy.ops.object.select_all(action='DESELECT')
for o in NEW_OBJS: o.select_set(True)
bpy.context.view_layer.objects.active=NEW_OBJS[0]
if len(NEW_OBJS)>1: bpy.ops.object.join()
joined=bpy.context.view_layer.objects.active
joined.name='Stairs'
joined.data.name='StairsFixed'
print('JOINED_NEW_PARTS',len(NEW_OBJS),'verts',len(joined.data.vertices),'mats',[m.name for m in joined.data.materials])

# ================= ENTERABLE INTERIOR + OPEN DOORS =================
NEW_OBJS=[]
def _lin(hexcol):
    h=hexcol.lstrip('#'); out=[]
    for i in (0,2,4):
        c=int(h[i:i+2],16)/255.0
        out.append(c/12.92 if c<=0.04045 else ((c+0.055)/1.055)**2.4)
    return (out[0],out[1],out[2],1.0)
def mat_new(name,hexcol,rough=0.85,metal=0.0,emit=None,es=0.0):
    if name in bpy.data.materials: return bpy.data.materials[name]
    m=bpy.data.materials.new(name); m.use_nodes=True
    bi=m.node_tree.nodes['Principled BSDF']; bi.inputs['Base Color'].default_value=_lin(hexcol)
    bi.inputs['Roughness'].default_value=rough; bi.inputs['Metallic'].default_value=metal
    if emit:
        bi.inputs['Emission Color'].default_value=_lin(emit); bi.inputs['Emission Strength'].default_value=es
    return m
M_IPLASTER=mat_new('int_plaster','#e6d7ba',0.9)
M_IFLOOR=mat_new('int_floor','#9a7450',0.82)
M_IFLOOR_D=mat_new('int_floor_dark','#75563a',0.86)
M_IWOOD=mat_new('int_wood','#6c4a33',0.8)
M_IWOOD_D=mat_new('int_wood_dark','#4e3525',0.82)
M_IRUG=mat_new('int_rug','#b25a44',0.95)
M_ITEAL=mat_new('int_teal','#3a7470',0.86)
M_ICREAM=mat_new('int_cream','#f1e6d2',0.9)
M_IFIRE=mat_new('int_fire','#ffc06a',0.36,emit='#ff9a3c',es=2.6)
M_IGLOW=mat_new('int_glow','#ffe3a8',0.4,emit='#ffd27a',es=2.4)
M_IGREEN=mat_new('int_bottle_green','#3f7a52',0.25)
M_IAMBER=mat_new('int_bottle_amber','#b97a36',0.25)
M_IMIRROR=mat_new('int_mirror','#b8d2d2',0.15,0.25)
M_BRASS=bpy.data.materials.get('brass') or M_IAMBER
M_LANTERN=bpy.data.materials.get('lantern') or M_IGLOW

def cut_box(target,cx,cy,cz,sx,sy,sz):
    bpy.ops.mesh.primitive_cube_add(size=1,location=(cx,cy,cz))
    c=bpy.context.object; c.scale=(sx,sy,sz)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    mod=target.modifiers.new('cut','BOOLEAN'); mod.operation='DIFFERENCE'; mod.solver='EXACT'; mod.object=c
    bpy.context.view_layer.objects.active=target; target.select_set(True)
    bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.data.objects.remove(c,do_unlink=True)

def icyl(name,cx,cy,cz,r,h,mat,verts=10,bev=0.0):
    vs=[];fs=[];n=verts
    for zz in (cz-h/2,cz+h/2):
        for i in range(n):
            a=2*pi*i/n;vs.append((cx+math.cos(a)*r,cy+math.sin(a)*r,zz))
    for i in range(n):
        j=(i+1)%n
        fs.append((i,j,n+j,n+i))
    fs.append(tuple(range(n-1,-1,-1)));fs.append(tuple(range(n,2*n)))
    uv=[(x/2.0,y/2.0) for x,y,z in vs]
    return link_obj(name,vs,fs,mat,uv)

# --- carve real door openings in the exterior wall shell ---
W=bpy.data.objects['Walls']
cut_box(W,1.30,-4.55,1.05,1.74,1.30,2.14)    # ground front arched door (x0.43..2.17, z -0.02..2.12)
cut_box(W,1.30,-4.55,4.38,1.74,1.30,2.20)    # 2F veranda door (z 3.28..5.48)
# clean any leftover cap/cavity faces left by the boolean in both door passages
bmw=bmesh.new(); bmw.from_mesh(W.data); bmw.faces.ensure_lookup_table()
wk=[]
for f in bmw.faces:
    c=f.calc_center_median()
    if 0.33<=c.x<=2.27 and c.y<-3.0 and (c.z<=2.14 or (3.24<=c.z<=5.52)):
        wk.append(f)
if wk: bmesh.ops.delete(bmw,geom=wk,context='FACES')
bmw.to_mesh(W.data); bmw.free(); W.data.update()
print('WALL_CAP_FACES_REMOVED',len(wk))
# remove closed door leaves/glass/threshold slabs inside the openings from Doors mesh
D=bpy.data.objects['Doors']
bm=bmesh.new(); bm.from_mesh(D.data); bm.faces.ensure_lookup_table()
kill=[]
for f in bm.faces:
    c=f.calc_center_median()
    low=(0.42<=c.x<=2.18 and c.y<-4.70 and c.z<2.15)
    up=(0.42<=c.x<=2.18 and c.y<-4.70 and 3.26<=c.z<=5.55)
    thr=(0.0<=c.x<=2.6 and c.y<-4.80 and c.z<0.13)
    if low or up or thr: kill.append(f)
bmesh.ops.delete(bm,geom=kill,context='FACES'); bm.to_mesh(D.data); bm.free(); D.data.update()
print('DOOR_FACES_REMOVED',len(kill))
# open door leaves (swung 90 deg inward, out of the walkway)
def door_leaf(hinge_x,side,cz,h):
    # side=+1 leaf extends +Y from hinge, placed at x slightly inside jamb
    x=hinge_x+(0.045 if side>0 else -0.045)
    box('OpenDoorLeaf',x,hinge_y+0.44,cz,0.075,0.86,h,M_wood:=M_WOOD,0.02)
    box('OpenDoorPanel',x+(0.042 if side>0 else -0.042),hinge_y+0.44,cz,0.028,0.66,h-0.36,M_IWOOD,0.015)
    box('OpenDoorHandle',x+(0.07 if side>0 else -0.07),hinge_y+0.78,cz-0.05,0.05,0.10,0.16,M_BRASS,0.01)
hinge_y=-4.86
door_leaf(0.47,+1,1.03,2.0)
door_leaf(2.13,-1,1.03,2.0)
door_leaf(0.47,+1,4.35,2.05)
door_leaf(2.13,-1,4.35,2.05)

# interior usable bounds
X0=-9.72; X1=9.72; Y0=-4.48; Y1=3.72; CX=0.0; CY=(Y0+Y1)/2; LX=X1-X0; LY=Y1-Y0
# ---------- GROUND FLOOR (tavern lobby) ----------
box('IFloorG',CX,CY,0.0,LX,LY,0.04,M_IFLOOR)
for i in range(18):
    y=Y0+0.36+i*0.43
    box('IFloorSeamG',CX,y,0.022,LX-0.06,0.018,0.004,M_IFLOOR_D)
box('ICeilG',CX,CY,3.085,LX,LY,0.07,M_IPLASTER)
for y in [-3.2,-1.75,-0.3,1.15,2.6]:
    box('IBeamG',CX,y,2.99,LX,0.19,0.20,M_IWOOD_D)
box('IBeamGx',-3.0,CY,2.93,0.20,LY,0.24,M_IWOOD_D)
box('IBeamGx2',6.2,CY,2.93,0.20,LY,0.24,M_IWOOD_D)
# wainscot + rails
box('IWainsBack',0,Y1+0.02,0.62,LX,0.07,1.22,M_IWOOD)
box('IWainsBackRail',0,Y1-0.02,1.27,LX,0.11,0.11,M_IWOOD_D)
box('IWainsL',X0-0.02,CY,0.62,0.07,LY,1.22,M_IWOOD)
box('IWainsLRail',X0+0.02,CY,1.27,0.11,LY,0.11,M_IWOOD_D)
box('IWainsR',X1+0.02,CY,0.62,0.07,LY,1.22,M_IWOOD)
box('IWainsRRail',X1-0.02,CY,1.27,0.11,LY,0.11,M_IWOOD_D)
box('IWainsFL',(X0+0.35)/2,Y0-0.02,0.62,0.35-X0,0.07,1.22,M_IWOOD)
box('IWainsFR',(2.25+X1)/2,Y0-0.02,0.62,X1-2.25,0.07,1.22,M_IWOOD)
# bar counter along the back-left
box('BarBody',-5.2,2.64,0.56,6.8,0.78,1.08,M_IWOOD_D,0.025)
box('BarFrontTeal',-5.2,2.23,0.58,6.55,0.06,0.72,M_ITEAL,0.02)
box('BarTop',-5.2,2.60,1.16,7.12,1.02,0.12,M_IWOOD,0.03)
icyl('BarFootRail',-5.2,2.08,0.24,0.045,6.7,M_BRASS,10)
for sx in [-1.0,0.0,1.0]:
    icyl('BarPost',-5.2+sx*3.1,2.17,0.28,0.07,0.55,M_BRASS,8)
# backbar shelves, mirror, bottles
box('BarMirror',-5.2,Y1-0.045,1.95,5.6,0.045,1.32,M_IMIRROR,0.015)
for zz in [1.36,1.82,2.28]:
    box('BarShelf',-5.2,Y1-0.13,zz,6.2,0.16,0.06,M_IWOOD,0.01)
    for k in range(14):
        bx=-8.05+k*0.43+0.08
        bm_=M_IGREEN if (k%3==0) else (M_IAMBER if k%3==1 else M_ITEAL)
        icyl('Bottle',bx,Y1-0.14,zz+0.21,0.055,0.32,M_IGREEN if k%3==0 else (M_IAMBER if k%3==1 else M_ITEAL),8)
        icyl('BottleNeck',bx,Y1-0.14,zz+0.42,0.022,0.14,M_IGREEN,6)
# bar stools
for sx in [-2.7,-1.4,-0.1,1.2,2.5]:
    icyl('BarStoolLeg',-5.2+sx,1.72,0.22,0.055,0.44,M_BRASS,8)
    icyl('BarStoolSeat',-5.2+sx,1.72,0.49,0.20,0.09,M_IWOOD,12)
# fireplace on the right wall
box('FireplaceBody',9.28,-0.5,1.10,0.72,2.55,2.20,M_TRIM,0.04)
box('FireplaceStone',9.24,-0.5,1.10,0.76,2.35,1.45,M_STONE,0.03)
box('Firebox',8.85,-0.5,0.85,0.10,1.20,1.10,M_IWOOD_D,0.02)
box('FireGlow',8.82,-0.5,0.78,0.06,0.88,0.74,M_IFIRE,0.01)
box('Mantel',9.10,-0.5,2.22,0.55,2.85,0.18,M_IWOOD_D,0.03)
for k in range(3):
    icyl('FireLog',8.84,-0.72+k*0.22,0.36,0.075,0.78,M_IWOOD_D,8)
# bar tables / benches (keep the central entrance aisle clear)
def table_set(tx,ty,w=1.45,d=1.45):
    box('TableTop',tx,ty,0.78,w,d,0.09,M_IWOOD,0.025)
    icyl('TableLeg',tx,ty,0.40,0.09,0.72,M_IWOOD_D,8)
    for sx in (-1,1):
        box('TableBench',tx+sx*(w/2+0.42),ty,0.46,0.36,d*0.92,0.09,M_IWOOD,0.02)
        for sy in (-1,1):
            box('BenchLeg',tx+sx*(w/2+0.42),ty+sy*(d*0.32),0.22,0.28,0.12,0.42,M_IWOOD_D,0.01)
    icyl('TableMug',tx+0.28,ty-0.2,0.91,0.065,0.16,M_ICREAM,8)
    icyl('TableCandle',tx-0.25,ty+0.18,0.89,0.04,0.13,M_IGLOW,6)
table_set(5.4,-2.20)
table_set(5.5,1.55)
table_set(-3.5,-2.65,1.3,1.3)
# rug runner from the front door into the room
box('RugG',1.30,-2.75,0.0235,2.0,3.25,0.007,M_IRUG,0.003)
box('RugGBorder',1.30,-2.75,0.028,2.0,0.10,0.005,M_ICREAM,0.0)
# crates/barrels near bar & entrance
box('ICrate',-8.5,2.65,0.33,0.8,0.8,0.66,M_IWOOD,0.025)
box('ICrate2',-8.5,1.75,0.28,0.7,0.7,0.56,M_IWOOD_D,0.02)
icyl('IBarrel',-8.65,-0.10,0.48,0.38,0.96,M_IWOOD_D,12)
# hanging lanterns (ground)
for lx,ly in [(-4.9,0.2),(4.9,-0.6),(1.3,-3.3)]:
    box('ILampChainG',lx,ly,2.67,0.045,0.045,0.46,M_BRASS,0.0)
    box('ILampFrameG',lx,ly,2.34,0.27,0.27,0.34,M_BRASS,0.02)
    box('ILampGlowG',lx,ly,2.34,0.21,0.21,0.27,M_IGLOW,0.01)

# ---------- SECOND FLOOR (upstairs guest lounge, entered from the veranda door) ----------
box('IFloor2',CX,CY,3.21,LX,LY,0.18,M_IFLOOR)
for i in range(18):
    y=Y0+0.36+i*0.43
    box('IFloorSeam2',CX,y,3.302,LX-0.06,0.018,0.004,M_IFLOOR_D)
box('ICeil2',CX,CY,6.56,LX,LY,0.08,M_IPLASTER)
for y in [-3.2,-1.75,-0.3,1.15,2.6]:
    box('IBeam2',CX,y,6.44,LX,0.19,0.20,M_IWOOD_D)
# wainscot 2F
box('IWains2Back',0,Y1+0.02,3.92,LX,0.07,1.18,M_IWOOD)
box('IWains2BackRail',0,Y1-0.02,4.54,LX,0.11,0.11,M_IWOOD_D)
box('IWains2L',X0-0.02,CY,3.92,0.07,LY,1.18,M_IWOOD)
box('IWains2R',X1+0.02,CY,3.92,0.07,LY,1.18,M_IWOOD)
# runner rug from upper door
box('Rug2',1.30,-2.55,3.3035,1.85,3.45,0.007,M_ITEAL,0.003)
# beds
def bed(bx,by,blanket):
    box('BedFrame',bx,by,3.55,2.25,3.35,0.42,M_IWOOD,0.03)
    box('BedHead',bx,by+1.72,3.86,2.35,0.16,1.05,M_IWOOD_D,0.025)
    box('Mattress',bx,by,3.92,2.05,3.05,0.36,M_ICREAM,0.05)
    box('Pillow',bx,by+1.18,4.17,1.55,0.55,0.19,M_ICREAM,0.06)
    box('Blanket',bx,by-0.55,4.125,2.08,1.75,0.08,blanket,0.02)
bed(-7.2,0.55,M_ITEAL)
bed(6.8,1.05,M_IRUG)
# wardrobe + side table + armchair/bench
box('Wardrobe',-1.7,Y1-0.42,4.39,2.5,0.66,2.10,M_IWOOD_D,0.03)
box('WardrobeDoorL',-2.32,Y1-0.76,4.39,1.15,0.06,1.86,M_IWOOD,0.02)
box('WardrobeDoorR',-1.08,Y1-0.76,4.39,1.15,0.06,1.86,M_IWOOD,0.02)
box('SideTable',5.2,-2.55,3.72,1.35,0.85,0.80,M_IWOOD,0.03)
box('SideTableLegL',4.65,-2.55,3.55,0.12,0.72,0.48,M_IWOOD_D,0.01)
box('SideTableLegR',5.75,-2.55,3.55,0.12,0.72,0.48,M_IWOOD_D,0.01)
icyl('UpCandle',5.2,-2.55,3.91,0.055,0.16,M_IGLOW,8)
box('UpLuggage',4.0,-2.6,3.55,0.85,0.55,0.52,M_IWOOD_D,0.03)
# upstairs hanging lanterns
for lx,ly in [(-4.6,-0.6),(4.2,0.0),(1.3,-3.2)]:
    box('ILampChain2',lx,ly,6.08,0.045,0.045,0.52,M_BRASS,0.0)
    box('ILampFrame2',lx,ly,5.70,0.27,0.27,0.34,M_BRASS,0.02)
    box('ILampGlow2',lx,ly,5.70,0.21,0.21,0.27,M_IGLOW,0.01)

# join interior objects into one mesh 'Interior' (independent from Stairs)
bpy.ops.object.select_all(action='DESELECT')
for o in NEW_OBJS:
    if o.modifiers:
        bpy.context.view_layer.objects.active=o; o.select_set(True)
        for md in list(o.modifiers):
            try: bpy.ops.object.modifier_apply(modifier=md.name)
            except Exception as e: print('modapply fail',o.name,e)
        o.select_set(False)
bpy.ops.object.select_all(action='DESELECT')
for o in NEW_OBJS: o.select_set(True)
bpy.context.view_layer.objects.active=NEW_OBJS[0]
if len(NEW_OBJS)>1: bpy.ops.object.join()
interior=bpy.context.view_layer.objects.active
interior.name='Interior'; interior.data.name='InnInterior'
print('JOINED_INTERIOR',len(NEW_OBJS),'verts',len(interior.data.vertices),'mats',[m.name for m in interior.data.materials])

# ---------------- EXPORT ----------------
bpy.ops.object.select_all(action='DESELECT')
os.makedirs(os.path.dirname(DST),exist_ok=True)
bpy.ops.export_scene.gltf(filepath=DST,export_format='GLB',use_selection=False,export_apply=True,export_yup=True)
print('FIXED_GLB',DST,os.path.getsize(DST))
