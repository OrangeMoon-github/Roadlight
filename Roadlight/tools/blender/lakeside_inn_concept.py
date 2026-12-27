import bpy, bmesh, math, os, random
from mathutils import Vector
from math import radians, sin, cos, atan, pi
random.seed(7)
OUT_DIR='/Users/orangemoon/roadlight-m7-furniture/docs/previews/blocks/lakeside/concepts'
os.makedirs(OUT_DIR,exist_ok=True)
# ---------- clean ----------
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene

def rgb(hexcol,a=1.0):
    h=hexcol.lstrip('#'); r,g,b=[int(h[i:i+2],16)/255.0 for i in (0,2,4)]
    # sRGB -> linear (approx)
    def l(c): return c/12.92 if c<=0.04045 else ((c+0.055)/1.055)**2.4
    return (l(r),l(g),l(b),a)

def mat_simple(name,hexcol,rough=0.8,metal=0.0,emit=None,es=0.0):
    m=bpy.data.materials.new(name); m.use_nodes=True
    b=m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value=rgb(hexcol)
    b.inputs['Roughness'].default_value=rough
    b.inputs['Metallic'].default_value=metal
    if emit:
        b.inputs['Emission Color'].default_value=rgb(emit)
        b.inputs['Emission Strength'].default_value=es
    return m

def mat_brick(name, c1, c2, mortar, row=0.36, bw=0.82, mortar_size=0.024, rough=0.86, bump=0.12):
    m=bpy.data.materials.new(name); m.use_nodes=True
    nt=m.node_tree; nodes=nt.nodes; links=nt.links
    bsdf=nodes['Principled BSDF']; bsdf.inputs['Roughness'].default_value=rough
    geo=nodes.new('ShaderNodeNewGeometry')
    tc=nodes.new('ShaderNodeTexCoord')
    brick=nodes.new('ShaderNodeTexBrick')
    brick.offset=0.5; brick.offset_frequency=2
    brick.inputs['Color1'].default_value=rgb(c1); brick.inputs['Color2'].default_value=rgb(c2)
    brick.inputs['Mortar'].default_value=rgb(mortar)
    brick.inputs['Scale'].default_value=1.0
    brick.inputs['Mortar Size'].default_value=mortar_size
    brick.inputs['Mortar Smooth'].default_value=0.2
    brick.inputs['Bias'].default_value=0.0
    brick.inputs['Brick Width'].default_value=bw
    brick.inputs['Row Height'].default_value=row
    links.new(tc.outputs['UV'],brick.inputs['Vector'])
    # subtle color noise modulation
    noise=nodes.new('ShaderNodeTexNoise'); noise.inputs['Scale'].default_value=0.35; noise.inputs['Detail'].default_value=2.0
    links.new(geo.outputs['Position'],noise.inputs['Vector'])
    mix=nodes.new('ShaderNodeMixRGB'); mix.blend_type='MULTIPLY'; mix.inputs['Fac'].default_value=0.25
    links.new(brick.outputs['Color'],mix.inputs['Color1']); links.new(noise.outputs['Fac'],mix.inputs['Color2'])
    links.new(mix.outputs['Color'],bsdf.inputs['Base Color'])
    if bump>0:
        bp=nodes.new('ShaderNodeBump'); bp.inputs['Strength'].default_value=bump
        inv=nodes.new('ShaderNodeMath'); inv.operation='SUBTRACT'; inv.inputs[0].default_value=1.0
        links.new(brick.outputs['Fac'],inv.inputs[1]); links.new(inv.outputs[0],bp.inputs['Height'])
        links.new(bp.outputs['Normal'],bsdf.inputs['Normal'])
    return m

def mat_roof(name):
    m=bpy.data.materials.new(name); m.use_nodes=True
    nt=m.node_tree; nodes=nt.nodes; links=nt.links
    bsdf=nodes['Principled BSDF']; bsdf.inputs['Roughness'].default_value=0.72
    geo=nodes.new('ShaderNodeNewGeometry'); tc=nodes.new('ShaderNodeTexCoord')
    brick=nodes.new('ShaderNodeTexBrick')
    brick.offset=0.5; brick.offset_frequency=2
    brick.inputs['Color1'].default_value=rgb('#cd4d31'); brick.inputs['Color2'].default_value=rgb('#b03a24')
    brick.inputs['Mortar'].default_value=rgb('#772a1f')
    brick.inputs['Scale'].default_value=1.0; brick.inputs['Mortar Size'].default_value=0.020
    brick.inputs['Brick Width'].default_value=0.40; brick.inputs['Row Height'].default_value=0.30
    links.new(tc.outputs['UV'],brick.inputs['Vector'])
    n2=nodes.new('ShaderNodeTexNoise'); n2.inputs['Scale'].default_value=0.22; n2.inputs['Detail'].default_value=2.5
    links.new(geo.outputs['Position'],n2.inputs['Vector'])
    mix=nodes.new('ShaderNodeMixRGB'); mix.blend_type='MIX'; mix.inputs['Fac'].default_value=0.22
    links.new(brick.outputs['Color'],mix.inputs['Color1']); links.new(n2.outputs['Fac'],mix.inputs['Color2'])
    links.new(mix.outputs['Color'],bsdf.inputs['Base Color'])
    bump=nodes.new('ShaderNodeBump'); bump.inputs['Strength'].default_value=0.35
    inv=nodes.new('ShaderNodeMath'); inv.operation='SUBTRACT'; inv.inputs[0].default_value=1.0
    links.new(brick.outputs['Fac'],inv.inputs[1]); links.new(inv.outputs[0],bump.inputs['Height']); links.new(bump.outputs['Normal'],bsdf.inputs['Normal'])
    return m

