import bpy, bmesh, math, os, json, random
from mathutils import Vector, Euler
from math import sin, cos, pi, radians
random.seed(11)
ROOT='/Users/orangemoon/roadlight-m7-furniture'
OUT=os.path.join(ROOT,'assets/models/lakeside/tavern/components')
TEX=os.path.join(OUT,'textures')
THUMB=os.path.join(OUT,'thumbs')
os.makedirs(THUMB,exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene

# ---------------- materials ----------------
def _lin(h):
    h=h.lstrip('#'); o=[]
    for i in (0,2,4):
        c=int(h[i:i+2],16)/255.0
        o.append(c/12.92 if c<=0.04045 else ((c+0.055)/1.055)**2.4)
    return (o[0],o[1],o[2],1.0)
MATS={}
def mat_tex(name,texset,metallic=0.0,normal=1.0,darken=None,rough_scale=1.0,emit=None,emit_strength=0.0):
    key=name
    if key in MATS:return MATS[key]
    m=bpy.data.materials.new(name); m.use_nodes=True
    nt=m.node_tree; nodes=nt.nodes; links=nt.links
    bsdf=nodes['Principled BSDF']
    def img(suffix,noncolor=False):
        im=bpy.data.images.load(os.path.join(TEX,f'{texset}_{suffix}.png'))
        if noncolor: im.colorspace_settings.name='Non-Color'
        return im
    alb=nodes.new('ShaderNodeTexImage'); alb.image=img('albedo')
    if darken:
        mx=nodes.new('ShaderNodeMixRGB'); mx.blend_type='MULTIPLY'; mx.inputs['Fac'].default_value=1.0
        mx.inputs['Color2'].default_value=_lin(darken)
        links.new(alb.outputs['Color'],mx.inputs['Color1'])
        links.new(mx.outputs['Color'],bsdf.inputs['Base Color'])
    else:
        links.new(alb.outputs['Color'],bsdf.inputs['Base Color'])
    if emit:
        bsdf.inputs['Emission Color'].default_value=_lin(emit); bsdf.inputs['Emission Strength'].default_value=emit_strength
    bsdf.inputs['Metallic'].default_value=metallic
    r=nodes.new('ShaderNodeTexImage'); r.image=img('rough',True)
    if rough_scale!=1.0:
        mth=nodes.new('ShaderNodeMath'); mth.operation='MULTIPLY'; mth.inputs[1].default_value=rough_scale
        links.new(r.outputs['Color'],mth.inputs[0]); links.new(mth.outputs[0],bsdf.inputs['Roughness'])
    else:
        links.new(r.outputs['Color'],bsdf.inputs['Roughness'])
    if normal>0:
        nimg=nodes.new('ShaderNodeTexImage'); nimg.image=img('normal',True)
        nm=nodes.new('ShaderNodeNormalMap'); nm.inputs['Strength'].default_value=normal
        links.new(nimg.outputs['Color'],nm.inputs['Color']); links.new(nm.outputs['Normal'],bsdf.inputs['Normal'])
    MATS[key]=m; return m
def mat_solid(name,color,rough=0.7,metal=0.0,emit=None,es=0.0,alpha=1.0,coat=0.0):
    if name in MATS:return MATS[name]
    m=bpy.data.materials.new(name); m.use_nodes=True
    b=m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value=_lin(color); b.inputs['Roughness'].default_value=rough; b.inputs['Metallic'].default_value=metal
    if coat>0:
        b.inputs['Coat Weight'].default_value=coat; b.inputs['Coat Roughness'].default_value=0.12
    if alpha<1.0:
        b.inputs['Alpha'].default_value=alpha
        try: m.blend_method='BLEND'
        except Exception: pass
    if emit:
        b.inputs['Emission Color'].default_value=_lin(emit); b.inputs['Emission Strength'].default_value=es
    MATS[name]=m; return m

M_OAK=mat_tex('oak','oak',0.0,0.9,rough_scale=1.0)
M_WALNUT=mat_tex('walnut','walnut',0.0,0.9,rough_scale=1.0)
M_TEAL=mat_tex('teal_paint','teal',0.20,1.0,rough_scale=1.0)
M_STEEL=mat_tex('brushed_steel','steel',0.75,0.5,rough_scale=1.0)
M_IRON=mat_tex('black_iron','iron',0.15,0.4,rough_scale=1.0)
M_COPPER=mat_tex('smooth_copper','copper',0.85,0.6,rough_scale=1.0)
M_BRASS=mat_tex('brushed_brass','brass',0.80,0.7,rough_scale=1.0)
M_CONCRETE=mat_tex('concrete','concrete',0.0,1.0)
M_LEATHER=mat_tex('deep_green_leather','leather',0.0,0.5,rough_scale=1.0)
M_LEAF=mat_tex('leaf_tex','leaf',0.0,0.7)
M_BEER=mat_tex('beer_liquid','amber_beer',0.0,0.3,rough_scale=0.6)
M_FOAM=mat_tex('beer_foam','foam',0.0,0.8)
M_CREAM=mat_solid('cream_enamel','#f2e7d2',0.45,0.05)
M_WHITE=mat_solid('warm_white','#f7efe0',0.5,0.0)
M_BLACK=mat_solid('rubber_black','#181d1e',0.82,0.0)
M_GLASS=mat_solid('glass_pane','#cfe9e8',0.06,0.0,alpha=0.32)
M_BOTTLE_G=mat_solid('bottle_emerald','#1b4635',0.08,0.0,coat=0.85,alpha=0.84)
M_BOTTLE_B=mat_solid('bottle_amber','#5b3119',0.09,0.0,coat=0.85,alpha=0.85)
M_BOTTLE_T=mat_solid('bottle_teal','#1b4c52',0.08,0.0,coat=0.85,alpha=0.80)
M_BOTTLE_R=mat_solid('bottle_burgundy','#5b2229',0.09,0.0,coat=0.85,alpha=0.84)
M_BOTTLE_C=mat_solid('bottle_smoke','#b6c5c0',0.05,0.0,coat=0.85,alpha=0.48)
M_BOTTLE_D=mat_solid('bottle_ink','#1e333c',0.08,0.0,coat=0.85,alpha=0.82)
M_LIQ_AMBER=mat_solid('liquid_amber','#b86b1f',0.12,0.0,coat=0.25)
M_LIQ_RED=mat_solid('liquid_burgundy','#4f1b23',0.13,0.0,coat=0.20)
M_LIQ_GOLD=mat_solid('liquid_gold','#d39a32',0.14,0.0,coat=0.25)
M_LIQ_PALE=mat_solid('liquid_pale','#d8cd9c',0.10,0.0,coat=0.25,alpha=0.86)
M_LIQ_CLEAR=mat_solid('liquid_clear','#d9dfd1',0.07,0.0,coat=0.30,alpha=0.42)
M_LIQ_DARK=mat_solid('liquid_dark','#3b2115',0.12,0.0,coat=0.20)
M_GLOW=mat_solid('glow_warm','#ffd89a',0.4,0.0,emit='#ffd07a',es=3.2)
M_FIRE=mat_solid('glow_fire','#ff9a3c',0.4,0.0,emit='#ff7a22',es=4.5)
M_FIRE_HOT=mat_solid('glow_fire_hot','#ffd278',0.35,0.0,emit='#ffc04a',es=5.5)
M_SOIL=mat_solid('soil','#3f2f24',0.95,0.0)
M_CANVAS=mat_solid('canvas_cream','#efe3c8',0.86,0.0)
M_CAT=mat_solid('cat_fur','#1d2024',0.9,0.0)
M_CAT_EYE=mat_solid('cat_eye','#ffcf5a',0.3,0.0,emit='#ffc23a',es=1.2)
M_FISH=mat_solid('fish_red','#d9534a',0.7,0.0)
M_LIFE_WHITE=mat_solid('life_white','#f2ece0',0.7,0.0)
M_LABEL1=mat_solid('label_red','#7a322a',0.58,0.0)
M_LABEL2=mat_solid('label_cream','#e8dfca',0.62,0.0)
M_LABEL_TEAL=mat_solid('label_teal','#224c4b',0.55,0.0)
M_LABEL_OCHRE=mat_solid('label_ochre','#a17d43',0.52,0.08)
M_LABEL_DARK=mat_solid('label_dark','#262e31',0.55,0.0)
M_LABEL_WINE=mat_solid('label_wine','#5e2a2c',0.58,0.0)
M_LABEL_CREAM=M_LABEL2

# ---------------- mesh helpers ----------------
CUR=[]
def add_mesh(name,verts,faces,mat,uvs=None,smooth=False,density=1.0,uv_axis='cube',bev=0.0,grain_x=False):
    me=bpy.data.meshes.new(name); me.from_pydata(verts,[],faces); me.update()
    uvl=me.uv_layers.new(name='UVMap')
    if uvs is not None:
        for poly in me.polygons:
            for li in poly.loop_indices:
                uvl.data[li].uv=uvs[me.loops[li].vertex_index]
    else:
        for poly in me.polygons:
            n=poly.normal; ax=max(range(3),key=lambda i:abs(n[i]))
            for li in poly.loop_indices:
                v=me.vertices[me.loops[li].vertex_index].co
                if grain_x:
                    # grain texture V flows along mesh X (planks/slabs run along X)
                    if ax==0: uv=(v.y*density,v.z*density)
                    elif ax==1: uv=(v.z*density,v.x*density)
                    else: uv=(v.y*density,v.x*density)
                else:
                    if ax==0: uv=(v.y*density,v.z*density)
                    elif ax==1: uv=(v.x*density,v.z*density)
                    else: uv=(v.x*density,v.y*density)
                uvl.data[li].uv=uv
    o=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(o)
    o.data.materials.append(mat)
    if smooth:
        for p in me.polygons:p.use_smooth=True
    if bev>0:
        b=o.modifiers.new('Bevel','BEVEL'); b.width=bev; b.segments=2; b.limit_method='ANGLE'; b.angle_limit=radians(35)
    CUR.append(o); return o

def xf(verts,loc=(0,0,0),rot=(0,0,0)):
    e=Euler(rot,'XYZ'); out=[]
    for v in verts:
        p=Vector(v); p.rotate(e); p+=Vector(loc); out.append((p.x,p.y,p.z))
    return out

def box(name,loc,size,mat,rot=(0,0,0),bev=0.008,density=1.0,grain_x=False):
    sx,sy,sz=size; x,y,z=[s*.5 for s in size]
    v=[(-x,-y,-z),(x,-y,-z),(x,y,-z),(-x,y,-z),(-x,-y,z),(x,-y,z),(x,y,z),(-x,y,z)]
    f=[(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]
    return add_mesh(name,xf(v,loc,rot),f,mat,density=density,bev=bev,grain_x=grain_x)

def lathe(name,profile,loc=(0,0,0),mat=M_COPPER,seg=24,u_rep=2.0,v_den=1.0,smooth=True,rot=(0,0,0),sx=1.0,sy=1.0):
    # profile: list of (r,z) bottom->top
    verts=[];uvs=[];faces=[];rings=[]
    lens=[0.0]
    for i in range(1,len(profile)):
        r0,z0=profile[i-1];r1,z1=profile[i]
        lens.append(lens[-1]+math.hypot(r1-r0,z1-z0))
    for i,(r,z) in enumerate(profile):
        if r<=1e-6:
            rings.append((len(verts),1)); verts.append((0,0,z)); uvs.append((0.5*u_rep,lens[i]*v_den))
        else:
            start=len(verts); rings.append((start,seg))
            for k in range(seg):
                a=2*pi*k/seg; verts.append((r*cos(a)*sx,r*sin(a)*sy,z)); uvs.append(((k/seg)*u_rep,lens[i]*v_den))
    for i in range(len(profile)-1):
        a,na=rings[i]; b,nb=rings[i+1]
        if na==1 and nb==seg:
            for k in range(seg):
                k2=(k+1)%seg; faces.append((a,b+k,b+k2))
        elif na==seg and nb==1:
            for k in range(seg):
                k2=(k+1)%seg; faces.append((a+k,b,a+k2))
        elif na==seg and nb==seg:
            for k in range(seg):
                k2=(k+1)%seg; faces.append((a+k,b+k,b+k2,a+k2))
    verts=xf(verts,loc,rot)
    return add_mesh(name,verts,faces,mat,uvs=uvs,smooth=smooth)

def sphere(name,loc,size,mat,seg=14,rings=10,rot=(0,0,0)):
    prof=[]
    n=rings
    for i in range(n+1):
        a=-pi/2+pi*i/n; prof.append((max(0.0,cos(a))*0.5,sin(a)*0.5))
    sx,sy,sz=size
    return lathe(name,prof,loc=loc,mat=mat,seg=seg,u_rep=2.0,v_den=1.0,rot=rot,sx=sx,sy=sy) if False else _scaled_sphere(name,loc,size,mat,seg,rings,rot)
def _scaled_sphere(name,loc,size,mat,seg=14,rings=10,rot=(0,0,0)):
    prof=[]
    for i in range(rings+1):
        a=-pi/2+pi*i/rings; prof.append((max(0.00001,cos(a))*0.5,sin(a)*0.5))
    # lathe scales x/y; we need z scale: build then modify verts
    o=lathe(name,prof,loc=(0,0,0),mat=mat,seg=seg,u_rep=2.0,v_den=1.0,rot=(0,0,0),sx=size[0],sy=size[1])
    for v in o.data.vertices: v.co.z*=size[2]; v.co.rotate(Euler(rot)); v.co+=Vector(loc)
    return o

def tube(name,pts,radius,mat,sides=10,u_rep=1.5,v_den=1.5,smooth=True,caps=True):
    pts=[Vector(p) for p in pts]
    verts=[];uvs=[];faces=[]
    prev_n=None; dist=0.0; lend=[0.0]
    for i in range(1,len(pts)):lend.append(lend[-1]+(pts[i]-pts[i-1]).length)
    for i,p in enumerate(pts):
        if i==0: tang=(pts[1]-pts[0]).normalized()
        elif i==len(pts)-1: tang=(pts[-1]-pts[-2]).normalized()
        else: tang=((pts[i]-pts[i-1]).normalized()+(pts[i+1]-pts[i]).normalized()).normalized()
        up=Vector((0,0,1))
        if abs(tang.dot(up))>0.95: up=Vector((0,1,0))
        nrm=tang.cross(up).normalized(); bn=tang.cross(nrm).normalized()
        if prev_n is not None:
            # re-orthogonalize
            nrm=(prev_n - tang*prev_n.dot(tang)).normalized(); bn=tang.cross(nrm).normalized()
        prev_n=nrm
        for k in range(sides):
            a=2*pi*k/sides
            v=p+nrm*cos(a)*radius+bn*sin(a)*radius
            verts.append((v.x,v.y,v.z)); uvs.append(((k/sides)*u_rep,lend[i]*v_den))
    r=len(pts); 
    for i in range(r-1):
        for k in range(sides):
            k2=(k+1)%sides; a=i*sides+k; b=i*sides+k2; c=(i+1)*sides+k2; d=(i+1)*sides+k
            faces.append((a,b,c,d))
    if caps:
        faces.append(tuple(range(sides-1,-1,-1)))
        faces.append(tuple(range((r-1)*sides,r*sides)))
    return add_mesh(name,verts,faces,mat,uvs=uvs,smooth=smooth)

def torus(name,loc,R,r,mat,axis='Z',seg=24,ring=8,u_rep=3.0,v_rep=1.0):
    verts=[];uvs=[];faces=[]
    for i in range(seg):
        a=2*pi*i/seg
        for j in range(ring):
            b=2*pi*j/ring; rr=R+r*cos(b); zz=r*sin(b)
            if axis=='Z': p=(rr*cos(a),rr*sin(a),zz)
            elif axis=='Y': p=(rr*cos(a),zz,rr*sin(a))
            else: p=(zz,rr*cos(a),rr*sin(a))
            verts.append((p[0]+loc[0],p[1]+loc[1],p[2]+loc[2])); uvs.append(((i/seg)*u_rep,(j/ring)*v_rep))
    for i in range(seg):
        i2=(i+1)%seg
        for j in range(ring):
            j2=(j+1)%ring; faces.append((i*ring+j,i2*ring+j,i2*ring+j2,i*ring+j2))
    return add_mesh(name,verts,faces,mat,uvs=uvs,smooth=True)

def leaf(name,base,az,length,width,curl,mat,twist=0.0):
    # curved tapered leaf blade
    segs=4; verts=[];uvs=[];faces=[]
    b=Vector(base)
    for i in range(segs+1):
        t=i/segs; w=width*0.5*sin(pi*min(1.0,t*0.95+0.08))*(1.0-0.15*t)
        rr=length*(t-0.18*t*t); z=curl*t*t
        # local frame along az; droop
        dirv=Vector((cos(az),sin(az),0)); side=Vector((-sin(az),cos(az),0))
        cen=b+dirv*rr+Vector((0,0,z))
        left=cen-side*w+Vector((0,0,0.015*sin(t*pi)))
        right=cen+side*w+Vector((0,0,0.015*sin(t*pi)))
        mid=cen+Vector((0,0,0.015*sin(t*pi)))
        verts+=[(left.x,left.y,left.z),(mid.x,mid.y,mid.z),(right.x,right.y,right.z)]
        uvs+=[(0,t*1.5),(0.5,t*1.5),(1,t*1.5)]
    for i in range(segs):
        for k in range(2):
            a=i*3+k; b2=a+1; c2=(i+1)*3+k; d=(i+1)*3+k+1
            faces.append((a,b2,d,c2))
    return add_mesh(name,verts,faces,mat,uvs=uvs,smooth=True)

def bolt(name,loc,r=0.035,mat=M_STEEL,axis='Z'):
    if axis=='Z':
        return lathe(name,[(0,0),(r,0),(r,0.02),(0.6*r,0.035),(0,0.04)],loc=loc,mat=mat,seg=8,u_rep=1,v_den=2)
    elif axis=='Y':
        return lathe(name,[(0,0),(r,0),(r,0.02),(0.6*r,0.035),(0,0.04)],loc=loc,mat=mat,seg=8,u_rep=1,v_den=2,rot=(radians(90),0,0))
    else:
        return lathe(name,[(0,0),(r,0),(r,0.02),(0.6*r,0.035),(0,0.04)],loc=loc,mat=mat,seg=8,u_rep=1,v_den=2,rot=(0,radians(90),0))

# ---------------- scene/render setup ----------------
def setup_stage():
    world=bpy.data.worlds.new('W'); sc.world=world; world.use_nodes=True
    bg=world.node_tree.nodes['Background']; bg.inputs[0].default_value=(0.62,0.68,0.74,1); bg.inputs[1].default_value=0.9
    bpy.ops.object.light_add(type='SUN'); sun=bpy.context.object; sun.name='ThumbSun'; sun.data.energy=3.6; sun.rotation_euler=(radians(52),radians(8),radians(-32))
    bpy.ops.object.light_add(type='AREA',location=(-3,-4,3)); fill=bpy.context.object; fill.name='ThumbFill'; fill.data.energy=220; fill.data.size=4; fill.rotation_euler=(radians(70),0,radians(-140))
    cam_data=bpy.data.cameras.new('ThumbCam'); cam=bpy.data.objects.new('ThumbCam',cam_data); bpy.context.collection.objects.link(cam); cam_data.lens=50; sc.camera=cam
    bpy.ops.mesh.primitive_plane_add(size=40,location=(0,0,-0.01)); gp=bpy.context.object; gp.name='ThumbGround'
    gm=mat_solid('thumb_ground','#c9c3b5',0.92); gp.data.materials.append(gm)
    sc.render.engine='BLENDER_EEVEE'; sc.render.resolution_x=512; sc.render.resolution_y=512; sc.render.image_settings.file_format='PNG'
    try: sc.eevee.taa_render_samples=24
    except Exception: pass
    return cam,gp
CAM,GROUND=setup_stage()
STATS={}
def finish(name):
    global CUR
    if not CUR: return
    bpy.ops.object.select_all(action='DESELECT')
    for o in CUR:
        if o.modifiers:
            bpy.context.view_layer.objects.active=o; o.select_set(True)
            for md in list(o.modifiers):
                try: bpy.ops.object.modifier_apply(modifier=md.name)
                except Exception as e: print('mod fail',name,o.name,e)
            o.select_set(False)
    bpy.ops.object.select_all(action='DESELECT')
    for o in CUR:o.select_set(True)
    bpy.context.view_layer.objects.active=CUR[0]
    if len(CUR)>1: bpy.ops.object.join()
    obj=bpy.context.view_layer.objects.active; obj.name=name; obj.data.name=name
    # stats
    pts=[obj.matrix_world @ v.co for v in obj.data.vertices]
    mn=Vector((min(p.x for p in pts),min(p.y for p in pts),min(p.z for p in pts)))
    mx=Vector((max(p.x for p in pts),max(p.y for p in pts),max(p.z for p in pts)))
    tris=sum(max(1,len(p.vertices)-2) for p in obj.data.polygons)
    STATS[name]={'verts':len(obj.data.vertices),'tris':tris,'bbox':[[round(v,3) for v in mn],[round(v,3) for v in mx]],'materials':[m.name for m in obj.data.materials if m], 'file':'components/'+name+'.glb'}
    # export
    bpy.ops.object.select_all(action='DESELECT'); obj.select_set(True); bpy.context.view_layer.objects.active=obj
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT,name+'.glb'),export_format='GLB',use_selection=True,export_apply=True,export_yup=True)
    # thumbnail
    for o in bpy.data.objects:
        if o.type=='MESH': o.hide_render=(o!=obj and o!=GROUND)
    c=(mn+mx)*.5; size=max(mx.x-mn.x,mx.y-mn.y,mx.z-mn.z)
    dist=max(size*1.75,0.9)
    ang=radians(-35)
    cam_loc=Vector((c.x+dist*sin(ang),c.y-dist*cos(ang),c.z+size*0.55+0.18))
    CAM.location=cam_loc; CAM.rotation_euler=(c-CAM.location).to_track_quat('-Z','Y').to_euler()
    GROUND.location.z=mn.z-0.005
    sc.render.filepath=os.path.join(THUMB,name+'.png')
    bpy.ops.render.render(write_still=True)
    # cleanup mesh object
    me=obj.data; bpy.data.objects.remove(obj,do_unlink=True); bpy.data.meshes.remove(me)
    CUR=[]
    print('BUILT',name,STATS[name]['tris'],'tris')