# materials
M_STONE=mat_brick('StoneBrick','#ded7c8','#c9c2b3','#8e877a',row=0.34,bw=0.80,mortar_size=0.022,rough=0.88)
M_RUSTIC=mat_brick('RusticStone','#cfc8b8','#bab3a3','#7d766a',row=0.52,bw=1.08,mortar_size=0.032,rough=0.9)
M_TRIM=mat_simple('StoneTrim','#ece5d6',0.78)
M_TRIM_D=mat_simple('StoneTrimDark','#b9b1a2',0.82)
M_ROOF=mat_roof('RedTileRoof')
M_ROOF_D=mat_simple('RidgeTile','#8f3527',0.7)
M_TIMBER=mat_simple('DarkTimber','#5a4030',0.82)
M_OAK=mat_simple('OakTimber','#93704a',0.8)
M_DECK=mat_simple('DeckWood','#a27a52',0.84)
M_SHUTTER=mat_simple('TealShutter','#2e706b',0.76)
M_SHUTTER_L=mat_simple('TealShutterLight','#3f8b84',0.74)
M_GLASS=mat_simple('GlassDark','#214651',0.18,0.15)
M_GLASS_LIT=mat_simple('GlassLit','#ffd27b',0.35,0.0,emit='#ffbe62',es=1.6)
M_DOOR=mat_simple('DoorWood','#6a4631',0.76)
M_IRON=mat_simple('WroughtIron','#2a3434',0.48,0.65)
M_LAMP=mat_simple('LampGlow','#ffe2a0',0.4,0.0,emit='#ffd27f',es=3.0)
M_CANVAS_C=mat_simple('CanvasCream','#f2e5ca',0.86)
M_CANVAS_R=mat_simple('CanvasTerracotta','#c65a3e',0.84)
M_CANVAS_T=mat_simple('CanvasTeal','#2e827c',0.82)
M_LEAF=mat_simple('LeafGreen','#3f8448',0.88)
M_LEAF_L=mat_simple('LeafLight','#6cae58',0.86)
M_FLOWER_R=mat_simple('FlowerRed','#e3564c',0.7)
M_FLOWER_O=mat_simple('FlowerOrange','#f19c3f',0.7)
M_FLOWER_P=mat_simple('FlowerPink','#ef8fa3',0.72)
M_POT=mat_simple('TerracottaPot','#b96544',0.86)
M_BARREL=mat_simple('BarrelWood','#855a38',0.86)
M_GROUND=mat_simple('Grass','#74a24d',0.92)
M_PAVE=mat_simple('PaveCream','#e1d0ad',0.9)
M_PAVE_R=mat_simple('PaveTerracotta','#c97858',0.9)
M_PAVE_G=mat_simple('PaveGrey','#c9bfad',0.9)
M_CLOUD=mat_simple('Cloud','#f4f7fb',0.9,emit='#dfe9f5',es=0.25)
M_HILL=mat_simple('HillBack','#65934e',0.95)

# image sign materials
def mat_image(path):
    m=bpy.data.materials.new('Sign_'+os.path.basename(path)); m.use_nodes=True
    nt=m.node_tree; b=nt.nodes['Principled BSDF']; b.inputs['Roughness'].default_value=0.72
    tex=nt.nodes.new('ShaderNodeTexImage'); tex.image=bpy.data.images.load(path)
    nt.links.new(tex.outputs['Color'],b.inputs['Base Color'])
    b.inputs['Emission Strength'].default_value=0.35
    nt.links.new(tex.outputs['Color'],b.inputs['Emission Color'])
    return m
BRICK_MATS=[]
BRICK_MATS.extend([M_STONE,M_RUSTIC,M_ROOF])
M_SIGN_MAIN=mat_image('/tmp/concept_assets/sign_main.png')
M_SIGN_HANG=mat_image('/tmp/concept_assets/sign_hanging.png')
M_PLAQUE=mat_image('/tmp/concept_assets/sign_plaque.png')

def set_mat(o,m):
    if o.data.materials: o.data.materials[0]=m
    else: o.data.materials.append(m)

def smooth(o):
    try: o.data.use_auto_smooth=True; o.data.auto_smooth_angle=radians(35)
    except Exception: pass
    for p in o.data.polygons: p.use_smooth=True

def uv_cube(o):
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active=o
    if not o.data.uv_layers: o.data.uv_layers.new(name='UVMap')
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.cube_project(cube_size=1.0, correct_aspect=False, scale_to_bounds=False)
    bpy.ops.object.mode_set(mode='OBJECT')

def box(name,loc,size,mat,bev=0.035,rot=None):
    bpy.ops.mesh.primitive_cube_add(size=1,location=loc)
    o=bpy.context.object; o.name=name; o.scale=size
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    set_mat(o,mat)
    if mat in BRICK_MATS: uv_cube(o)
    if bev>0:
        b=o.modifiers.new('Bevel','BEVEL'); b.width=bev; b.segments=2; b.limit_method='ANGLE'; b.angle_limit=radians(40); b.harden_normals=True
    if rot: o.rotation_euler=rot
    smooth(o)
    return o

def cyl(name,loc,r,depth,mat,verts=16,rot=None,bev=0.0):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts,radius=r,depth=depth,location=loc)
    o=bpy.context.object; o.name=name; set_mat(o,mat)
    if rot: o.rotation_euler=rot
    if bev>0:
        b=o.modifiers.new('Bevel','BEVEL'); b.width=bev; b.segments=2; b.limit_method='ANGLE'; b.angle_limit=radians(40)
    smooth(o)
    return o

def ico(name,loc,scale,mat,sub=1,rot=None):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub,radius=1.0,location=loc)
    o=bpy.context.object; o.name=name; o.scale=scale; set_mat(o,mat)
    if rot: o.rotation_euler=rot
    smooth(o)
    return o

def plane(name,loc,size,mat,rot=(pi/2,0,0)):
    bpy.ops.mesh.primitive_plane_add(size=1.0,location=loc)
    o=bpy.context.object; o.name=name; o.scale=(size[0],size[1],1.0)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    o.rotation_euler=rot; set_mat(o,mat)
    return o

def mesh_obj(name,verts,faces,mat,bev=0.0,smooth_shade=False):
    me=bpy.data.meshes.new(name); me.from_pydata(verts,[],faces); me.update()
    o=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(o); set_mat(o,mat)
    if mat in BRICK_MATS: uv_cube(o)
    if bev>0:
        b=o.modifiers.new('Bevel','BEVEL'); b.width=bev; b.segments=2; b.limit_method='ANGLE'; b.angle_limit=radians(40)
    if smooth_shade:smooth(o)
    return o

# ---------- GROUND / ENVIRONMENT ----------
box('Ground',(0,10,-0.25),(120,120,0.5),M_GROUND,0)
# stylised plaza / terrace in front
box('PlazaBase',(0,-7.2,0.025),(30,10.5,0.05),M_PAVE_R,0.02)
for ix in range(8):
    for iz in range(3):
        if (ix+iz)%2==0:
            box('PlazaTile',( -13.1+ix*3.75, -10.8+iz*3.1, 0.075),(3.55,2.95,0.035),M_PAVE,0.015)
box('Curb',(0,-12.35,0.05),(30,0.36,0.10),M_PAVE_G,0.025)
# distant hills / clouds for a bright concept backdrop
for i,(x,y,s) in enumerate([(-30,26,11),(-6,30,14),(24,28,12),(48,34,15)]):
    o=ico('Hill%d'%i,(x,y,1.5), (s,s*1.2,s*0.42), M_HILL, sub=2); o.scale.z=s*0.40
for i,(x,y,z,s) in enumerate([(-24,42,24,7),(-4,52,30,9),(24,46,26,8),(46,58,32,10)]):
    for k,cx in enumerate([-0.6,0.0,0.65]):
        ico('Cloud%d_%d'%(i,k),(x+cx*s,y,z+0.18*s*(k%2)), (s*(0.72 if k!=1 else 0.92),s*0.34,s*0.36), M_CLOUD, sub=2)

# ---------- BUILDING MASSING ----------
W,D=24.0,18.0
EAVE=10.6
RIDGE_Z=15.4
# main walls: rusticated ground floor + stone brick upper floors
box('GroundFloor',(0,D/2,2.0),(W,D,4.0),M_RUSTIC,0.05)
box('UpperFloors',(0,D/2,4.0+(EAVE-4.0)/2),(W,D,EAVE-4.0),M_STONE,0.05)
# plinth
box('Plinth',(0,D/2,0.32),(W+0.25,D+0.25,0.64),M_TRIM_D,0.05)
# stone string courses
box('BeltLow',(0,-0.045,3.84),(W+0.1,0.14,0.24),M_TRIM,0.03)
box('BeltHigh',(0,-0.045,7.42),(W+0.1,0.14,0.24),M_TRIM,0.03)
box('SideBelt',(-W/2-0.04,D/2,7.42),(0.14,D,0.24),M_TRIM,0.03)

# main roof (ridge along X)
th=atan(4.8/9.8); sl=math.hypot(9.8,4.8)
box('RoofFront',(0,4.1,13.0),(W+1.6,sl,0.30),M_ROOF,0.03,(th,0,0))
box('RoofBack',(0,D-4.1,13.0),(W+1.6,sl,0.30),M_ROOF,0.03,(-th,0,0))
# ridge cap
cyl('RidgeCap',(0,D/2,RIDGE_Z+0.12),0.20,W+1.8,M_ROOF_D,verts=12,rot=(0,pi/2,0))
# eaves fascia & rafters
box('EaveFasciaF',(0,-0.86,10.48),(W+1.75,0.18,0.26),M_TIMBER,0.03)
box('EaveFasciaB',(0,D+0.86,10.48),(W+1.75,0.18,0.26),M_TIMBER,0.03)
for x in [ -11.4+2.1*i for i in range(12)]:
    box('RafterF',(x,-0.48,10.52),(0.16,0.78,0.18),M_TIMBER,0.02)
# gable end triangles (left / right)
def gable_end(xc,sign):
    x0=xc-0.14; x1=xc+0.14
    y0=-0.02; y1=D+0.02; zm=EAVE-0.02; zr=RIDGE_Z
    v=[(x0,y0,zm),(x0,y1,zm),(x0,D/2,zr),(x1,y0,zm),(x1,y1,zm),(x1,D/2,zr)]
    f=[(0,1,2),(3,5,4),(0,3,4,1),(1,4,5,2),(2,5,3,0)]
    return mesh_obj('GableEnd',v,f,M_STONE,0.03)
gable_end(-W/2+0.12,1); gable_end(W/2-0.12,-1)

# ---------- CENTRAL RISALIT BAY ----------
RW=7.4; RY=-1.15; RH=11.2; RPEAK=15.0
box('RisalitBody',(0,RY/2,RH/2),(RW,-RY,RH),M_STONE,0.05)
box('RisalitGround',(0,RY/2+0.02,2.0),(RW+0.02,-RY+0.04,4.0),M_RUSTIC,0.04)
box('RisalitPlinth',(0,RY/2,0.32),(RW+0.22,-RY+0.22,0.64),M_TRIM_D,0.04)
box('RisalitBelt',(0,RY-0.04,3.84),(RW+0.08,0.13,0.24),M_TRIM,0.03)
box('RisalitBelt2',(0,RY-0.04,7.42),(RW+0.08,0.13,0.24),M_TRIM,0.03)
# risalit gable triangle
x0=-RW/2; x1=RW/2
v=[(x0,RY-0.06,RH),(x1,RY-0.06,RH),(0,RY-0.06,RPEAK),(x0,RY+0.22,RH),(x1,RY+0.22,RH),(0,RY+0.22,RPEAK)]
mesh_obj('RisalitGable',v,[(0,1,2),(3,5,4),(0,3,4,1),(1,4,5,2),(2,5,3,0)],M_STONE,0.035)
# cross gable roof
ang=atan((RPEAK-RH)/(RW/2+0.45)); slen=math.hypot((RW/2+0.45),(RPEAK-RH)); gy0=-1.9; gy1=6.4; gd=gy1-gy0
for sx in (-1,1):
    box('CrossRoof',(sx*(RW/4+0.1),(gy0+gy1)/2,(RPEAK+RH)/2+0.05),(slen,gd,0.28),M_ROOF,0.03,(0,sx*ang,0))
cyl('CrossRidge',(0,(gy0+gy1)/2,RPEAK+0.16),0.19,gd,M_ROOF_D,12,rot=(pi/2,0,0))
# gable bargeboards (timber trims along the sloping edges, at front)
for sx in (-1,1):
    box('Bargeboard',(sx*(RW/4+0.22),gy0-0.02,(RPEAK+RH)/2+0.10),(slen+0.25,0.16,0.24),M_TIMBER,0.025,(0,sx*ang,0))
box('Finial',(0,gy0-0.05,RPEAK+0.75),(0.16,0.16,1.35),M_TIMBER,0.03)
ico('FinialKnob',(0,gy0-0.05,RPEAK+1.45),(0.22,0.22,0.26),M_ROOF_D,1)
# risalit attic oculus
cyl('OculusFrame',(0,RY-0.11,12.78),0.62,0.12,M_TRIM,verts=20,rot=(pi/2,0,0),bev=0.02)
cyl('OculusGlass',(0,RY-0.18,12.78),0.44,0.06,M_GLASS_LIT,verts=20,rot=(pi/2,0,0))
for a in range(4):
    box('OculusBar',(0,RY-0.23,12.78),(0.06,0.05,0.82),M_TIMBER,0.01,rot=(0,a*pi/4,0))