def tapered_post(name,bottom_xy,top_xy,z0,z1,w0,d0,w1,d1,mat,bevel=0.012,grain_x=False):
    bx,by=bottom_xy; tx,ty=top_xy
    def rect(cx,cy,z,w,d): return [(cx-w/2,cy-d/2,z),(cx+w/2,cy-d/2,z),(cx+w/2,cy+d/2,z),(cx-w/2,cy+d/2,z)]
    v=rect(bx,by,z0,w0,d0)+rect(tx,ty,z1,w1,d1)
    f=[(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]
    return add_mesh(name,v,f,mat,density=1.0,bev=bevel,grain_x=grain_x)

def broad_leaf(name,base,az,length,width,lift,droop,mat,segs=6):
    # smooth ovate stylized leaf, rounded tip, soft central fold
    b=Vector(base); dv=Vector((cos(az),sin(az),0)); sv=Vector((-sin(az),cos(az),0))
    verts=[];uvs=[];faces=[]
    for i in range(segs+1):
        t=i/segs
        w=width*0.5*(sin(pi*min(1.0,t*0.94+0.045))**0.72)
        r=length*t
        z=lift*t - droop*t*t
        cen=b+dv*r+Vector((0,0,z))
        fold=0.02*sin(pi*t)
        for col,frac in enumerate((-1.0,0.0,1.0)):
            p=cen+sv*w*frac+Vector((0,0,fold*(1-abs(frac))))
            verts.append((p.x,p.y,p.z)); uvs.append((0.5+0.5*frac,t*1.4))
    for i in range(segs):
        for k in range(2):
            a=i*3+k; b2=a+1; c2=(i+1)*3+k; d=(i+1)*3+k+1
            faces.append((a,b2,d,c2))
    return add_mesh(name,verts,faces,mat,uvs=uvs,smooth=True)

def plant_cluster(prefix,cx,cy,zbase,rng,n=6,scale=1.0,mat=M_LEAF):
    # sculptural broad-leaf rosette
    for k in range(n):
        a=k*2*pi/n+rng.uniform(-0.18,0.18)
        broad_leaf(prefix+'_l',(cx+rng.uniform(-.03,.03),cy+rng.uniform(-.03,.03),zbase),a,
                   rng.uniform(.30,.42)*scale,rng.uniform(.20,.27)*scale,rng.uniform(.14,.26)*scale,rng.uniform(.12,.24)*scale,
                   mat if k%2==0 else mat_tex('leaf_dark','leaf_dark',0.0,0.5))
    for k in range(2):
        a=rng.uniform(0,2*pi)
        broad_leaf(prefix+'_u',(cx,cy,zbase+0.02),a,0.30*scale,0.20*scale,0.20*scale,0.06*scale,mat_tex('leaf_light','leaf_light',0.0,0.4))

def round_stool(prefix,ox,oy,seat_h,leg_mat=M_WALNUT,pad=True):
    # modern round stool: tapered solid timber legs with brass ferrules, thin brass foot ring with flat bar brackets,
    # molded round timber apron and a clean domed green leather cushion
    for k in range(4):
        a=pi/4+k*pi/2
        bx=ox+cos(a)*0.205; by=oy+sin(a)*0.205
        tx=ox+cos(a)*0.145; ty=oy+sin(a)*0.145
        tapered_post(prefix+'_leg',(bx,by),(tx,ty),0.040,seat_h-0.060,.038,.038,.050,.050,leg_mat,bevel=0.012)
        box(prefix+'_ferrule',(bx,by,.028),(.044,.044,.042),M_BRASS,bev=0.010)
        # flat bar bracket from leg to foot ring
        box(prefix+'_br',(ox+cos(a)*.176,oy+sin(a)*.176,.262),(.090,.016,.022),M_BRASS,bev=0.005,rot=(0,0,a))
    torus(prefix+'_ring',(ox,oy,.265),.195,.016,M_BRASS,axis='Z',seg=32,ring=8)
    lathe(prefix+'_apron',[(0,seat_h-.10),(.17,seat_h-.10),(.225,seat_h-.078),(.235,seat_h-.045),(.225,seat_h-.02),(0,seat_h-.015)],loc=(ox,oy,0),mat=leg_mat,seg=32,u_rep=2,v_den=1.5)
    lathe(prefix+'_rim',[(0,seat_h-.025),(.215,seat_h-.025),(.230,seat_h-.008),(.222,seat_h+.010),(.195,seat_h+.014),(0,seat_h+.016)],loc=(ox,oy,0),mat=leg_mat,seg=32,u_rep=2,v_den=1.5)
    if pad:
        lathe(prefix+'_pad',[(0,seat_h+.012),(.190,seat_h+.012),(.206,seat_h+.032),(.192,seat_h+.064),(.12,seat_h+.084),(0,seat_h+.089)],loc=(ox,oy,0),mat=M_LEATHER,seg=30,u_rep=2,v_den=1.5)


LABEL_DIR=os.path.join(ROOT,'assets/art/tavern_brands/labels')
LABEL_MATS={}
def label_tex_material(label_id):
    if label_id in LABEL_MATS: return LABEL_MATS[label_id]
    path=os.path.join(LABEL_DIR,label_id+'.png')
    m=bpy.data.materials.new('brand_label_'+label_id); m.use_nodes=True
    nt=m.node_tree; links=nt.links; bsdf=nt.nodes['Principled BSDF']
    img=nt.nodes.new('ShaderNodeTexImage')
    img.image=bpy.data.images.load(path)
    img.image.colorspace_settings.name='sRGB'
    links.new(img.outputs['Color'],bsdf.inputs['Base Color'])
    bsdf.inputs['Roughness'].default_value=0.58
    bsdf.inputs['Metallic'].default_value=0.0
    bsdf.inputs['Coat Weight'].default_value=0.12
    m.use_backface_culling=False
    LABEL_MATS[label_id]=m
    return m

def label_patch(name,cx,cy,z,r,h,arc_deg,mat,r_off=0.0018,n=10):
    a0=-pi/2-radians(arc_deg)/2; a1=-pi/2+radians(arc_deg)/2
    verts=[];uvs=[];faces=[]
    for zi,zz in enumerate((z,z+h)):
        for k in range(n+1):
            a=a0+(a1-a0)*k/n
            verts.append((cx+cos(a)*(r+r_off),cy+sin(a)*(r+r_off),zz)); uvs.append((k/n,zi))
    for k in range(n):
        faces.append((k,k+1,n+1+k+1,n+1+k))
    return add_mesh(name,verts,faces,mat,uvs=uvs,smooth=True)

def label_plane(name,cx,cy,cz,w,h,mat):
    verts=[(cx-w/2,cy,cz-h/2),(cx+w/2,cy,cz-h/2),(cx+w/2,cy,cz+h/2),(cx-w/2,cy,cz+h/2)]
    uvs=[(0,0),(1,0),(1,1),(0,1)]
    return add_mesh(name,verts,[(0,1,2,3)],mat,uvs=uvs,smooth=False)

# label geometry aspects MUST match tools/gen_tavern_label_art.py GEOM
LABEL_GEOM={
 'wine':dict(h=.105,r=.042,arc=116),
 'beer':dict(h=.085,r=.039,arc=112),
 'flask':dict(h=.068,r=.058,arc=88),
 'clear':dict(h=.095,r=.044,arc=106),
 'slim':dict(h=.070,r=.030,arc=134),
 'round':dict(h=.075,r=.046,arc=108),
 'spirit':dict(w=.060,h=.086),
}

def make_bottle(kind,x,y,z0,scale=1.0,glass=None,label=None,accent=None,brand=None,product=None,liquid=None):
    # refined bottle: slightly transparent glass + inner liquid + printed brand label (UV 0..1), foil/cork closure
    g=glass or M_BOTTLE_G
    lmat=label_tex_material(brand+'_'+product) if (brand and product) else None
    lb=label or M_LABEL_CREAM; ac=accent or M_LABEL_TEAL
    lg=LABEL_GEOM[kind]
    def S(v): return [(r*scale,z*scale+z0) for r,z in v]
    def LIQ():
        if liquid is not None: return liquid
        if kind=='wine': return M_LIQ_RED if g in (M_BOTTLE_G,M_BOTTLE_R,M_BOTTLE_D) else M_LIQ_PALE
        if kind=='beer': return M_LIQ_GOLD
        if kind=='flask': return M_LIQ_CLEAR if g==M_BOTTLE_G else (M_LIQ_PALE if g==M_BOTTLE_T else M_LIQ_GOLD)
        if kind=='clear': return M_LIQ_PALE
        if kind=='slim': return M_LIQ_AMBER if g==M_BOTTLE_B else M_LIQ_RED
        if kind=='round': return M_LIQ_AMBER if g==M_BOTTLE_B else (M_LIQ_GOLD if g==M_BOTTLE_T else M_LIQ_CLEAR)
        if kind=='spirit': return M_LIQ_DARK if g==M_BOTTLE_D else M_LIQ_AMBER
        return M_LIQ_AMBER
    lq=LIQ()
    if kind=='wine':
        prof=[(0,0),(.032,0),(.038,.008),(.042,.020),(.042,.160),(.041,.182),(.033,.205),(.021,.226),(.014,.246),(.014,.305),(.017,.310),(.018,.320),(.014,.326),(0,.328)]
        lathe('wineBody',S(prof),loc=(x,y,0),mat=g,seg=22,u_rep=2,v_den=1.5)
        lathe('wineLiquid',S([(0,.013),(.034,.013),(.037,.026),(.037,.165),(.035,.184),(.025,.203),(0,.207)]),loc=(x,y,0),mat=lq,seg=18,u_rep=1.5,v_den=1.5)
        if lmat: label_patch('wineLabel',x,y,z0+.055*scale,lg['r']*scale,lg['h']*scale,lg['arc'],lmat)
        else:
            label_patch('wineLabel',x,y,z0+.055*scale,.042*scale,.105*scale,116,lb)
            label_patch('wineLabelBand',x,y,z0+.125*scale,.042*scale,.012*scale,112,ac)
        lathe('wineFoil',S([(0,.272),(.0155,.272),(.0155,.324),(0,.324)]),loc=(x,y,0),mat=M_BRASS,seg=16,u_rep=1,v_den=2)
        lathe('wineCork',S([(0,.324),(.011,.324),(.011,.344),(0,.346)]),loc=(x,y,0),mat=M_OAK,seg=14,u_rep=1,v_den=1)
    elif kind=='beer':
        prof=[(0,0),(.030,0),(.036,.008),(.039,.020),(.039,.150),(.037,.172),(.030,.188),(.019,.204),(.013,.220),(.013,.278),(.016,.283),(.017,.292),(.013,.297),(0,.298)]
        lathe('beerBody',S(prof),loc=(x,y,0),mat=g,seg=20,u_rep=2,v_den=1.5)
        lathe('beerLiquid',S([(0,.013),(.031,.013),(.034,.026),(.034,.146),(.032,.166),(.024,.184),(.016,.198),(0,.200)]),loc=(x,y,0),mat=lq,seg=18,u_rep=1.5,v_den=1.5)
        if lmat: label_patch('beerLabel',x,y,z0+.048*scale,lg['r']*scale,lg['h']*scale,lg['arc'],lmat)
        else:
            label_patch('beerLabel',x,y,z0+.048*scale,.039*scale,.085*scale,112,lb)
            label_patch('beerLabelBand',x,y,z0+.122*scale,.039*scale,.010*scale,106,ac)
        lathe('beerCap',S([(0,.292),(.016,.292),(.016,.307),(0,.309)]),loc=(x,y,0),mat=M_BRASS,seg=16,u_rep=1,v_den=2)
    elif kind=='flask':
        prof=[(0,0),(.046,0),(.053,.010),(.058,.030),(.058,.088),(.051,.106),(.034,.122),(.022,.138),(.018,.152),(.018,.186),(.021,.190),(.021,.200),(.017,.204),(0,.206)]
        lathe('flaskBody',S(prof),loc=(x,y,0),mat=g,seg=24,u_rep=2,v_den=1.5)
        lathe('flaskLiquid',S([(0,.012),(.045,.012),(.052,.024),(.054,.040),(.054,.086),(.047,.103),(.031,.119),(.018,.133),(0,.136)]),loc=(x,y,0),mat=lq,seg=20,u_rep=1.5,v_den=1.5)
        if lmat: label_patch('flaskLabel',x,y,z0+.032*scale,lg['r']*scale,lg['h']*scale,lg['arc'],lmat)
        else:
            label_patch('flaskLabel',x,y,z0+.032*scale,.058*scale,.068*scale,88,lb)
            label_patch('flaskLabelBand',x,y,z0+.088*scale,.058*scale,.009*scale,84,ac)
        lathe('flaskCork',S([(0,.202),(.017,.202),(.017,.222),(.014,.226),(0,.228)]),loc=(x,y,0),mat=M_OAK,seg=14,u_rep=1,v_den=1)
        lathe('flaskNeck',S([(0,.158),(.019,.158),(.019,.176),(0,.176)]),loc=(x,y,0),mat=M_BRASS,seg=14,u_rep=1,v_den=2)
    elif kind=='clear':
        prof=[(0,0),(.034,0),(.040,.008),(.044,.020),(.044,.148),(.042,.170),(.032,.194),(.020,.216),(.014,.238),(.014,.288),(.018,.294),(.018,.304),(.014,.310),(0,.312)]
        lathe('clearBody',S(prof),loc=(x,y,0),mat=g,seg=22,u_rep=2,v_den=1.5)
        lathe('clearLiquid',S([(0,.012),(.035,.012),(.038,.026),(.039,.146),(.037,.166),(.029,.188),(.017,.208),(0,.212)]),loc=(x,y,0),mat=lq,seg=18,u_rep=1.5,v_den=1.5)
        if lmat: label_patch('clearLabel',x,y,z0+.047*scale,lg['r']*scale,lg['h']*scale,lg['arc'],lmat)
        else:
            label_patch('clearLabel',x,y,z0+.047*scale,.044*scale,.095*scale,106,lb)
            label_patch('clearLabelEdge',x,y,z0+.132*scale,.044*scale,.010*scale,100,ac)
        lathe('clearCap',S([(0,.308),(.019,.308),(.019,.326),(0,.328)]),loc=(x,y,0),mat=M_BRASS,seg=14,u_rep=1,v_den=2)
    elif kind=='slim':
        prof=[(0,0),(.024,0),(.028,.008),(.030,.020),(.030,.140),(.028,.160),(.021,.178),(.013,.196),(.013,.240),(.016,.245),(.016,.254),(0,.256)]
        lathe('slimBody',S(prof),loc=(x,y,0),mat=g,seg=20,u_rep=2,v_den=1.5)
        lathe('slimLiquid',S([(0,.010),(.023,.010),(.026,.022),(.026,.140),(.024,.158),(.017,.176),(0,.182)]),loc=(x,y,0),mat=lq,seg=18,u_rep=1.5,v_den=1.5)
        if lmat: label_patch('slimLabel',x,y,z0+.038*scale,lg['r']*scale,lg['h']*scale,lg['arc'],lmat)
        else:
            label_patch('slimLabel',x,y,z0+.038*scale,.030*scale,.070*scale,134,lb)
            label_patch('slimLabelBand',x,y,z0+.096*scale,.030*scale,.008*scale,126,ac)
        lathe('slimFoil',S([(0,.202),(.0145,.202),(.0145,.248),(0,.248)]),loc=(x,y,0),mat=M_BRASS,seg=14,u_rep=1,v_den=2)
        lathe('slimCork',S([(0,.250),(.010,.250),(.010,.266),(0,.268)]),loc=(x,y,0),mat=M_OAK,seg=12,u_rep=1,v_den=1)
    elif kind=='spirit':
        bw=.088*scale; bd=.078*scale; bh=.160*scale
        box('spiritBody',(x,y,z0+bh*.5),(bw,bd,bh),g,bev=0.018*scale)
        # inner liquid block (slightly smaller, lower portion)
        box('spiritLiquid',(x,y,z0+bh*.34),(bw-.012*scale,bd-.012*scale,bh*.66),lq,bev=0.014*scale)
        lathe('spiritNeck',S([(0,.160),(.036,.160),(.036,.172),(.026,.184),(.018,.196),(.018,.225),(.022,.230),(.022,.238),(0,.239)]),loc=(x,y,0),mat=g,seg=18,u_rep=1,v_den=2)
        if lmat:
            label_plane('spiritLabel',x,y-bd*.5-.0025,z0+bh*.56,lg['w']*scale,lg['h']*scale,lmat)
        else:
            box('spiritLabel',(x,y-bd*.5-.003,z0+bh*.52),(bw*.66,.006,bh*.52),lb,bev=0.004*scale)
            box('spiritStripe',(x,y-bd*.5-.007,z0+bh*.72),(bw*.66,.005,bh*.09),ac,bev=0.003)
        lathe('spiritCap',S([(0,.236),(.020,.236),(.020,.256),(0,.258)]),loc=(x,y,0),mat=M_OAK,seg=14,u_rep=1,v_den=2)
    elif kind=='round':
        prof=[(0,0),(.042,0),(.045,.008),(.046,.022),(.046,.126),(.040,.148),(.026,.168),(.018,.186),(.018,.226),(.022,.230),(.022,.240),(0,.242)]
        lathe('roundBody',S(prof),loc=(x,y,0),mat=g,seg=22,u_rep=2,v_den=1.5)
        lathe('roundLiquid',S([(0,.012),(.040,.012),(.043,.026),(.043,.124),(.037,.145),(.025,.164),(0,.169)]),loc=(x,y,0),mat=lq,seg=20,u_rep=1.5,v_den=1.5)
        if lmat: label_patch('roundLabel',x,y,z0+.038*scale,lg['r']*scale,lg['h']*scale,lg['arc'],lmat)
        else:
            label_patch('roundLabel',x,y,z0+.038*scale,.046*scale,.075*scale,108,lb)
            label_patch('roundLabelBand',x,y,z0+.102*scale,.046*scale,.009*scale,100,ac)
        lathe('roundCap',S([(0,.238),(.021,.238),(.021,.258),(0,.260)]),loc=(x,y,0),mat=M_BRASS,seg=14,u_rep=1,v_den=2)

def coupe_glass(prefix,x,y,z0,r=0.055):
    lathe(prefix+'_stem',[(0,0),(r*.55,0),(r*.6,.006),(r*.18,.016),(r*.12,.03),(r*.12,.105),(r*.2,.118),(0,.118)],loc=(x,y,z0),mat=M_GLASS,seg=16,u_rep=1,v_den=1)
    lathe(prefix+'_bowl',[(0,.112),(r*.32,.112),(r*.75,.126),(r,.165),(r,.195),(r*.92,.195),(r*.72,.132),(r*.30,.120),(0,.120)],loc=(x,y,z0),mat=M_GLASS,seg=20,u_rep=1,v_den=1)

def build_bar_counter():
    # modern bar: fluted deep-teal bays divided by walnut pilasters with slim vertical brass inlay,
    # clean stepped walnut crown, thick rounded walnut top with linear brass edge strip,
    # brass foot rail on flat bar brackets, inset steel ice well
    L=6.5; D=.80; H=1.07
    box('plinth',(0,0.01,0.06),(L-.14,D-.08,.12),M_IRON,bev=0.012)
    box('carcass',(0,0,0.55),(L-.02,D-.04,.92),M_WALNUT,bev=0.018)
    n_bays=5; bay_w=(L-.34)/n_bays
    for b in range(n_bays):
        bcx=-L/2+.17+(b+.5)*bay_w
        for j in range(4):
            fx=bcx+(j-1.5)*(bay_w*.215)
            box('flute',(fx,-D/2-.020,0.52),(bay_w*.170,.055,.66),M_TEAL,bev=0.020)
    for b in range(n_bays+1):
        px=-L/2+.17+b*bay_w
        if b==0 or b==n_bays:
            ex=px-(0.07 if b==0 else -0.07)
            box('endPost',(ex,-D/2-.015,0.52),(.14,.10,.84),M_WALNUT,bev=0.026)
            box('endInlay',(ex,-D/2-.066,0.52),(.016,.012,.62),M_BRASS,bev=0.004)
        else:
            box('pilaster',(px,-D/2-.030,0.52),(.085,.09,.80),M_WALNUT,bev=0.018)
            box('pilInlay',(px,-D/2-.078,0.52),(.014,.012,.60),M_BRASS,bev=0.004)
    for sx in (-1,1):
        box('endPanel',(sx*(L/2+.014),0,0.52),(.045,D,.82),M_TEAL,bev=0.014)
        box('endFrameTop',(sx*(L/2+.022),0,0.915),(.03,D+.02,.045),M_WALNUT,bev=0.010)
        box('endFrameBot',(sx*(L/2+.022),0,0.14),(.03,D+.02,.045),M_WALNUT,bev=0.010)
    box('crownWalnut',(0,0,H-.165),(L+.04,D+.06,.075),M_WALNUT,bev=0.022)
    box('crownBead',(0,0,H-.215),(L+.02,D+.04,.032),M_WALNUT,bev=0.012)
    box('brassInlay',(0,-D/2-.030,H-.17),(L-.04,.012,.022),M_BRASS,bev=0.004)
    box('top',(0,0,H-.050),(L+.18,D+.20,.10),M_WALNUT,bev=0.036,grain_x=True)
    box('brassEdge',(0,-D/2-.088,H-.112),(L+.12,.016,.020),M_BRASS,bev=0.005)
    # brass foot rail with clean flat bar brackets
    tube('footrail',[(-L/2+.34,-D/2-.23,.25),(L/2-.34,-D/2-.23,.25)],0.026,M_BRASS,sides=12,u_rep=2,v_den=2)
    for i in range(5):
        x=-L/2+.55+i*(L-1.1)/4
        box('railPlate',(x,-D/2-.012,.29),(.045,.022,.11),M_BRASS,bev=0.006)
        box('railArm',(x,-D/2-.125,.275),(.032,.20,.028),M_BRASS,bev=0.007)
        box('railCradle',(x,-D/2-.23,.235),(.040,.046,.040),M_BRASS,bev=0.008)
    # inset steel ice well with slim brass border at right
    box('iceWell',(L/2-.80,-.02,H-.002),(.84,.44,.030),M_BRASS,bev=0.012)
    box('iceWellSteel',(L/2-.80,-.02,H+.006),(.78,.38,.022),M_STEEL,bev=0.010)
    box('iceWellInner',(L/2-.80,-.02,H+.015),(.66,.28,.012),M_IRON,bev=0.008)
    box('iceGlass',(L/2-.94,-.04,H+.023),(.085,.115,.01),M_GLASS,bev=0.003)
    box('iceGlass2',(L/2-.74,.0,H+.023),(.085,.115,.01),M_GLASS,bev=0.003)
    # brass hanging rail + glasses at left
    tube('glassRail',[(-L/2+.52,-.08,H+.055),(-L/2+1.40,-.08,H+.055)],0.011,M_BRASS,sides=6)
    for k in range(4):
        gx=-L/2+.66+k*.23
        lathe('glassStem',[(0,0),(0.028,0),(0.032,0.015),(0.012,0.05),(0.012,0.11),(0.032,0.15),(0,0.16)],loc=(gx,-.08,H+.06),mat=M_GLASS,seg=10,u_rep=1,v_den=1)
    box('backShelf',(0,D/2-.10,.42),(L-.4,.055,.045),M_WALNUT,bev=0.012,grain_x=True)
    for i in range(5):
        lathe('tumbler',[(0,0),(.052,0),(.062,.02),(.064,.14),(0,.14)],loc=(-L/2+.9+i*1.1,D/2-.10,.45),mat=M_GLASS,seg=12,u_rep=1,v_den=1)
    finish('bar_counter')

def build_beer_tap_row():
    # modern draft rail: walnut base, inset steel drip tray, slim steel taps, oak paddle handles with linear brass inlay
    L=4.6
    box('baseRail',(0,0,0.035),(L,.15,.06),M_WALNUT,bev=0.014,grain_x=True)
    box('dripTray',(0,-.155,.024),(L-.12,.17,.038),M_STEEL,bev=0.012)
    box('dripInset',(0,-.155,.045),(L-.22,.11,.012),M_IRON,bev=0.004)
    for k in range(11):
        x=-L/2+.28+k*(L-.56)/10
        box('slot',(x,-.155,.052),(.12,.010,.008),M_STEEL,bev=0.002)
    for i in range(6):
        x=-L/2+.40+i*(L-.80)/5
        lathe('base',[(0,.06),(.046,.06),(.046,.105),(.030,.12),(0,.122)],loc=(x,-.005,0),mat=M_STEEL,seg=14,u_rep=1,v_den=2)
        lathe('column',[(0,.12),(.028,.12),(.024,.29),(.020,.31),(0,.32)],loc=(x,-.005,0),mat=M_STEEL,seg=12,u_rep=1,v_den=2)
        tube('spout',[(x,-.015,.245),(x,-.085,.250),(x,-.130,.215),(x,-.135,.170)],.022,M_STEEL,sides=8)
        lathe('ferrule',[(0,.31),(.038,.31),(.034,.355),(0,.36)],loc=(x,-.005,0),mat=M_BRASS,seg=12,u_rep=1,v_den=2)
        hmat=M_WALNUT if i in (1,4) else M_OAK
        box('handle',(x,-.050,.475),(.095,.048,.21),hmat,bev=0.026,rot=(radians(-16),0,0))
        box('handleStripe',(x,-.079,.475),(.020,.010,.155),M_BRASS,bev=0.004,rot=(radians(-16),0,0))
        box('handleCap',(x,-.058,.568),(.078,.036,.028),M_BRASS,bev=0.010,rot=(radians(-16),0,0))
    finish('beer_tap_row')

def build_backbar():
    # modern wine/beer display wall: walnut base with flat oak doors + linear brass pulls, walnut outer frame with
    # vertical brass inlays, black steel uprights & shelf brackets, warm backlit panel with steel perimeter,
    # three walnut shelves with linear brass edge inlays and under-shelf LED strips, curated bottles & glassware
    W=4.52;D=.38;H=2.82
    box('plinth',(0,.02,.09),(W-.14,D,.18),M_IRON,bev=0.012)
    box('base',(0,.02,.44),(W,D,.66),M_WALNUT,bev=0.018)
    box('baseTop',(0,-.015,.79),(W+.06,D+.07,.06),M_WALNUT,bev=0.016,grain_x=True)
    box('baseTopBrass',(0,-D/2-.022,.766),(W-.02,.012,.018),M_BRASS,bev=0.004)
    # flat oak door fronts with shadow gaps and linear brass pulls
    n=4; door_w=(W-.30)/n
    for i in range(n):
        cx=-W/2+.15+(i+.5)*door_w
        box('door',(cx,-D/2-.022,.445),(door_w*.88,.028,.50),M_OAK,bev=0.008)
        px=cx+door_w*.30*(1 if i%2==0 else -1)
        box('pull',(px,-D/2-.048,.445),(.016,.022,.24),M_BRASS,bev=0.006)
        box('pullBracketT',(px,-D/2-.040,.555),(.016,.016,.014),M_BRASS,bev=0.004)
        box('pullBracketB',(px,-D/2-.040,.335),(.016,.016,.014),M_BRASS,bev=0.004)
    for i in range(1,n):
        x=-W/2+.15+i*door_w
        box('doorGap',(x,-D/2-.020,.445),(.010,.018,.54),M_IRON,bev=0.002)
    # walnut outer frame panels
    for sx in (-1,1):
        px=sx*(W/2-.060)
        box('sideFrame',(px,.01,1.78),(.12,D,H-0.80),M_WALNUT,bev=0.020)
        box('sideInlay',(px,-D/2-.010,1.78),(.014,.012,H-1.02),M_BRASS,bev=0.004)
    box('topCap',(0,.01,H-.030),(W+.04,D+.08,.062),M_WALNUT,bev=0.018,grain_x=True)
    box('topInlay',(0,-D/2-.030,H-.045),(W-.22,.012,.018),M_BRASS,bev=0.004)
    # warm cream backlit panel with thin black steel frame
    pz0=.82; pz1=2.72; pc=(pz0+pz1)/2; ph=pz1-pz0; pw=W-.30
    box('backPanel',(0,D/2-.030,pc),(pw,.030,ph),M_CREAM,bev=0.004)
    for zz in (pz0+.012,pz1-.012):
        box('panelFrameH',(0,-D/2+.040,zz),(pw+.02,.022,.024),M_IRON,bev=0.006)
    for sx in (-1,1):
        box('panelFrameV',(sx*(pw/2+.010),-D/2+.040,pc),(.024,.022,ph),M_IRON,bev=0.006)
    box('glowTop',(0,D/2-.075,pz1-.065),(pw-.10,.045,.026),M_GLOW,bev=0.005)
    box('glowBot',(0,D/2-.075,pz0+.065),(pw-.10,.045,.026),M_GLOW,bev=0.005)
    # slim black steel vertical uprights at inner sides + shelf brackets
    for sx in (-1,1):
        ux=sx*(W/2-.155)
        box('steelUpright',(ux,-.01,pz0+ph*.5),(.028,.045,ph-.02),M_IRON,bev=0.006)
    shelves=[1.24,1.78,2.32]
    for zi in shelves:
        box('shelf',(0,-.015,zi),(W-.30,D+.02,.05),M_WALNUT,bev=0.010,grain_x=True)
        box('shelfInlay',(0,-D/2-.038,zi),(W-.34,.010,.012),M_BRASS,bev=0.003)
        # under-shelf warm LED bar
        box('shelfLED',(0,D/2-.075,zi-.040),(W-.46,.035,.018),M_GLOW,bev=0.004)
        # flat steel brackets under shelf
        for bx in (-(W/2-.26),-(W/2-.90),0.0,(W/2-.90),(W/2-.26)):
            box('bracket',(bx,-.01,zi-.055),(.030,.28,.024),M_IRON,bev=0.006)
    # ==== curated brand bottle display (16 label designs / 8 fictional brands) ====
    # tuple: kind, x, glass, brand, product(label slug), scale
    rows=[
      [
        ('beer',-1.52,M_BOTTLE_B,'afterglow','amber_ale',1.00),
        ('beer',-1.14,M_BOTTLE_G,'lakeside','morning_mist',1.00),
        ('wine',-0.76,M_BOTTLE_G,'redrock','cabernet',1.00),
        ('clear',-0.38,M_BOTTLE_C,'mistlake','chenin',1.00),
        ('flask',0.00,M_BOTTLE_G,'pineiron','fir_gin',1.00),
        ('spirit',0.38,M_BOTTLE_D,'olddock','aged_rum',1.00),
        ('slim',0.76,M_BOTTLE_B,'milepost','no7_rye',1.00),
        ('round',1.14,M_BOTTLE_B,'beacon','wildflower',1.00),
        ('round',1.50,M_BOTTLE_T,'lakeside','dockside_wheat',0.98),
      ],
      [
        ('round',-1.52,M_BOTTLE_B,'afterglow','sundown_wheat',1.00),
        ('beer',-1.14,M_BOTTLE_G,'lakeside','morning_mist',1.00),
        ('wine',-0.76,M_BOTTLE_R,'redrock','shiraz',1.00),
        ('wine',-0.38,M_BOTTLE_C,'mistlake','sparkling',1.00),
        ('round',0.00,M_BOTTLE_T,'pineiron','pine_smoke',1.00),
        ('round',0.38,M_BOTTLE_B,'olddock','harbor_whisky',1.00),
        ('spirit',0.76,M_BOTTLE_C,'milepost','highway_bourbon',1.00),
        ('flask',1.14,M_BOTTLE_C,'beacon','cider',1.00),
        ('spirit',1.50,M_BOTTLE_D,'olddock','aged_rum',0.98),
      ],
      [
        ('beer',-1.52,M_BOTTLE_B,'afterglow','amber_ale',1.00),
        ('round',-1.14,M_BOTTLE_T,'lakeside','dockside_wheat',0.98),
        ('wine',-0.76,M_BOTTLE_G,'redrock','cabernet',1.00),
        ('clear',-0.38,M_BOTTLE_C,'mistlake','chenin',1.00),
        ('flask',0.00,M_BOTTLE_G,'pineiron','fir_gin',1.00),
        ('round',0.38,M_BOTTLE_B,'beacon','wildflower',1.00),
        ('slim',0.76,M_BOTTLE_B,'milepost','no7_rye',1.00),
        ('wine',1.14,M_BOTTLE_R,'redrock','shiraz',0.98),
        ('round',1.50,M_BOTTLE_T,'pineiron','pine_smoke',0.98),
      ],
    ]
    for si,row in enumerate(rows):
        base_z=shelves[si]+.028
        for kind,ox,g,brand,product,sc in row:
            make_bottle(kind,ox,-D/2+.120,base_z,scale=sc*1.18,glass=g,brand=brand,product=product)
    # glassware on bottom shelf ends and middle shelf gaps
    coupe_glass('coupeA',-1.72,-D/2+.12,shelves[0]+.028)
    coupe_glass('coupeB',-1.88,-D/2+.05,shelves[0]+.028)
    coupe_glass('coupeC',1.72,-D/2+.10,shelves[1]+.028)
    lathe('mugBar',[(0,0),(.055,0),(.064,.03),(.064,.15),(.055,.16),(0,.16)],loc=(1.72,-D/2+.14,shelves[0]+.028),mat=M_CREAM,seg=12,u_rep=1,v_den=1.5)
    finish('backbar')

def build_bar_stool():
    # reference-style bar stool: slender walnut legs, brass foot ring, round walnut rim, deep green leather cushion
    round_stool('stool',0,0,0.78,leg_mat=M_WALNUT,pad=True)
    finish('bar_stool')

def build_dining_chair():
    # modern cafe chair: tapered walnut legs with brass ferrules, clean upholstered green leather seat/back,
    # straight rounded walnut crest rail with a slim linear brass inlay
    sh=.47
    for sx in (-1,1):
        tapered_post('frontLeg',(sx*.198,-.185),(sx*.178,-.172),0.035,sh-.02,.036,.036,.050,.050,M_WALNUT,bevel=0.012)
        box('frontFerrule',(sx*.198,-.185,.022),(.042,.042,.044),M_BRASS,bev=0.010)
        tapered_post('backLegLow',(sx*.205,.225),(sx*.185,.198),0.035,sh-.02,.038,.038,.052,.052,M_WALNUT,bevel=0.012)
        box('backFerrule',(sx*.205,.225,.022),(.044,.044,.044),M_BRASS,bev=0.010)
        tapered_post('backStile',(sx*.185,.202),(sx*.172,.252),sh-.10,.865,.048,.044,.042,.038,M_WALNUT,bevel=0.011)
        box('sideRail',(sx*.185,.01,sh-.065),(.045,.36,.085),M_WALNUT,bev=0.014)
        box('sideStretch',(sx*.185,.01,.19),(.034,.30,.034),M_WALNUT,bev=0.009)
    box('frontApron',(0,-.176,sh-.065),(.37,.045,.085),M_WALNUT,bev=0.014,grain_x=True)
    box('backApron',(0,.20,sh-.065),(.37,.045,.085),M_WALNUT,bev=0.014,grain_x=True)
    box('seatCushion',(0,0,sh+.008),(.412,.400,.082),M_LEATHER,bev=0.034)
    # backrest: clean straight rails, padded leather panel, slim linear brass details
    box('midRail',(0,.239,sh+.195),(.37,.045,.06),M_WALNUT,bev=0.014,grain_x=True)
    box('topRail',(0,.262,.885),(.415,.052,.072),M_WALNUT,bev=0.022,grain_x=True)
    box('backCushion',(0,.250,.765),(.325,.062,.155),M_LEATHER,bev=0.032,rot=(radians(-4),0,0))
    box('brassInlay',(0,.234,.885),(.325,.012,.020),M_BRASS,bev=0.004)
    box('brassInlayLow',(0,.214,sh+.195),(.30,.012,.016),M_BRASS,bev=0.004)
    finish('dining_chair')

def build_dining_table(name='dining_table',L=2.2,D=0.86,H=0.75):
    # designed refectory table: thick rounded walnut top, stepped apron, turned pedestals on four splayed feet,
    # brass ferrules/collars, connecting walnut stretcher beam with brass inlay
    npl=3; gap=.006; pw=(D-(npl-1)*gap)/npl
    for i in range(npl):
        y=-D/2+pw/2+i*(pw+gap)
        box('plank',(0,y,H-0.038),(L,pw,0.076),M_WALNUT,bev=0.024,grain_x=True)
    # stepped apron under top
    box('apron',(0,0,H-0.105),(L-.22,D-.20,.058),M_WALNUT,bev=0.016,grain_x=True)
    box('apronBead',(0,0,H-0.142),(L-.18,D-.16,.028),M_WALNUT,bev=0.010,grain_x=True)
    box('apronTrim',(0,0,H-0.158),(L-.26,D-.24,.010),M_BRASS,bev=0.003)
    # pedestal positions
    xs=[-(L/2-0.55),(L/2-0.55)] if L<2.7 else [-(L/2-0.62),(L/2-0.62)]
    for lx in xs:
        # central turned walnut pedestal column via lathe
        lathe('column',[(0,.10),(.125,.10),(.13,.14),(.095,.19),(.078,.26),(.085,.34),(.072,.52),(.085,.62),(.11,H-.22),(.13,H-.14),(0,H-.12)],loc=(lx,0,0),mat=M_WALNUT,seg=12,u_rep=2,v_den=1.5)
        lathe('collarTop',[(0,H-.215),(.112,H-.215),(.112,H-.185),(0,H-.185)],loc=(lx,0,0),mat=M_BRASS,seg=18,u_rep=1,v_den=1)
        lathe('collarBot',[(0,.175),(.108,.175),(.108,.205),(0,.205)],loc=(lx,0,0),mat=M_BRASS,seg=18,u_rep=1,v_den=1)
        # four splayed solid walnut feet with brass toe caps
        for sx in (-1,1):
            for sy in (-1,1):
                tapered_post('foot',(lx+sx*.36,sy*.36),(lx+sx*.065,sy*.065),0.020,0.18,.090,.085,.092,.095,M_WALNUT,bevel=0.018)
                box('toeCap',(lx+sx*.37,sy*.37,.026),(.108,.105,.048),M_BRASS,bev=0.014)
        box('pedBlock',(lx,0,.105),(.20,.24,.055),M_WALNUT,bev=0.016)
    # long stretcher beam between pedestals with brass top strip
    plen=L-1.30
    box('beam',(0,0,.24),(plen,.085,.075),M_WALNUT,bev=0.018,grain_x=True)
    box('beamInlay',(0,0,.281),(plen-.10,.040,.010),M_BRASS,bev=0.003)
    finish(name)

def build_keg():
    # modern rustic oak beer barrel on a dark iron cradle: visible staves, black iron hoops, brass tap & linear label plate
    zs=[.070,.115,.190,.285,.385,.465,.545,.635,.735,.815,.880,.925]
    rs=[.242,.262,.282,.297,.303,.305,.303,.297,.283,.262,.244,.232]
    def rad(z):
        for i in range(len(zs)-1):
            if z<=zs[i+1]:
                t=max(0.0,min(1.0,(z-zs[i])/(zs[i+1]-zs[i])))
                return rs[i]+(rs[i+1]-rs[i])*t
        return rs[-1]
    # inner dark core so stave gaps read as clean shadow lines
    prof=[(0,zs[0])]+[(r-.020,z) for z,r in zip(zs,rs)]+[(0,zs[-1])]
    lathe('core',prof,mat=M_WALNUT,seg=24,u_rep=2,v_den=1.0)
    # 20 individual oak staves with thin shadow gaps
    N=20; half=(2*pi/N)*0.43; cols=5
    for st in range(N):
        ac=2*pi*st/N; sv=[]; su=[]; sf=[]
        for i,(z,r) in enumerate(zip(zs,rs)):
            for k in range(cols):
                a=ac-half+2*half*k/(cols-1)
                rr=r+0.0015*sin(st*1.9+i*.5)
                sv.append((cos(a)*rr,sin(a)*rr,z)); su.append((k/(cols-1)*0.55,z*1.6))
        for i in range(len(zs)-1):
            for k in range(cols-1):
                a=i*cols+k; b=a+1; c=(i+1)*cols+k+1; d=(i+1)*cols+k
                sf.append((a,b,c,d))
        add_mesh('stave',sv,sf,M_OAK if st%4 else M_WALNUT,uvs=su,smooth=True)
    # recessed oak heads top/bottom
    lathe('topHead',[(0,.865),(.205,.865),(.238,.882),(.238,.908),(.21,.925),(0,.928)],mat=M_OAK,seg=28,u_rep=2,v_den=1)
    lathe('topBung',[(0,.924),(.026,.924),(.026,.945),(.020,.950),(0,.950)],mat=M_WALNUT,seg=12,u_rep=1,v_den=2)
    lathe('bottomHead',[(0,.066),(.236,.066),(.236,.072),(0,.072)],mat=M_WALNUT,seg=24,u_rep=2,v_den=1)
    # black iron hoops (4) following barrel profile
    for z0,z1 in [(.108,.158),(.252,.306),(.628,.682),(.798,.850)]:
        hp=[(rad(z0)-.002,z0),(rad(z0)+.010,z0+.004),(rad(z0)+.010,z1-.004),(rad(z1)-.002,z1)]
        lathe('hoop',hp,mat=M_IRON,seg=32,u_rep=3,v_den=2,smooth=True)
        # slim raised bead edge on each hoop
        lathe('hoopRim',[(rad(z0)+.002,z0+.002),(rad(z0)+.012,z0+.008),(rad(z0)+.012,z0+.016),(rad(z0)+.004,z0+.020)],mat=M_IRON,seg=32,u_rep=3,v_den=2)
        lathe('hoopRim2',[(rad(z1)+.002,z1-.002),(rad(z1)+.012,z1-.008),(rad(z1)+.012,z1-.016),(rad(z1)+.004,z1-.020)],mat=M_IRON,seg=32,u_rep=3,v_den=2)
    # dark iron cradle base ring
    lathe('cradle',[(.205,0),(.325,0),(.335,.018),(.325,.050),(.285,.062),(.250,.062),(.245,.048),(0,.048)],mat=M_IRON,seg=32,u_rep=2,v_den=1.5)
    # brass tap mounted on front stave (front = -Y)
    lathe('tapFlange',[(0,0),(.058,0),(.058,.030),(.044,.042),(0,.042)],loc=(0,-.300,.285),mat=M_BRASS,seg=18,u_rep=1,v_den=2,rot=(radians(90),0,0))
    tube('tapSpout',[(0,-.338,.285),(0,-.395,.285),(0,-.425,.250),(0,-.430,.200)],.027,M_BRASS,sides=10)
    lathe('valveBody',[(0,0),(.040,0),(.040,.050),(0,.050)],loc=(0,-.335,.285),mat=M_BRASS,seg=14,u_rep=1,v_den=2,rot=(radians(90),0,0))
    box('valveStem',(0,-.345,.335),(.026,.026,.085),M_BRASS,bev=0.007)
    box('tapHandle',(0,-.345,.405),(.050,.080,.145),M_OAK,bev=0.020)
    box('tapHandleInlay',(0,-.388,.405),(.016,.010,.10),M_BRASS,bev=0.004)
    # linear brass label plate (rectangular, tilted to sit on belly)
    box('labelPlate',(0,-.310,.585),(.185,.018,.235),M_BRASS,bev=0.008,rot=(radians(-4),0,0))
    box('labelInset',(0,-.322,.585),(.130,.012,.160),M_TEAL,bev=0.006,rot=(radians(-4),0,0))
    box('labelStripe',(0,-.330,.585),(.018,.010,.13),M_BRASS,bev=0.004,rot=(radians(-4),0,0))
    finish('keg')

def build_planter_box():
    W=1.42;D=.48;H=.34
    # slim iron frame with visible legs, horizontal oak slats, iron rim, sculptural broad-leaf planting
    box('body',(0,0,H*.5+.20),(W-.05,D-.03,H),M_IRON,bev=0.025)
    for sx in (-1,1):
        for sy in (-1,1):
            box('leg',(sx*(W/2-.035),sy*(D/2-.035),.27),(.045,.045,.54),M_IRON,bev=0.012)
        box('sideFrameTop',(sx*(W/2-.035),0,.540),(.045,D,.04),M_IRON,bev=0.012)
        box('sideFrameBot',(sx*(W/2-.035),0,.19),(.045,D,.035),M_IRON,bev=0.010)
        for j in range(3):
            box('slatEnd',(sx*(W/2-.050),0,.265+j*.105),(.026,D-.09,.085),M_OAK,bev=0.010)
    for sy in (-1,1):
        box('longFrameTop',(0,sy*(D/2-.02),.540),(W-.05,.042,.04),M_IRON,bev=0.012)
        box('longFrameBot',(0,sy*(D/2-.02),.19),(W-.05,.042,.035),M_IRON,bev=0.010)
        for j in range(3):
            box('slat',(0,sy*(D/2+.006),.265+j*.105),(W-.14,.028,.085),M_OAK,bev=0.010,grain_x=True)
    for sx in (-1,1):
        box('midPost',(sx*(W/2-.45),-(D/2+.008),.36),(.032,.028,.35),M_IRON,bev=0.008)
    box('soil',(0,0,H+.205),(W-.08,D-.08,.025),M_SOIL,bev=0.005)
    rng=random.Random(7)
    for ci,cx in enumerate([-.46,-.15,.17,.47]):
        plant_cluster('plant',cx,rng.uniform(-.03,.03),H+.22,rng,6,1.0)
        for k in range(2):
            a=rng.uniform(0,2*pi)
            broad_leaf('tall',(cx+rng.uniform(-.04,.04),rng.uniform(-.02,.02),H+.22),a,0.42,0.11,0.30,0.10,mat_tex('leaf_light','leaf_light',0.0,0.4))
    finish('planter_box')

def build_back_counter(name='back_counter',tall=False):
    W=4.8;D=.78;H=1.10 if not tall else 1.55
    n_legs=5
    for i in range(n_legs):
        x=-W/2+.16+i*(W-.32)/(n_legs-1)
        for sy in (-1,1):
            y=sy*(D/2-.10)
            tapered_post('leg',(x,y),(x,y),0.035,H-.12,.038,.038,.055,.055,M_WALNUT,bevel=0.011)
            box('ferrule',(x,y,.022),(.044,.044,.044),M_BRASS,bev=0.010)
    box('cabinet',(0,0,H*.5+.03),(W-.34,D-.14,H-.24),M_WALNUT,bev=0.018,grain_x=True)
    box('cabTop',(0,0,H-.105),(W-.30,D-.12,.05),M_WALNUT,bev=0.014,grain_x=True)
    box('crown',(0,0,H-.16),(W-.18,D+.02,.05),M_WALNUT,bev=0.016,grain_x=True)
    box('brassInlay',(0,-D/2-.005,H-.16),(W-.24,.012,.018),M_BRASS,bev=0.004)
    box('top',(0,-.02,H-.050),(W+.10,D+.10,.09),M_WALNUT,bev=0.028,grain_x=True)
    # flat oak door panels with shadow gaps + long linear brass pulls (modern, no round knobs)
    n_doors=4; bay=(W-.44)/n_doors
    for i in range(n_doors):
        cx=-W/2+.22+(i+.5)*bay
        zc=H*.5+.02; dh=H-.38; dw=bay*.90
        box('doorPanel',(cx,-D/2+.060,zc),(dw,.030,dh),M_OAK,bev=0.008)
        px=cx+dw*.33*(1 if i%2==0 else -1)
        box('pull',(px,-D/2+.040,zc+.02),(.018,.022,.24),M_BRASS,bev=0.006)
        box('pullFoot',(px,-D/2+.050,zc-.08),(.018,.018,.016),M_BRASS,bev=0.004)
        box('pullHead',(px,-D/2+.050,zc+.12),(.018,.018,.016),M_BRASS,bev=0.004)
    for i in range(1,n_doors):
        x=-W/2+.22+i*bay
        box('doorGap',(x,-D/2+.055,H*.5+.02),(.012,.020,H-.42),M_IRON,bev=0.002)
    if tall:
        for sx in (-1,1):
            px=sx*(W/2-.30)
            tapered_post('upright',(px,.18),(px,.18),H+.04,H+.47,.045,.045,.040,.040,M_WALNUT,bevel=0.011)
            box('upFerrule',(px,.18,H+.035),(.058,.058,.040),M_BRASS,bev=0.010)
            box('upCap',(px,.18,H+.49),(.058,.058,.026),M_BRASS,bev=0.010)
        box('upperShelf',(0,.18,H+.31),(W-.42,.36,.042),M_OAK,bev=0.012,grain_x=True)
        box('upperShelf2',(0,.18,H+.54),(W-.42,.36,.042),M_OAK,bev=0.012,grain_x=True)
        for zz in (H+.36,H+.59):
            tube('shelfRail',[(-W/2+.28,.02,zz),(W/2-.28,.02,zz)],0.008,M_BRASS,sides=8)
        svc_top=[('beer',M_BOTTLE_B,'afterglow','amber_ale',1.0),
                 ('beer',M_BOTTLE_G,'lakeside','morning_mist',1.0),
                 ('wine',M_BOTTLE_G,'redrock','cabernet',1.0),
                 ('clear',M_BOTTLE_C,'mistlake','chenin',1.0),
                 ('spirit',M_BOTTLE_D,'olddock','aged_rum',1.0),
                 ('slim',M_BOTTLE_B,'milepost','no7_rye',1.0)]
        svc_bot=[('flask',M_BOTTLE_G,'pineiron','fir_gin',1.0),
                 ('round',M_BOTTLE_B,'beacon','wildflower',1.0),
                 ('wine',M_BOTTLE_R,'redrock','shiraz',1.0),
                 ('round',M_BOTTLE_T,'lakeside','dockside_wheat',1.0),
                 ('flask',M_BOTTLE_C,'beacon','cider',1.0)]
        for k,(kd,g,brand,product,sc) in enumerate(svc_top):
            x=-W/2+.58+k*(W-1.16)/5
            make_bottle(kd,x,.13,H+.333,scale=sc*1.12,glass=g,brand=brand,product=product)
        for k,(kd,g,brand,product,sc) in enumerate(svc_bot):
            x=-W/2+.62+k*(W-1.24)/4
            make_bottle(kd,x,.24,H+.563,scale=sc*1.05,glass=g,brand=brand,product=product)
        coupe_glass('scCoupeA',W/2-.62,.24,H+.563)
        coupe_glass('scCoupeB',W/2-.82,.30,H+.563)
        # clean linear tap tower with oak handle
        lathe('tapBase',[(0,0),(.055,0),(.055,.04),(.03,.055),(0,.06)],loc=(1.35,-.08,H+.005),mat=M_BRASS,seg=12,u_rep=1,v_den=2)
        tube('tapTower',[(1.35,-.08,H+.05),(1.35,-.08,H+.27),(1.35,-.15,H+.30)],0.026,M_BRASS,sides=10)
        box('tapHandle',(1.35,-.10,H+.41),(.070,.050,.17),M_OAK,bev=0.022,rot=(radians(-10),0,0))
        box('tapStripe',(1.35,-.128,H+.41),(.018,.010,.15),M_BRASS,bev=0.004,rot=(radians(-10),0,0))
    # ceramic jugs on a slim linear brass runner
    box('tray',(-W/2+1.05,-.08,H+.006),(.72,.28,.018),M_BRASS,bev=0.008)
    lathe('jug',[(0,0),(.085,0),(.105,.05),(.105,.27),(.075,.35),(.055,.39),(.055,.44),(0,.45)],loc=(-W/2+.90,-.08,H+.018),mat=M_CREAM,seg=18,u_rep=1,v_den=1.5)
    lathe('jug2',[(0,0),(.075,0),(.092,.045),(.092,.24),(.068,.31),(.048,.35),(.048,.39),(0,.40)],loc=(-W/2+1.23,-.08,H+.018),mat=M_TEAL,seg=18,u_rep=1,v_den=1.5)
    finish(name)

def build_smoker():
    for sx in (-1,1):
        for sy in (-1,1):
            wx=sx*.48; wy=sy*.26
            torus('wheel',(wx,wy,.07),.060,.024,M_BLACK,axis='Y',seg=16,ring=8)
            lathe('hub',[(0,0),(.032,0),(.032,.05),(0,.055)],loc=(wx,wy-.026,.07),mat=M_STEEL,seg=12,u_rep=1,v_den=2,rot=(radians(90),0,0))
            box('fork',(wx,wy,.13),(.05,.07,.09),M_IRON,bev=0.01)
    box('frame',(0,0,.22),(1.06,.60,.055),M_IRON,bev=0.012)
    box('cabinet',(0,0,.62),(.92,.58,.70),M_IRON,bev=0.03)
    for sx in (-1,1):
        for sy in (-1,1):
            box('cartPost',(sx*.47,sy*.29,.56),(.065,.065,.64),M_WALNUT,bev=0.012)
    box('cartTopRail',(0,0,.95),(.998,.64,.055),M_WALNUT,bev=0.014,grain_x=True)
    box('cartBotRail',(0,0,.29),(.998,.64,.055),M_WALNUT,bev=0.014,grain_x=True)
    for sx in (-0.23,0.23):
        box('door',(sx,-.31,.64),(.40,.035,.52),M_IRON,bev=0.02)
        box('doorPanel',(sx,-.333,.64),(.31,.015,.40),M_STEEL,bev=0.012)
        tube('handle',[(sx-.10,-.36,.65),(sx+.10,-.36,.65)],0.016,M_OAK,sides=8)
        for zz in (.44,.84): box('hinge',(sx-.17,-.33,zz),(.028,.02,.07),M_STEEL,bev=0.005)
    for k in range(4):
        box('vent',(-.18+k*.12,-.328,.37),(.065,.02,.028),M_FIRE,bev=0.004)
    box('brandPlate',(.33,-.335,.82),(.16,.018,.10),M_BRASS,bev=0.006)
    box('brandInset',(.33,-.347,.82),(.11,.010,.055),M_IRON,bev=0.004)
    box('topPlate',(0,0,1.00),(1.04,.68,.05),M_STEEL,bev=0.02)
    box('topPlateBrass',(0,-.335,1.00),(1.0,.014,.038),M_BRASS,bev=0.005)
    prof=[(0,-.46),(0.27,-.46),(0.31,-.43),(0.32,-.37),(0.32,0.37),(0.31,0.43),(0.27,0.46),(0,0.46)]
    lathe('chamber',prof,loc=(0,-.02,1.33),mat=M_STEEL,seg=24,u_rep=3,v_den=1.2,rot=(0,radians(90),0))
    for sx in (-.46,.46): torus('band',(sx,-.02,1.33),.31,.018,M_STEEL,axis='X',seg=20,ring=6)
    box('lid',(0,-.30,1.37),(.66,.07,.36),M_IRON,bev=0.035,rot=(radians(-8),0,0))
    tube('lidHandle',[(-.17,-.38,1.38),(-.17,-.45,1.43),(.17,-.45,1.43),(.17,-.38,1.38)],.022,M_OAK,sides=10)
    for sx in (-.25,.25): box('lidHinge',(sx,-.30,1.52),(.06,.05,.05),M_STEEL,bev=0.01)
    box('lidGlow',(0,-.35,1.24),(.42,.02,.022),M_FIRE,bev=0.004)
    lathe('chimney',[(0,1.56),(.075,1.56),(.075,2.14),(.09,2.16),(.09,2.20),(0,2.20)],loc=(-.22,.05,0),mat=M_IRON,seg=18,u_rep=2,v_den=1.2)
    lathe('rainCap',[(0,2.19),(.13,2.19),(.15,2.22),(.05,2.28),(0,2.29)],loc=(-.22,.05,0),mat=M_STEEL,seg=18,u_rep=1,v_den=1)
    box('prepShelf',(0,-.50,.90),(.86,.26,.05),M_OAK,bev=0.014,grain_x=True)
    for sx in (-1,1): tube('shelfBracket',[(sx*.34,-.30,.85),(sx*.34,-.58,.87)],.016,M_IRON,sides=8)
    box('cuttingBoard',(.18,-.50,.94),(.32,.19,.028),M_WALNUT,bev=0.01,grain_x=True)
    for k in range(3):
        lathe('jar',[(0,0),(.04,0),(.046,.02),(.046,.11),(.032,.13),(.032,.15),(0,.16)],loc=(-.24+k*.10,-.50,.93),mat=[M_BOTTLE_R,M_BOTTLE_B,M_BOTTLE_G][k],seg=10,u_rep=1,v_den=2)
    finish('smoker')

def build_roof_firepit_lounge():
    # low warm-stone + iron fire bowl, stylized flames, two solid walnut benches with green leather cushions
    lathe('base',[(0,0),(.90,0),(.92,.05),(.86,.28),(.82,.36),(.78,.38),(.72,.38),(.70,.34),(.66,.34),(0,.34)],mat=M_CONCRETE,seg=8,u_rep=3,v_den=1.2,rot=(0,0,radians(22.5)))
    lathe('gravel',[(0,.36),(.67,.36),(.67,.40),(0,.42)],mat=M_IRON,seg=24,u_rep=2,v_den=1.5)
    lathe('bowl',[(0.0,.38),(.44,.38),(.47,.42),(.45,.48),(.40,.50),(0,.50)],mat=M_IRON,seg=24,u_rep=2,v_den=2)
    for k in range(4):
        a=k*1.1; x=cos(a)*.20; y=sin(a)*.20
        tube('log',[(x-cos(a)*.24,y-sin(a)*.24,.55),(x+cos(a)*.24,y+sin(a)*.24,.61)],0.045,M_WALNUT,sides=8)
    flames=[(0,0,.58,.32,1.05,0),(.22,.07,.58,.24,.78,12),(-.22,.06,.58,.23,.72,-14),(.04,-.20,.58,.22,.68,8),(-.09,.22,.58,.20,.60,-8)]
    for fx,fy,fz,sx,h,tilt in flames:
        lathe('flame',[(0,0),(0.5*sx,0.05),(0.44*sx,0.35*h),(0.25*sx,0.70*h),(0.09*sx,0.90*h),(0,1.0*h)],loc=(fx,fy,fz),mat=M_FIRE if h>0.65 else M_FIRE_HOT,seg=9,u_rep=1,v_den=1.5,rot=(0,radians(tilt),0),smooth=True)
    lathe('flameCore',[(0,0),(0.15,0.05),(0.12,0.30),(0.055,0.55),(0,0.62)],loc=(.02,0,.61),mat=M_FIRE_HOT,seg=9,u_rep=1,v_den=1.5)
    for sx in (-1,1):
        bx=sx*2.17
        # 3 slim walnut seat slats with gaps
        for j in range(3):
            box('benchSlat',(bx+(j-1)*.145,0,.435),(.135,2.0,.062),M_WALNUT,bev=0.020)
        for sy in (-1,1):
            gy=sy*.72
            box('benchLeg',(bx,gy,.20),(.39,.075,.37),M_WALNUT,bev=0.020)
            box('benchFoot',(bx,gy,.022),(.42,.095,.044),M_BRASS,bev=0.014)
            box('benchFootPad',(bx,gy,.008),(.34,.12,.020),M_IRON,bev=0.006)
            box('benchRail',(bx,gy,.358),(.40,.065,.045),M_WALNUT,bev=0.014)
        # leather pad with piping & brass nailheads
        box('benchPad',(bx,0,.492),(.34,1.72,.045),M_LEATHER,bev=0.022)
        tube('benchStretcher',[(bx, -.70,.17),(bx, .70,.17)],.016,M_BRASS,sides=8)
    finish('roof_firepit_lounge')

def build_roof_umbrella_set():
    # off-white canopy + dark slim ribs, round walnut table, 3 walnut/leather round stools
    lathe('umbBase',[(0,0),(.31,0),(.33,.035),(.26,.065),(.07,.085),(.04,.13),(0,.14)],mat=M_CONCRETE,seg=20,u_rep=2,v_den=1.5)
    tube('umbPole',[(0,0,.12),(0,0,2.42)],0.030,M_WALNUT,sides=12,u_rep=1.5,v_den=.7)
    for zz in (.55,1.45,2.28):
        lathe('poleBand',[(0,zz),(.033,zz),(.033,zz+.045),(0,zz+.045)],mat=M_BRASS,seg=16,u_rep=1,v_den=1)
    box('crank',(0.0,-.10,1.05),(.15,.045,.035),M_BRASS,bev=0.010)
    tube('crankArm',[(0,-.05,1.05),(0,-.10,1.05)],.016,M_BRASS,sides=8)
    lathe('umbHub',[(0,2.34),(.055,2.34),(.065,2.40),(.045,2.46),(0,2.48)],mat=M_BRASS,seg=14,u_rep=1,v_den=2)
    segs=8; verts=[]; uvs=[]; faces=[]; R=1.62; zedge=2.10; ztop=2.44
    for i in range(segs):
        a0=i*2*pi/segs; a1=(i+1)*2*pi/segs; am=(a0+a1)*.5; n_r=5; base=len(verts)
        for j in range(n_r+1):
            t=j/n_r
            for wfrac in (-1,-0.5,0,0.5,1):
                a=am+(a1-a0)*0.5*wfrac*min(1.0,t*1.25+.1); r=0.03+(R-0.03)*t
                sag=0.09*sin(pi*t)*(1.0 if abs(wfrac)==1 else 0.4)+0.045*t*t
                z=ztop-(ztop-zedge)*t-sag+0.025*sin(pi*t)
                verts.append((cos(a)*r,sin(a)*r,z)); uvs.append(((a/(2*pi))*4.0,t*2.0))
        for j in range(n_r):
            for k in range(4):
                p=base+j*5+k; q=p+5; faces.append((p,p+1,q+1,q))
    add_mesh('canopy',verts,faces,M_CANVAS,uvs=uvs,smooth=True)
    # scalloped hanging valance (8 clean canvas flaps) for a designed cafe umbrella
    vv=[];vu=[];vf=[]
    for i in range(segs):
        a0=i*2*pi/segs; a1=(i+1)*2*pi/segs; am=(a0+a1)*.5
        c0=(cos(a0)*R,sin(a0)*R,zedge-.02); c1=(cos(a1)*R,sin(a1)*R,zedge-.02)
        c2=(cos(a1)*R*.99,sin(a1)*R*.99,zedge-.20); cm=(cos(am)*R*1.01,sin(am)*R*1.01,zedge-.27); c3=(cos(a0)*R*.99,sin(a0)*R*.99,zedge-.20)
        b=len(vv); vv+=[c0,c1,c2,cm,c3]; vu+=[(0,0),(1,0),(1,1),(.5,1.25),(0,1)]
        vf+=[(b,b+1,b+2,b+3),(b,b+3,b+4)]
    add_mesh('valance',vv,vf,M_CANVAS,uvs=vu,smooth=True)
    for i in range(segs):
        a=i*2*pi/segs
        tube('rib',[(cos(a)*.04,sin(a)*.04,2.42),(cos(a)*.82,sin(a)*.82,2.30),(cos(a)*R,sin(a)*R,zedge-.02)],0.012,M_IRON,sides=6)
    lathe('finial',[(0,2.45),(.060,2.45),(.060,2.50),(.042,2.535),(0,2.54)],mat=M_BRASS,seg=18,u_rep=1,v_den=2)
    # round walnut table on turned pedestal
    lathe('tableBase',[(0,0),(.28,0),(.29,.03),(.20,.06),(.055,.085),(.045,.16),(0,.17)],mat=M_WALNUT,seg=26,u_rep=2,v_den=1.5)
    lathe('tableStem',[(0,.16),(.035,.16),(.040,.36),(.046,.42),(.040,.45),(0,.46)],mat=M_WALNUT,seg=18,u_rep=1,v_den=1.5)
    lathe('tableTop',[(0,.70),(.40,.70),(.46,.725),(.48,.75),(.48,.79),(.455,.82),(0,.825)],mat=M_WALNUT,seg=34,u_rep=3,v_den=1.0)
    for k in range(2):
        lathe('glass',[(0,0),(.045,0),(.055,.02),(.060,.15),(0,.15)],loc=(-.20+k*.36,.10-k*.12,.825),mat=M_GLASS,seg=12,u_rep=1,v_den=1)
    lathe('candle',[(0,0),(.042,0),(.046,.025),(.040,.095),(.03,.11),(0,.115)],loc=(.06,-.20,.825),mat=M_CREAM,seg=12,u_rep=1,v_den=2)
    lathe('candleFlame',[(0,0),(.030,.015),(.038,.05),(.020,.10),(0,.13)],loc=(.06,-.20,.94),mat=M_GLOW,seg=10,u_rep=1,v_den=1)
    for ox,oy in [(.74,.43),(-.75,.43),(0.0,-.86)]:
        round_stool('rs_%d_%d'%(int(ox*10),int(oy*10)),ox,oy,0.72,leg_mat=M_WALNUT,pad=True)
    finish('roof_umbrella_set')

def build_roof_planter_trough():
    W=.50; L=4.0; H=.34
    box('body',(0,0,H*.5+.19),(W-.03,L-.06,H),M_IRON,bev=0.025)
    N=5; bays=4
    for sy in (-1.0,1.0):
        box('railTop',(0,sy*(L/2-.025),.540),(W+.02,.045,.04),M_IRON,bev=0.012)
        box('railBot',(0,sy*(L/2-.025),.185),(W+.02,.045,.035),M_IRON,bev=0.010)
    for i in range(N):
        py=-L/2+.03+i*(L-.06)/(N-1)
        for sx in (-1,1):
            box('post',(sx*(W/2-.015),py,.27),(.042,.042,.54),M_IRON,bev=0.012)
    for sx in (-1,1):
        for j in range(3):
            box('slat',(sx*(W/2+.006),0,.265+j*.105),(.028,L-.16,.085),M_OAK,bev=0.010)
        # slim iron horizontal bars over slats at posts
        box('frontBar',(sx*(W/2+.020),0,.30),(.018,L-.04,.026),M_IRON,bev=0.006)
    box('soil',(0,0,H+.195),(W-.08,L-.10,.025),M_SOIL,bev=0.005)
    rng=random.Random(21)
    for i in range(8):
        cy=-(L/2-.38)+i*(L-.76)/7; cx=rng.uniform(-.02,.02)
        plant_cluster('rp',cx,cy,H+.20,rng,6,.95)
        for k in range(2):
            a=rng.uniform(0,2*pi)
            broad_leaf('tall',(cx+rng.uniform(-.03,.03),cy+rng.uniform(-.04,.04),H+.20),a,0.38,0.10,0.28,0.08,mat_tex('leaf_light','leaf_light',0.0,0.4))
    finish('roof_planter_trough')

def build_pendant_lamp():
    # origin = ceiling attachment at z=0, lamp hangs down
    box('canopy',(0,0,-0.018),(0.14,0.14,0.036),M_IRON,bev=0.015)
    tube('cable',[(0,0,-0.03),(0,0,-0.78)],0.012,M_BLACK,sides=6)
    lathe('socket',[(0,-0.74),(0.045,-0.74),(0.045,-0.85),(0.03,-0.87),(0,-0.88)],mat=M_BRASS,seg=12,u_rep=1,v_den=2)
    # spun steel cone shade
    lathe('shade',[(0.26,-0.78),(0.27,-0.80),(0.26,-0.82),(0.13,-0.95),(0.055,-0.985),(0.03,-0.985),(0.03,-0.97),(0.10,-0.92),(0.22,-0.80),(0.20,-0.785)],mat=M_IRON,seg=24,u_rep=2,v_den=1,rot=(0,0,0))
    torus('shadeRim',(0,0,-0.80),0.268,0.012,M_BRASS,axis='Z',seg=24,ring=6)
    # warm bulb
    lathe('bulb',[(0,-0.95),(0.03,-0.95),(0.062,-0.90),(0.070,-0.84),(0.045,-0.78),(0.025,-0.75),(0,-0.74)],mat=M_GLOW,seg=16,u_rep=1,v_den=1)
    finish('pendant_lamp')

def build_wall_lantern():
    # modern wall sconce: slim rectangular backplate, clean L-arm, geometric rectangular glass box with warm LED bar
    box('backplate',(0,0.060,0),(0.13,0.036,0.34),M_IRON,bev=0.014)
    box('plateInlay',(0,0.040,0),(0.018,0.010,0.26),M_BRASS,bev=0.004)
    tube('arm',[(0,0.04,0.12),(0,-0.12,0.12),(0,-0.12,0.06)],0.017,M_IRON,sides=8)
    tube('armBrace',[(0,0.04,0.02),(0,-0.10,0.10)],0.012,M_IRON,sides=8)
    ly=-0.14; lz=-0.02
    box('lanternTop',(0,ly,lz+0.15),(0.21,0.21,0.034),M_IRON,bev=0.010)
    box('lanternTopInlay',(0,ly-0.105,lz+0.15),(0.14,0.010,0.016),M_BRASS,bev=0.003)
    box('lanternBase',(0,ly,lz-0.17),(0.19,0.19,0.034),M_IRON,bev=0.010)
    for sx in (-1,1):
        for sy in (-1,1):
            box('post',(sx*0.088,ly+sy*0.088,lz-0.01),(0.020,0.020,0.28),M_IRON,bev=0.006)
    box('glassF',(0,ly-0.086,lz-0.01),(0.15,0.008,0.25),M_GLASS,bev=0.002)
    box('glassB',(0,ly+0.086,lz-0.01),(0.15,0.008,0.25),M_GLASS,bev=0.002)
    box('glassL',(-0.086,ly,lz-0.01),(0.008,0.15,0.25),M_GLASS,bev=0.002)
    box('glassR',(0.086,ly,lz-0.01),(0.008,0.15,0.25),M_GLASS,bev=0.002)
    # warm linear LED strip inside (no candle/flame ball)
    box('ledBar',(0,ly,lz-0.02),(0.030,0.030,0.20),M_GLOW,bev=0.006)
    box('ledCapT',(0,ly,lz+0.085),(0.050,0.050,0.016),M_BRASS,bev=0.004)
    box('ledCapB',(0,ly,lz-0.125),(0.050,0.050,0.016),M_BRASS,bev=0.004)
    finish('wall_lantern')

def build_downspout():
    # vertical trim pipe origin base center, height 4.86
    H=4.86
    lathe('pipe',[(0,0.10),(0.075,0.10),(0.075,H-0.08),(0.09,H-0.06),(0.09,H),(0,H)],mat=M_STEEL,seg=16,u_rep=2,v_den=0.5)
    # elbow at bottom
    tube('elbow',[(0,0,0.10),(0,-0.08,0.06),(0,-0.15,0.05),(0,-0.22,0.02)],0.075,M_STEEL,sides=12,u_rep=2,v_den=1)
    # brackets
    for zz in (0.9,2.1,3.3,4.4):
        torus('clamp',(0,0,zz),0.085,0.016,M_IRON,axis='Z',seg=16,ring=6)
        box('clampPlate',(0,0.085,zz),(0.10,0.05,0.12),M_IRON,bev=0.012)
    finish('downspout')

def build_copper_still():
    # copper alembic still + worm tub condenser + tall flue, origin base center; overall ~8.1 high
    # plinth
    lathe('plinth',[(0,0.0),(0.62,0.0),(0.64,0.05),(0.60,0.12),(0,0.12)],mat=M_CONCRETE,seg=20,u_rep=2,v_den=1.5)
    # firebox/ash base
    lathe('ashBase',[(0,0.12),(0.46,0.12),(0.50,0.18),(0.50,0.34),(0.44,0.38),(0,0.38)],mat=M_IRON,seg=20,u_rep=2,v_den=2)
    for k in range(3):
        a=k*2.1
        box('fireDoor',(cos(a)*0.47,sin(a)*0.47,0.24),(0.12,0.10,0.16),M_FIRE,bev=0.02,rot=(0,0,a+pi/2))
    # hammered copper pot
    lathe('pot',[(0,0.38),(0.48,0.38),(0.55,0.46),(0.58,0.62),(0.60,0.86),(0.57,1.08),(0.50,1.20),(0.36,1.30),(0.22,1.36),(0.16,1.46),(0.14,1.56),(0,1.56)],mat=M_COPPER,seg=28,u_rep=3,v_den=1.2)
    # bands & rivets
    for zz,rr in [(0.50,0.575),(1.02,0.60),(1.26,0.40)]:
        torus('band',(0,0,zz),rr,0.022,M_BRASS,axis='Z',seg=28,ring=6)
    # brass drain tap on front
    tube('drain',[(0.0,-0.55,0.50),(0.0,-0.72,0.48),(0.0,-0.78,0.42)],0.035,M_BRASS,sides=10)
    lathe('drainValve',[(0,0),(0.055,0),(0.055,0.05),(0,0.05)],loc=(0,-0.64,0.62),mat=M_BRASS,seg=12,u_rep=1,v_den=2)
    box('valveHandle',(0.0,-0.64,0.67),(0.18,0.03,0.025),M_BRASS,bev=0.006)
    # onion dome & brass collar
    lathe('dome',[(0,1.56),(0.14,1.56),(0.18,1.60),(0.24,1.70),(0.26,1.84),(0.22,1.98),(0.14,2.08),(0.08,2.14),(0,2.16)],mat=M_COPPER,seg=24,u_rep=3,v_den=1.2)
    lathe('collar',[(0,2.12),(0.09,2.12),(0.10,2.18),(0.07,2.23),(0,2.24)],mat=M_BRASS,seg=18,u_rep=1,v_den=2)
    # swan neck pipe: up, curve right, down to condenser
    tube('swanNeck',[(0,0,2.20),(0,0,2.40),(0.06,0,2.58),(0.22,0,2.68),(0.44,0,2.66),(0.62,0,2.54),(0.72,0,2.36)],0.058,M_COPPER,sides=12,u_rep=2,v_den=1.5)
    # condenser worm tub on right (copper/wooden tub) on stand
    tx=0.78; ty=0.0
    lathe('condStand',[(0,0.0),(0.30,0.0),(0.32,0.04),(0.10,0.12),(0.07,0.30),(0,0.30)],loc=(tx,ty,0),mat=M_WALNUT,seg=18,u_rep=2,v_den=2)
    lathe('condTub',[(0,0.30),(0.24,0.30),(0.27,0.34),(0.28,0.72),(0.26,0.84),(0.23,0.86),(0.21,0.80),(0,0.80)],loc=(tx,ty,0),mat=M_WOOD if False else M_OAK,seg=20,u_rep=2,v_den=1.5)
    for zz in (0.35,0.80):
        torus('tubBand',(tx,ty,zz),0.275,0.016,M_BRASS,axis='Z',seg=20,ring=6)
    # copper coil visible on top of tub + outlet spout
    torus('coil',(tx,ty,0.84),0.19,0.022,M_COPPER,axis='Z',seg=18,ring=6)
    tube('outlet',[(tx+0.18,ty,0.72),(tx+0.34,ty,0.68),(tx+0.40,ty,0.58),(tx+0.40,ty,0.50)],0.03,M_COPPER,sides=10)
    # tall copper flue rising toward roof (refined with joints & brackets)
    fx=0.58; fy=0.18
    tube('flue',[(fx,fy,0.12),(fx,fy,1.45),(fx,fy,1.50),(-0.1,fy,1.50),(-0.15,fy,1.62),(-0.15,fy,3.8),(-0.15,fy,5.4),(-0.15,fy,7.3),(-0.15,fy,8.02)],0.075,M_COPPER,sides=12,u_rep=2,v_den=0.7)
    for zz in (1.0,2.2,3.4,4.6,5.8,7.0,7.9):
        torus('flueBand',(-0.15 if zz>1.7 else fx,fy,zz),0.085,0.017,M_BRASS,axis='Z',seg=14,ring=6)
    # top cowl / rain cap
    lathe('cowl',[(0,7.98),(0.12,7.98),(0.15,8.04),(0.06,8.12),(0,8.14)],loc=(-0.15,fy,0),mat=M_COPPER,seg=16,u_rep=1,v_den=1.5)
    for zz in (2.4,4.2,6.0):
        box('flueBracket',(-0.15,fy,zz),(0.26,0.06,0.05),M_IRON,bev=0.012)
        box('brPlate',(-0.27,fy,zz),(.018,.055,.040),M_BRASS,bev=0.006)
    finish('copper_still')

def build_roof_beer_mug():
    # giant frothy beer mug, origin base centre; clean graphic shapes, opaque golden beer so it reads clearly in sunlight
    lathe('cradle',[(0,0),(0.78,0),(0.82,0.05),(0.72,0.12),(0.60,0.14),(0,0.14)],mat=M_IRON,seg=24,u_rep=2,v_den=1)
    torus('cradleBand',(0,0,0.10),0.78,0.03,M_BRASS,axis='Z',seg=28,ring=6)
    # thick glass base & foot
    lathe('glassBase',[(0,0.12),(0.76,0.12),(0.82,0.17),(0.84,0.26),(0.80,0.31),(0.74,0.32),(0,0.32)],mat=mat_solid('mug_glass','#cfe2df',0.05,0.0,alpha=0.30),seg=32,u_rep=2,v_den=1.0)
    # amber beer body (opaque): slightly tapered, subtle shoulder
    lathe('beer',[(0,0.28),(0.74,0.28),(0.79,0.36),(0.82,0.62),(0.82,1.38),(0.85,1.60),(0.88,1.67),(0.87,1.74),(0.82,1.76),(0,1.76)],mat=M_BEER,seg=32,u_rep=3,v_den=1.0)
    # glass outer highlight ribs (few, thick) & top lip
    for k in range(6):
        a=k*2*pi/6+0.15
        tube('rib',[(cos(a)*0.81,sin(a)*0.81,0.38),(cos(a)*0.835,sin(a)*0.835,0.95),(cos(a)*0.87,sin(a)*0.87,1.62)],0.018,M_GLASS,sides=6)
    torus('lipGlass',(0,0,1.745),0.885,0.042,mat_solid('mug_glass_rim','#d5e4df',0.04,0.0,alpha=0.55),axis='Z',seg=32,ring=8)
    torus('rimBrass',(0,0,1.67),0.89,0.022,M_BRASS,axis='Z',seg=32,ring=8)
    torus('baseBrass',(0,0,0.31),0.81,0.025,M_BRASS,axis='Z',seg=32,ring=8)
    # big glass handle with amber core
    hp=[(0.83,0,1.42),(1.05,0,1.46),(1.17,0,1.30),(1.19,0,0.92),(1.13,0,0.58),(0.99,0,0.40),(0.80,0,0.40)]
    tube('handle',hp,0.090,mat_solid('mug_glass_handle','#d0e2dd',0.05,0.0,alpha=0.45),sides=12,u_rep=2,v_den=1.0)
    tube('handleBeer',[(0.87,0,1.40),(1.04,0,1.43),(1.13,0,1.28),(1.15,0,0.93),(1.10,0,0.60),(0.98,0,0.45),(0.83,0,0.45)],0.050,M_BEER,sides=10,u_rep=2,v_den=1.0)
    # smooth overflowing foam: fewer, larger rounded blobs + clean drips
    foam_blobs=[(0,0,2.14,1.06,1.02,0.70),(-0.46,0.08,1.98,0.56,0.54,0.46),(0.44,-0.04,2.02,0.60,0.58,0.48),(0.08,0.40,2.06,0.52,0.48,0.42),(-0.18,-0.40,2.05,0.52,0.50,0.42),
                (0.22,0.10,2.40,0.62,0.60,0.42),(-0.22,-0.04,2.48,0.52,0.50,0.36),(0.54,-0.34,1.86,0.34,0.34,0.28),(-0.44,0.40,1.87,0.34,0.34,0.28)]
    for fx,fy,fz,sx,sy,sz in foam_blobs: sphere('foam',(fx,fy,fz),(sx,sy,sz),M_FOAM,seg=16,rings=10)
    for dx,dy,top,bot in [(0.52,-0.48,1.70,1.40),(-0.55,0.42,1.70,1.28),(0.08,-0.80,1.70,1.50),(-0.28,0.72,1.70,1.54)]:
        lathe('foamDrip',[(0.0,bot),(0.055,bot),(0.07,bot+0.11),(0.08,top),(0,top+0.02)],loc=(dx,dy,0),mat=M_FOAM,seg=10,u_rep=1,v_den=1.5)
    # brass crest on front
    box('labelStrip',(0,-0.860,0.98),(.105,.022,.34),M_BRASS,bev=0.012)
    box('labelInset',(0,-0.874,0.98),(.060,.012,.24),M_TEAL,bev=0.007)
    finish('roof_beer_mug')

def build_roof_cat():
    # stylized black cat sitting on a roof-tile plinth, front -Y
    lathe('plinth',[(0,0),(0.34,0),(0.36,0.03),(0.33,0.07),(0,0.07)],mat=M_CONCRETE,seg=16,u_rep=1,v_den=1.5)
    # sitting body: pear shaped
    lathe('body',[(0,0.07),(0.26,0.07),(0.31,0.14),(0.30,0.32),(0.25,0.52),(0.20,0.66),(0.14,0.74),(0,0.76)],mat=M_CAT,seg=20,u_rep=2,v_den=1.5,sy=0.85)
    # chest cream patch
    lathe('chest',[(0,0.22),(0.16,0.22),(0.15,0.42),(0.09,0.55),(0,0.60)],loc=(0,-0.16,0),mat=M_CREAM,seg=14,u_rep=1,v_den=1.5,sx=1.0,sy=0.35)
    # head
    sphere('head',(0,-0.06,0.80),(0.38,0.36,0.34),M_CAT,seg=20,rings=12)
    # muzzle
    sphere('muzzle',(0,-0.215,0.75),(0.20,0.16,0.13),M_CAT,seg=14,rings=8)
    sphere('nose',(0,-0.292,0.795),(0.055,0.035,0.04),M_FISH,seg=10,rings=6)
    # ears (cones)
    for sx in (-1,1):
        lathe('ear',[(0,0),(0.115,0),(0.10,0.06),(0.02,0.24),(0,0.25)],loc=(sx*0.145,-0.02,0.92),mat=M_CAT,seg=12,u_rep=1,v_den=1,rot=(0,sx*radians(16),0))
        lathe('earInner',[(0,0),(0.07,0),(0.05,0.04),(0,0.16)],loc=(sx*0.142,-0.055,0.955),mat=M_LEATHER,seg=10,u_rep=1,v_den=1,rot=(0,sx*radians(16),0))
    # eyes
    for sx in (-1,1):
        sphere('eye',(sx*0.105,-0.228,0.845),(0.095,0.06,0.10),M_CAT_EYE,seg=14,rings=8)
        sphere('pupil',(sx*0.105,-0.258,0.845),(0.028,0.025,0.075),M_BLACK,seg=10,rings=6)
        sphere('glint',(sx*0.105-0.02,-0.271,0.868),(0.018,0.012,0.018),M_WHITE,seg=8,rings=5)
    # whiskers
    for sx in (-1,1):
        for k in range(3):
            tube('whisker',[(sx*0.06,-0.275,0.76+k*0.015),(sx*0.22,-0.29,0.77+k*0.035),(sx*0.34,-0.26,0.77+k*0.05)],0.006,M_WHITE,sides=5)
    # front paws
    for sx in (-1,1):
        sphere('paw',(sx*0.11,-0.26,0.10),(0.12,0.17,0.09),M_CAT,seg=12,rings=8)
    # tail curling around side
    tube('tail',[(0.16,0.16,0.10),(0.32,0.20,0.13),(0.38,0.04,0.14),(0.33,-0.15,0.14),(0.22,-0.25,0.15),(0.15,-0.24,0.20)],0.055,M_CAT,sides=10)
    # red collar + brass bell
    torus('collar',(0,-0.08,0.655),0.165,0.022,M_FISH,axis='Z',seg=20,ring=6)
    box('tag',(0,-0.246,0.585),(.070,.022,.095),M_BRASS,bev=0.010,rot=(radians(-8),0,0))
    finish('roof_cat')

BUILDERS=[build_bar_counter,build_beer_tap_row,build_backbar,build_bar_stool,build_dining_chair,
          lambda:build_dining_table('dining_table',2.2,0.86,0.75),lambda:build_dining_table('dining_table_long',3.4,0.90,0.75),
          build_keg,build_planter_box,build_pendant_lamp,build_wall_lantern,
          lambda:build_back_counter('back_counter',False),lambda:build_back_counter('service_counter',True),build_downspout,
          build_smoker,build_copper_still,build_roof_beer_mug,build_roof_cat,build_roof_firepit_lounge,build_roof_umbrella_set,build_roof_planter_trough]
for fn in BUILDERS: fn()
json.dump(STATS,open(os.path.join(OUT,'components_stats.json'),'w'),indent=1)
print('PART1_DONE',list(STATS.keys()))