# ---------- DORMERS ----------
def dormer(x,y_base=4.4,z_base=12.15):
    bw=2.3; d=2.6
    box('DormerBody',(x,y_base,z_base+0.95),(bw,d,1.9),M_STONE,0.04)
    # front window
    box('DormerWin',(x,y_base-d/2-0.04,z_base+0.95),(1.05,0.10,1.25),M_GLASS,0.02)
    box('DormerLintel',(x,y_base-d/2-0.07,z_base+1.66),(1.4,0.16,0.18),M_TRIM,0.03)
    box('DormerSill',(x,y_base-d/2-0.11,z_base+0.26),(1.45,0.26,0.16),M_TRIM,0.03)
    for sx in (-1,1):
        box('DormerShutter',(x+sx*0.78,y_base-d/2-0.08,z_base+0.95),(0.34,0.08,1.28),M_SHUTTER,0.02)
    # little gable roof
    da=atan(0.78/1.35); dl=math.hypot(1.35,0.78)
    for sx in (-1,1):
        box('DormerRoof',(x+sx*0.68,y_base,z_base+2.24),(dl,d+0.7,0.19),M_ROOF,0.025,(pi/2,0,0))
        # rebuild orient properly below
    # remove wrong-rot slabs and create correct left/right gable slabs
    for o in [o for o in bpy.data.objects if o.name.startswith('DormerRoof')]: bpy.data.objects.remove(o,do_unlink=True)
    for sx in (-1,1):
        box('DormerRoof',(x+sx*0.70,y_base,z_base+2.27),(dl,d+0.75,0.19),M_ROOF,0.025,(0,sx*da,0))
    # triangular gable face
    vv=[(x-1.42,y_base-d/2-0.05,z_base+1.85),(x+1.42,y_base-d/2-0.05,z_base+1.85),(x,y_base-d/2-0.05,z_base+2.86),
        (x-1.42,y_base-d/2+0.08,z_base+1.85),(x+1.42,y_base-d/2+0.08,z_base+1.85),(x,y_base-d/2+0.08,z_base+2.86)]
    mesh_obj('DormerGable',vv,[(0,1,2),(3,5,4),(0,3,4,1),(1,4,5,2),(2,5,3,0)],M_STONE,0.03)
    box('DormerFinial',(x,y_base-d/2-0.08,z_base+2.9),(0.12,0.12,0.55),M_TIMBER,0.02)
dormer(-8.2,4.2,12.0); dormer(8.4,4.2,12.0)

# chimneys
def chimney(x,y,top=16.7):
    box('Chimney',(x,y,(top-2.0)/2+2.0),(1.45,1.35,top-3.2),M_RUSTIC,0.04)
    box('ChimneyCap',(x,y,top-0.05),(1.72,1.62,0.26),M_TRIM,0.04)
    box('ChimneyBand',(x,y,top-0.85),(1.55,1.45,0.18),M_TRIM_D,0.03)
    for dx in (-0.34,0.34):
        cyl('ChimneyPot',(x+dx,y,top+0.38),0.20,0.72,M_POT,12,bev=0.02)
chimney(-6.4,11.6,16.9); chimney(6.6,12.4,17.1)

# ---------- WINDOWS / DOORS / SHUTTERS ----------
def flower_box(x,y,z,w=1.25,colors=None):
    box('FlowerBox',(x,y,z),(w,0.30,0.30),M_OAK,0.025)
    box('FlowerBoxSoil',(x,y-0.02,z+0.16),(w-0.12,0.24,0.06),mat_simple('Soil','#4f3a2b',0.95),0.01)
    n=max(3,int(w/0.27))
    for i in range(n):
        fx=x-w/2+0.14+i*(w-0.28)/(n-1)
        ico('FlowLeaf',(fx,y-0.02,z+0.25),(0.17,0.16,0.15),M_LEAF if i%2 else M_LEAF_L,1)
        if colors:
            col=colors[i%len(colors)]
            ico('Flower',(fx,y-0.10,z+0.36),(0.12,0.11,0.11),col,1)

def window_front(x,z,w=1.15,h=1.9,shutters=True,flowers=False,lit=False,arch=False,frame_mat=M_TRIM,wall_y=0.0,ris=False):
    y=wall_y
    gm=M_GLASS_LIT if lit else M_GLASS
    # stone surround
    box('WinL',(x-w/2-0.11,y-0.055,z),(0.22,0.13,h+0.44),frame_mat,0.025)
    box('WinR',(x+w/2+0.11,y-0.055,z),(0.22,0.13,h+0.44),frame_mat,0.025)
    box('WinTop',(x,y-0.06,z+h/2+0.15),(w+0.48,0.15,0.28),frame_mat,0.03)
    box('WinSill',(x,y-0.12,z-h/2-0.10),(w+0.56,0.26,0.16),frame_mat,0.03)
    # keystone
    box('KeyStone',(x,y-0.085,z+h/2+0.17),(0.26,0.17,0.36),M_TRIM,0.025)
    # glass + mullions
    box('WinGlass',(x,y-0.02,z),(w,h,0.10),gm,0.015)
    box('WinMullV',(x,y-0.075,z),(0.07,0.05,h),M_OAK,0.008)
    box('WinMullH',(x,y-0.075,z+h*0.12),(w,0.05,0.07),M_OAK,0.008)
    if shutters:
        for sx in (-1,1):
            px=x+sx*(w/2+0.44)
            box('Shutter',(px,y-0.075,z),(0.52,0.09,h+0.04),M_SHUTTER,0.025)
            box('ShutterPanel',(px,y-0.13,z),(0.36,0.035,h-0.22),M_SHUTTER_L,0.02)
            for k in range(3):
                box('ShutterSlat',(px,y-0.155,z-h*0.26+k*h*0.26),(0.34,0.02,0.045),M_SHUTTER,0.005)
            box('ShutterHinge',(px-sx*0.22,y-0.12,z+h*0.38),(0.12,0.05,0.07),M_IRON,0.01)
    if flowers:
        flower_box(x,y-0.25,z-h/2-0.30,w+0.15,[M_FLOWER_R,M_FLOWER_O,M_FLOWER_P])

def window_side(y,z,w=1.15,h=1.85,shutters=True,flowers=False,lit=False,x_wall=-W/2):
    # window on left wall (faces -X); y is position along depth
    x=x_wall; gm=M_GLASS_LIT if lit else M_GLASS
    for sy in (-1,1):
        box('SWinJamb',(x-0.055,y+sy*(w/2+0.11),z),(0.13,0.22,h+0.44),M_TRIM,0.025)
    box('SWinTop',(x-0.06,y,z+h/2+0.15),(0.15,w+0.48,0.28),M_TRIM,0.03)
    box('SWinSill',(x-0.12,y,z-h/2-0.10),(0.26,w+0.56,0.16),M_TRIM,0.03)
    box('SWinGlass',(x-0.02,y,z),(0.10,w,h),gm,0.015)
    box('SWinMullV',(x-0.075,y,z),(0.05,0.07,h),M_OAK,0.008)
    box('SWinMullH',(x-0.075,y,z+h*0.12),(0.05,w,0.07),M_OAK,0.008)
    if shutters:
        for sy in (-1,1):
            py=y+sy*(w/2+0.44)
            box('SShutter',(x-0.075,py,z),(0.09,0.52,h+0.04),M_SHUTTER,0.025)
            box('SShutterPanel',(x-0.13,py,z),(0.035,0.36,h-0.22),M_SHUTTER_L,0.02)
    if flowers:
        fb=flower_box(0,0,0,1,None)
        for o in []: pass
        # simple side flower box
        box('SFlowerBox',(x-0.28,y,z-h/2-0.30),(0.30,w+0.15,0.30),M_OAK,0.025)
        for i in range(4):
            fy=y-w/2+0.12+i*(w-0.24)/3
            ico('SFlowLeaf',(x-0.30,fy,z-h/2-0.08),(0.16,0.17,0.15),M_LEAF if i%2 else M_LEAF_L,1)
            ico('SFlower',(x-0.37,fy,z-h/2+0.04),(0.11,0.12,0.11),[M_FLOWER_R,M_FLOWER_O][i%2],1)

def half_arch(name,x,y,z,r_in,r_out,depth,mat,n=14):
    verts=[]; faces=[]
    for i in range(n+1):
        a=pi*i/n
        for yy,r in ((y-depth/2,r_out),(y-depth/2,r_in),(y+depth/2,r_out),(y+depth/2,r_in)):
            verts.append((x+cos(a)*r,yy,z+sin(a)*r))
    for i in range(n):
        b=i*4
        faces += [(b,b+1,b+5,b+4),(b+2,b+6,b+7,b+3),(b,b+4,b+6,b+2),(b+1,b+3,b+7,b+5)]
    faces += [(0,2,3,1),(n*4,n*4+1,n*4+3,n*4+2)]
    return mesh_obj(name,verts,faces,mat,0.03)

# --- ground floor ---
# main arched double door on the projecting centre bay (front face y=RY)
dz=2.25; dw=1.95
DY=RY
box('MainDoorFrameRecess',(0,DY-0.07,dz/2),(dw+0.25,0.20,dz),M_TRIM_D,0.03)
half_arch('MainDoorArch',0,DY-0.11,dz,dw/2,dw/2+0.42,0.26,M_TRIM)
# door panels
for sx in (-0.46,0.46):
    box('DoorPanel',(sx,DY-0.10,dz/2-0.02),(0.82,0.13,dz-0.10),M_DOOR,0.03)
    box('DoorInset',(sx,DY-0.175,dz/2-0.22),(0.56,0.035,0.95),M_OAK,0.025)
    box('DoorInsetTop',(sx,DY-0.175,dz/2+0.72),(0.56,0.035,0.54),M_GLASS_LIT,0.025)
    box('DoorHandle',(sx*0.25,DY-0.20,1.15),(0.07,0.07,0.28),M_IRON,0.02)
    box('DoorHinge',(sx-sx*0.32,DY-0.19,1.25),(0.10,0.03,0.34),M_IRON,0.015)
# stone doorstep
box('DoorStep',(0,DY-0.32,0.11),(dw+0.55,0.55,0.22),M_TRIM,0.03)
# fanlight half disc above door
cyl('DoorFanlight',(0,DY-0.10,dz),dw/2,0.08,M_GLASS_LIT,verts=24,rot=(pi/2,0,0))
# lanterns flanking door on risalit face
for sx in (-1.95,1.95):
    box('LampArm',(sx,DY-0.28,2.55),(0.08,0.55,0.08),M_IRON,0.015)
    box('LampFrame',(sx,DY-0.55,2.33),(0.28,0.28,0.42),M_IRON,0.02)
    box('LampGlow',(sx,DY-0.55,2.33),(0.20,0.20,0.32),M_LAMP,0.02)
    box('LampTop',(sx,DY-0.55,2.58),(0.36,0.36,0.09),M_IRON,0.02)
# name plaque on the risalit below the gable oculus
box('PlaqueBoard',(0,DY-0.14,10.55),(3.8,0.12,0.86),M_TIMBER,0.04)
plane('PlaqueArt',(0,DY-0.215,10.55),(3.6,0.72),M_PLAQUE)
# left bay tavern windows
window_front(-9.9,1.95,w=1.35,h=2.0,shutters=True,flowers=False,lit=True)
window_front(-6.1,1.95,w=1.35,h=2.0,shutters=True,flowers=True,lit=True)
# right bay ground window + service door behind stairs
window_front(5.4,1.95,w=1.25,h=1.95,shutters=True,flowers=False,lit=True)
# ground-floor right service door (behind staircase)
box('ServiceDoor',(9.2,-0.075,1.15),(1.15,0.14,2.3),M_DOOR,0.03)
box('ServiceDoorInset',(9.2,-0.155,1.38),(0.82,0.04,1.0),M_OAK,0.02)
box('ServiceDoorFrameT',(9.2,-0.09,2.36),(1.55,0.17,0.20),M_TRIM,0.03)
# left wall ground windows
window_side(4.3,1.95,w=1.25,h=1.95,shutters=True,lit=False)
window_side(9.0,1.95,w=1.25,h=1.95,shutters=True,flowers=True,lit=False)
window_side(13.4,1.95,w=1.25,h=1.95,shutters=True,lit=False)

# --- floor 2 (behind veranda) ---
window_front(-9.4,5.85,w=1.2,h=1.85,shutters=True,flowers=False,lit=True)
window_front(-6.0,5.85,w=1.2,h=1.85,shutters=True,flowers=True,lit=False)
# veranda door at centre bay (on risalit face)
box('VerandaDoor',(0,RY-0.07,5.0),(1.15,0.15,2.05),M_DOOR,0.03)
box('VerandaDoorGlass',(0,RY-0.16,5.35),(0.74,0.04,1.10),M_GLASS_LIT,0.02)
box('VerandaDoorInset',(0,RY-0.16,4.55),(0.74,0.04,0.55),M_OAK,0.02)
box('VerandaDoorFrameT',(0,RY-0.09,6.17),(1.62,0.18,0.22),M_TRIM,0.03)
for sx in (-1,1):
    box('VerandaDoorJamb',(sx*0.73,RY-0.085,5.02),(0.18,0.18,2.25),M_TRIM,0.03)
window_front(5.3,5.9,w=1.1,h=1.8,shutters=True,flowers=False,lit=False)
window_front(8.9,5.9,w=1.1,h=1.8,shutters=True,flowers=False,lit=True)
# left wall floor2 windows
window_side(4.3,5.9,w=1.2,h=1.8,shutters=True,lit=True)
window_side(9.0,5.9,w=1.2,h=1.8,shutters=True,flowers=False,lit=False)
window_side(13.4,5.9,w=1.2,h=1.8,shutters=True,lit=False)

# --- floor 3 (above veranda roof) ---
for x,z,w,h,fl,lit in [(-10.3,9.25,1.0,1.65,True,False),(-7.25,9.25,1.0,1.65,True,True),(-4.3,9.25,1.0,1.65,True,False),
                       (4.3,9.25,1.0,1.65,True,False),(7.25,9.25,1.0,1.65,True,True),(10.3,9.25,1.0,1.65,True,False)]:
    window_front(x,z,w=w,h=h,shutters=True,flowers=fl,lit=lit)
# risalit floor3 twin windows + small balcony rail
window_front(-1.35,9.15,w=1.05,h=1.65,shutters=True,flowers=False,lit=True,frame_mat=M_TRIM,wall_y=RY)
window_front(1.35,9.15,w=1.05,h=1.65,shutters=True,flowers=True,lit=False,frame_mat=M_TRIM,wall_y=RY)
# left wall floor3 windows
window_side(4.3,9.15,w=1.05,h=1.65,shutters=True,lit=False)
window_side(9.0,9.15,w=1.05,h=1.65,shutters=True,lit=False)
window_side(13.4,9.15,w=1.05,h=1.65,shutters=True,lit=True)
# gable end small round window
cyl('SideOculusFrame',(-W/2-0.11,D/2,12.95),0.62,0.12,M_TRIM,20,rot=(0,pi/2,0),bev=0.02)
cyl('SideOculusGlass',(-W/2-0.18,D/2,12.95),0.42,0.06,M_GLASS_LIT,20,rot=(0,pi/2,0))

# quoins (light stone corner blocks on front facade & risalit)
def quoins(x, z0=0.4, z1=10.5, y=-0.05, side=0):
    z=z0; i=0
    while z<z1:
        wq=0.62 if i%2==0 else 0.46
        hq=0.46
        cx=x+(0.02 if side==0 else 0)
        box('Quoin',(cx,y,z),(wq,0.12,hq-0.035),M_TRIM,0.02)
        z+=hq; i+=1
for sx in (-1,1):
    for k in range(2):
        z=0.55; i=k
        while z<10.5:
            wq=0.58 if (i+k)%2==0 else 0.44
            box('Quoin',(sx*(W/2-0.04 + (0.04 if k==0 else -0.02)),-0.055,z),(wq,0.13,0.46),M_TRIM,0.02)
            z+=0.48; i+=1
for sx in (-1,1):
    z=0.6; i=0
    while z<10.9:
        wq=0.46 if i%2==0 else 0.34
        box('RQuoin',(sx*(RW/2-0.02),RY-0.075,z),(wq,0.13,0.45),M_TRIM,0.02)
        z+=0.47; i+=1

# ---------- TAVERN AWNING (left bay) ----------
aw_x=-7.65; aw_w=8.4; aw_n=9
for i in range(aw_n):
    px=aw_x-aw_w/2+(i+0.5)*aw_w/aw_n
    mat_s=M_CANVAS_R if i%2==0 else M_CANVAS_C
    box('TavernAwning',(px,-0.82,3.14),(aw_w/aw_n+0.02,1.72,0.065),mat_s,0.02,(-0.23,0,0))
    box('TavernValance',(px,-1.65,2.85),(aw_w/aw_n+0.02,0.06,0.28),mat_s,0.015)
box('AwningBar',(aw_x,-1.66,2.99),(aw_w+0.12,0.10,0.09),M_TIMBER,0.02)
for sx in (-1,1):
    box('AwningBracket',(aw_x+sx*(aw_w/2-0.1),-0.55,2.98),(0.08,1.1,0.08),M_TIMBER,0.015,(-0.35,0,0))

def barrel(x,y,z=0,s=1.0):
    cyl('Barrel',(x,y,z+0.48*s),0.36*s,0.96*s,M_BARREL,14,bev=0.03)
    for zz in (0.22,0.75):
        cyl('BarrelBand',(x,y,z+zz*s),0.385*s,0.075*s,M_IRON,14)
    cyl('BarrelTop',(x,y,z+0.965*s),0.32*s,0.04*s,M_OAK,14)
def crate(x,y,z=0,s=1.0,mat=M_OAK):
    box('Crate',(x,y,z+0.36*s),(0.78*s,0.72*s,0.72*s),mat,0.03)
    box('CrateTrim',(x,y,z+0.74*s),(0.84*s,0.78*s,0.07*s),M_TIMBER,0.02)
def pot_plant(x,y,z=0,flower=M_FLOWER_O,s=1.0):
    cyl('Pot',(x,y,z+0.25*s),0.28*s,0.50*s,M_POT,14,bev=0.025)
    cyl('PotRim',(x,y,z+0.52*s),0.32*s,0.10*s,M_POT,14,bev=0.02)
    for i in range(3):
        a=i*2.094
        ico('PotLeaf',(x+cos(a)*0.15*s,y+sin(a)*0.15*s,z+0.70*s),(0.28*s,0.28*s,0.24*s),M_LEAF if i%2 else M_LEAF_L,1)
        ico('PotFlower',(x+cos(a)*0.18*s,y+sin(a)*0.18*s,z+0.86*s),(0.15*s,0.15*s,0.14*s),flower,1)

# ---------- VERANDA + EXTERNAL STAIRCASE ----------
VD=2.05
# deck
box('VerandaDeck',(0,-VD/2+0.02,3.88),(W+0.35,VD,0.24),M_DECK,0.035)
box('VerandaEdgeBeam',(0,-VD+0.03,3.72),(W+0.45,0.20,0.28),M_TIMBER,0.03)
# deck plank grooves (thin dark strips)
for i in range(10):
    box('DeckGroove',(0,-VD+0.18+i*0.18,4.005),(W+0.25,0.025,0.012),M_TIMBER,0.0)
# posts (left of stairs) + landing side posts
post_x=[-11.5,-8.5,-5.5,-2.35,1.85]
for px in post_x:
    box('VerandaPost',(px,-VD+0.12,3.52),(0.22,0.22,6.95),M_TIMBER,0.035)
    box('VerandaPostBase',(px,-VD+0.12,0.25),(0.36,0.36,0.5),M_TRIM_D,0.04)
    # bracket
    box('PostBrace',(px,-VD+0.48,6.25),(0.14,0.82,0.16),M_TIMBER,0.025,(0.45,0,0))
# posts under right landing
for px,py in [(11.5,-2.85),(11.5,-0.45)]:
    box('LandingPost',(px,py,1.98),(0.22,0.22,3.96),M_TIMBER,0.035)
    box('LandingPostBase',(px,py,0.25),(0.36,0.36,0.5),M_TRIM_D,0.04)
# veranda pent roof
ang2=atan(0.62/2.40); sl2=math.hypot(2.40,0.62)
box('VerandaRoof',(0,-1.16,7.28),(W+0.9,sl2+0.15,0.18),M_ROOF,0.025,(ang2,0,0))
box('VerandaFascia',(0,-2.34,6.94),(W+0.95,0.16,0.25),M_TIMBER,0.03)
for x in [-11.2+2.05*i for i in range(12)]:
    box('VerandaRafter',(x,-1.75,6.98),(0.13,1.2,0.16),M_TIMBER,0.02,(ang2,0,0))
# beam at post tops
box('VerandaBeam',(-5.4,-VD+0.12,6.92),(12.7,0.22,0.26),M_TIMBER,0.035)
# railing left section (x -12..2.45) at front edge
rail_x0=-11.9; rail_x1=2.42
box('RailTop',((rail_x0+rail_x1)/2,-VD+0.02,4.98),(rail_x1-rail_x0,0.14,0.12),M_TIMBER,0.025)
box('RailBot',((rail_x0+rail_x1)/2,-VD+0.02,4.22),(rail_x1-rail_x0,0.09,0.09),M_TIMBER,0.02)
nb=int((rail_x1-rail_x0)/0.42)
for i in range(nb+1):
    x=rail_x0+(rail_x1-rail_x0)*i/nb
    box('Baluster',(x,-VD+0.02,4.60),(0.065,0.065,0.72),M_IRON,0.012)
# flower boxes hung on railing
flower_box(-9.4,-VD-0.09,5.25,1.5,[M_FLOWER_R,M_FLOWER_O,M_FLOWER_P])
flower_box(-4.6,-VD-0.09,5.25,1.5,[M_FLOWER_O,M_FLOWER_P,M_FLOWER_R])
# main sign board on veranda fascia (front centre-left)
box('MainSignBoard',(-3.4,-2.46,6.97),(8.6,0.14,1.22),M_TIMBER,0.04)
plane('MainSignArt',(-3.4,-2.545,6.97),(8.36,1.06),M_SIGN_MAIN)
for sx in (-7.4,0.6):
    box('SignBracket',(sx,-2.40,7.72),(0.10,0.18,0.6),M_IRON,0.02)

# --- external stone staircase (parallel to facade, right side, bottom at x=2.7 -> landing at x=10.0) ---
ST_X0=2.70; ST_RUN=0.365; ST_RISE=0.20; NSTEP=20; ST_W=1.66; ST_Y=-2.76
PAR_Y=ST_Y-ST_W/2-0.17
for i in range(NSTEP):
    top=(i+1)*ST_RISE
    cx=ST_X0+(i+0.5)*ST_RUN
    # darker riser/body + lighter overhanging tread slab so steps read clearly
    box('StairBody',(cx,ST_Y,top/2),(ST_RUN+0.012,ST_W,top),M_TRIM_D,0.02)
    box('StairTread',(cx,ST_Y-0.015,top-0.035),(ST_RUN+0.075,ST_W+0.07,0.075),M_TRIM,0.022)
    # chunky stepped stone parapet along the outer side (iconic European exterior stair)
    box('StairParapet',(cx,PAR_Y,top+0.43),(ST_RUN+0.024,0.30,0.86),M_STONE,0.02)
    box('StairParapetCap',(cx,PAR_Y,top+0.91),(ST_RUN+0.085,0.42,0.115),M_TRIM,0.026)
# top landing (timber deck extension to outer y and right side)
box('StairLanding',(11.08,-2.66,3.88),(2.14,2.02,0.24),M_DECK,0.035)
box('StairLandingBeam',(11.08,-3.66,3.72),(2.20,0.18,0.26),M_TIMBER,0.03)
box('LandingSideBeam',(12.14,-1.65,3.72),(0.18,3.35,0.26),M_TIMBER,0.03)
# stone newel pier at stair bottom with a flower pot
box('StairPier',(ST_X0-0.22,PAR_Y,0.68),(0.50,0.44,1.36),M_TRIM,0.035)
box('StairPierCap',(ST_X0-0.22,PAR_Y,1.40),(0.62,0.56,0.15),M_TRIM_D,0.03)
pot_plant(ST_X0-0.22,PAR_Y,1.47,M_FLOWER_R,0.78)
# landing stone parapet (outer + right side) with capstones
box('LandParapetOuter',(11.15,-3.72,4.54),(2.02,0.30,0.94),M_STONE,0.025)
box('LandParapetOuterCap',(11.15,-3.72,5.055),(2.20,0.44,0.12),M_TRIM,0.028)
box('LandParapetSide',(12.16,-1.90,4.54),(0.30,3.64,0.94),M_STONE,0.025)
box('LandParapetSideCap',(12.16,-1.90,5.055),(0.44,3.82,0.12),M_TRIM,0.028)
for px,py in [(12.16,-3.72),(12.16,-0.12),(10.14,-3.72)]:
    box('LandPier',(px,py,4.62),(0.46,0.46,1.12),M_TRIM,0.035)
    box('LandPierCap',(px,py,5.24),(0.58,0.58,0.14),M_TRIM_D,0.03)
# flower box resting on the landing parapet cap
flower_box(11.28,-3.72,5.31,1.25,[M_FLOWER_O,M_FLOWER_R,M_FLOWER_P])

# hanging tavern sign under the veranda eave, front-left (readable from street)
sg_x=-10.75; sg_y=-2.30; sg_z=5.86
box('HangBoard',(sg_x,sg_y,sg_z),(1.30,0.14,1.30),M_TIMBER,0.04)
plane('HangArt',(sg_x,sg_y-0.085,sg_z),(1.20,1.20),M_SIGN_HANG)
for dx in (-0.42,0.42):
    box('HangChain',(sg_x+dx,sg_y,sg_z+0.96),(0.05,0.05,0.66),M_IRON,0.01)
box('HangTopBar',(sg_x,sg_y,6.68),(1.45,0.11,0.12),M_IRON,0.02)

# ---------- DECOR / PROPS ----------
# right under-stair props
barrel(10.9,-1.0,0,1.0); barrel(11.8,-0.85,0,0.9)
crate(10.8,-0.4,0,0.95); crate(11.65,-0.35,0.68,0.72)
barrel(3.35,-0.55,0,1.0)
pot_plant(2.1,-0.55,0,M_FLOWER_R,1.05)
# left side of entrance / tavern front
pot_plant(-1.75,-0.48,0,M_FLOWER_O,1.05)
pot_plant(-3.05,-0.48,0,M_FLOWER_P,0.95)
barrel(-11.0,-0.8,0,1.0); barrel(-11.8,-0.65,0,0.88)
crate(-6.9,-0.75,0,0.92); crate(-6.2,-0.92,0,0.72,M_BARREL)
# flower planters along facade between windows
for px in [-8.0,-4.4]:
    box('FrontPlanter',(px,-0.62,0.38),(1.7,0.62,0.72),M_OAK,0.035)
    box('FrontPlanterSoil',(px,-0.62,0.72),(1.52,0.48,0.08),mat_simple('Soil2','#4f3a2b',0.95),0.01)
    for i in range(4):
        fx=px-0.58+i*0.39
        ico('PlanterLeaf',(fx,-0.62,0.86),(0.26,0.25,0.22),M_LEAF if i%2 else M_LEAF_L,1)
        ico('PlanterFlower',(fx,-0.66,1.02),(0.14,0.14,0.13),[M_FLOWER_R,M_FLOWER_O,M_FLOWER_P][i%3],1)
# bench outside tavern
bpy.ops.mesh.primitive_cube_add(size=1,location=(-4.9,-1.55,0.48)); bn=bpy.context.object
bx=-4.9; by=-1.62
# simple bench (no group transform)
for k in range(2):
    box('BenchSeat',(bx,by+k*0.20,0.46),(1.9,0.16,0.10),M_OAK,0.025)
for sx in (-0.78,0.78):
    box('BenchLeg',(bx+sx,by+0.12,0.23),(0.14,0.62,0.46),M_IRON,0.025)
box('BenchBack',(bx,by+0.42,0.82),(1.9,0.10,0.42),M_OAK,0.03,(-0.12,0,0))
# ivy patch on left front corner / wall
for i in range(16):
    z=0.6+i*0.38+random.uniform(-0.12,0.12)
    x=-W/2+random.uniform(-0.03,0.04)
    y=random.uniform(-0.04,1.3) if i<8 else random.uniform(-0.05,0.9)
    ico('Ivy',(x-0.03,-0.03 if y<0.05 else y,z),(0.26+random.random()*0.2,0.10,0.22+random.random()*0.18),M_LEAF if i%3 else M_LEAF_L,1)
# street lamp & stylised trees framing
def tree(x,y,s=1.0):
    cyl('TreeTrunk',(x,y,1.4*s),0.22*s,2.8*s,M_BARREL,10,bev=0.03)
    for dx,dy,dz,rx,ry,rz,mm in [(0,0,3.55,2.1,1.85,2.1,M_LEAF),(-0.95,0.2,3.15,1.45,1.25,1.45,M_LEAF),(0.95,-0.1,3.25,1.5,1.3,1.5,M_LEAF),(0.1,0.1,4.35,1.35,1.1,1.35,M_LEAF_L)]:
        ico('TreeCanopy',(x+dx*s,y+dy*s,dz*s),(rx*s,ry*s,rz*s),mm,2)
def lamp_post(x,y):
    cyl('LampPole',(x,y,2.9),0.09,5.8,M_IRON,10)
    cyl('LampBase',(x,y,0.35),0.22,0.7,M_IRON,12)
    box('LampArm',(x,y+0.6,5.65),(0.10,1.35,0.10),M_IRON,0.02)
    box('LampLantern',(x,y+1.18,5.35),(0.40,0.40,0.56),M_IRON,0.03)
    box('LampLanternGlow',(x,y+1.18,5.35),(0.30,0.30,0.44),M_LAMP,0.02)
    box('LampCap',(x,y+1.18,5.68),(0.52,0.52,0.10),M_IRON,0.03)
tree(-17.6,-2.4,0.95); tree(16.4,3.6,0.92); tree(-18.0,12.0,1.18)
lamp_post(-16.8,-9.6); lamp_post(16.6,-9.6)
# flower pots on plaza edge
pot_plant(-11.8,-10.8,0,M_FLOWER_R,1.15)
pot_plant(11.8,-10.8,0,M_FLOWER_O,1.15)
# hanging lanterns under veranda
for lx in [-10.4,-7.0,-3.5,1.0,6.2]:
    box('VerChain',(lx,-1.25,6.35),(0.04,0.04,0.72),M_IRON,0.0)
    box('VerLantern',(lx,-1.25,5.86),(0.27,0.27,0.38),M_IRON,0.02)
    box('VerLanternGlow',(lx,-1.25,5.86),(0.19,0.19,0.29),M_LAMP,0.015)
# bunting flags between lamp posts?? skip; add small wall plaques near door
box('NoticeBoard',(-10.3,-0.16,2.95),(1.25,0.10,0.85),M_TIMBER,0.03)
box('NoticeBoardPaper',(-10.3,-0.22,2.95),(1.05,0.04,0.66),M_CANVAS_C,0.01)

# ---------- LIGHTS / WORLD / CAMERA / RENDER ----------
world=bpy.data.worlds.new('World'); sc.world=world; world.use_nodes=True
bg=world.node_tree.nodes['Background']; bg.inputs[0].default_value=rgb('#8fc0ee'); bg.inputs[1].default_value=0.65
# sun
bpy.ops.object.light_add(type='SUN',location=(-18,-24,26))
sun=bpy.context.object; sun.data.energy=4.6; sun.data.color=rgb('#ffe4bd')[0:3]; sun.data.angle=radians(3.5)
sun.rotation_euler=(radians(52),radians(-16),radians(-38))
# fill area
bpy.ops.object.light_add(type='AREA',location=(12,-16,10))
fill=bpy.context.object; fill.data.energy=700; fill.data.size=10; fill.data.color=rgb('#bcd8ff')[0:3]; fill.rotation_euler=(radians(72),0,radians(145))
# warm interior/window practical lights (point lamps)
for lp in [(0,-3.0,4.8),(-7.6,-2.7,3.4)]:
    bpy.ops.object.light_add(type='POINT',location=lp)
    p=bpy.context.object; p.data.energy=90; p.data.color=rgb('#ffc978')[0:3]; p.data.shadow_soft_size=0.5
# render settings
sc.render.engine='BLENDER_EEVEE'
sc.render.resolution_x=1400; sc.render.resolution_y=900; sc.render.resolution_percentage=100
sc.render.image_settings.file_format='PNG'
sc.view_settings.look='AgX - Punchy'
try: sc.eevee.taa_render_samples=64
except Exception: pass
try: sc.eevee.use_gtao=True; sc.eevee.gtao_distance=2.5; sc.eevee.gtao_factor=1.2
except Exception: pass
try: sc.eevee.use_bloom=True; sc.eevee.bloom_intensity=0.06; sc.eevee.bloom_threshold=1.0
except Exception: pass
try: sc.eevee.use_ssr=True
except Exception: pass
sc.render.film_transparent=False
# camera
bpy.ops.object.camera_add(location=(-19.5,-31.0,8.6))
cam=bpy.context.object; sc.camera=cam
target=Vector((-0.8,4.2,7.4))
direction=target-cam.location; cam.rotation_euler=direction.to_track_quat('-Z','Y').to_euler()
cam.data.lens=36
# output: hero 3/4
out=os.path.join(OUT_DIR,'inn_concept_r1_raw.png')
sc.render.filepath=out
bpy.ops.render.render(write_still=True)
print('CONCEPT_RENDERED',out)
# second view: front elevation (orthographic, for layout confirmation)
cam.data.type='ORTHO'; cam.data.ortho_scale=31.5
cam.location=(0.8,-45.0,7.9)
target2=Vector((0.8,0.0,7.4))
cam.rotation_euler=(target2-cam.location).to_track_quat('-Z','Y').to_euler()
sc.render.resolution_x=1100; sc.render.resolution_y=780
out2=os.path.join(OUT_DIR,'inn_concept_r1_front.png')
sc.render.filepath=out2
bpy.ops.render.render(write_still=True)
print('CONCEPT_FRONT',out2)
