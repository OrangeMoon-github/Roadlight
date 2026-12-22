"""Run from the delivery root with blender -b -t 3 -P Source/build_rv.py."""
import bpy, math, os
from mathutils import Vector
from math import pi
bpy.ops.wm.read_factory_settings(use_empty=True)
def finish(name, lightness):
    m=bpy.data.materials.new(name)
    m.diffuse_color=(lightness,lightness,lightness,1)
    m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF')
    p.inputs['Base Color'].default_value=m.diffuse_color
    p.inputs['Roughness'].default_value=.43
    return m
white=finish('Porcelain',.78)
belt=finish('Belt',.47)
dark=finish('Rubber',.077)
trim=finish('Trim',.19)
chrome=finish('Rim',.58)
glass=finish('Glass',.3)
glass.surface_render_method='BLENDED'
glass.node_tree.nodes.get('Principled BSDF').inputs['Alpha'].default_value=.19
light=finish('Lamp',.98)
red=finish('Tail',.25)
def empty(name,pos):
    o=bpy.data.objects.new(name,None)
    bpy.context.collection.objects.link(o)
    o.location=pos
    o.empty_display_size=.14
    return o
root=empty("Camper",(0,0,0))
def apply(o,mod):
    bpy.context.view_layer.objects.active=o
    bpy.ops.object.modifier_apply(modifier=mod.name)
def bevel(o,r,seg=5):
    if r:
        b=o.modifiers.new("Round",'BEVEL')
        b.width=r
        b.segments=seg
        b.use_clamp_overlap=False
        b.harden_normals=True
        b.angle_limit=.56
        apply(o,b)
    for p in o.data.polygons: p.use_smooth=True
    n=o.modifiers.new("Smooth",'WEIGHTED_NORMAL')
    n.keep_sharp=True
    apply(o,n)
    return o
def box(name,loc,size,r=0,mat=white,parent=root):
    bpy.ops.mesh.primitive_cube_add(size=1)
    o=bpy.context.object
    o.name=name
    o.dimensions=size
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    o.parent=parent
    o.location=loc
    o.data.materials.append(mat)
    return bevel(o,r)
def drum(name,loc,rad,depth,mat,parent=root,r=.012):
    bpy.ops.mesh.primitive_cylinder_add(vertices=48,radius=rad,depth=depth,rotation=(0,pi/2,0))
    o=bpy.context.object
    o.name=name
    o.parent=parent
    o.location=loc
    o.data.materials.append(mat)
    return bevel(o,r,4)
def cut(o,tool):
    b=o.modifiers.new("Opening",'BOOLEAN')
    b.operation='DIFFERENCE'
    b.object=tool
    apply(o,b)
    bpy.data.objects.remove(tool,do_unlink=True)
shell=box("Monocoque",(0,-1.25,1.725),(3.10,9.,2.55),.22)
cut(shell,box('Interior',(0,-1.25,1.77),(2.89,8.78,2.18),.115))
cut(shell,box('Rear',(0,-5.75,1.73),(1.62,.65,2.12),.076))
cut(shell,box('Side',(1.55,.51,1.73),(.68,1.02,2.12),.069))
for y in (-4.56,2.06):
    for s in (-1,1):
        cut(shell,drum('Arch',(1.46*s,y,.52),.683,.50,dark,r=0))
        box("WheelWell",(1.36*s,y,.96),(.25,1.23,.46),.088,white)
def window(pos,dims,axis):
    a=list(dims)
    a[axis]=.64
    cut(shell,box('WinCut',pos,a,.145))
    a[axis]=.14
    b=box("WindowSeal",pos,a,.064,trim)
    for i in range(3):
        if axis!=i: a[i]-=.088
    a[axis]=.44
    cut(b,box('Sight',pos,a,.12))
    bevel(b,.006,2)
    a[axis]=.012
    pane=box("Pane",pos,a,.005,glass)
    # Rounded pane corners
    for v in pane.data.vertices:
        indices=[i for i in range(3) if i!=axis]
        for i in indices:
            j=indices[1] if i==indices[0] else indices[0]
            if abs(v.co[i])>a[i]/2-.01 and abs(v.co[j])>a[j]/2-.01:
                v.co[i]-=math.copysign(.033,v.co[i])
window((0,3.19,2.047),(2.74,0,1.23),1)
for s in (-1,1):
    window((s*1.494,2.105,2.07),(0,1.60,1.15),0)
    window((s*1.494,-4.275,2.13),(0,1.94,.88),0)
window((-1.494,.225,2.13),(0,1.49,.88),0)
cut(shell,box("RoofOpening",(0,-1.3,2.95),(1.04,1.16,.7),.026))
for sign in [-1,1]:
    box("RoofRail",(1.28*sign,-1.25,3.06),(.088,8.15,.125),.03,trim)
    for offset in range(8):
        box("Marker",(1.55*sign,2.68-offset*1.1,2.72),(.05,.15,.064),.02,light)
    box("MirrorStem",(1.68*sign,2.61,1.79),(.55,.066,.06),.018,trim)
    box("Mirror",(1.93*sign,2.61,1.97),(.26,.14,.43),.063,trim)
    box("MirrorGlass",(1.93*sign,2.54,1.97),(.2,.024,.35),.01,chrome)
bevel(shell,.009,3)
for s in (-1,1):
    for y in (-4.56,2.06):
        w=empty("Wheel_"+("R" if s==1 else "L")+("F" if y>0 else "B"),(1.41*s,y,.52))
        w.parent=root
        drum("Tyre",(0,0,0),.52,.33,dark,w,.061)
        drum("Rim",(.15*s,0,0),.335,.073,chrome,w,.024)
        drum("Inset",(.181*s,0,0),.266,.024,trim,w,.009)
        drum("Hub",(.197*s,0,0),.136,.031,white,w)
        for j in range(32):
            t=pi*j/16
            pad=box("Tread",(0,.514*math.cos(t),.514*math.sin(t)),(.245,.019,.062),.007,dark,w)
            pad.rotation_euler.x=t
        for j in range(6):
            t=pi*j/3
            drum("Lug",(.206*s,.195*math.cos(t),.195*math.sin(t)),.017,.018,chrome,w,.005)
    for a,b in ([(-5.51,-.01),(1.03,3.01)] if s==1 else [(-5.51,3.01)]):
        box('BeltSide',(s*1.544,(a+b)/2,1.36),(.024,b-a,.317),.011,belt)
        box('Pinstripe',(s*1.544,(a+b)/2,1.164),(.019,b-a,.038),.008,trim)
    box('RearStop',(s*1.21,-5.738,1.196),(.15,.084,.441),.039,trim)
    box('RearStopLens',(s*1.21,-5.775,1.257),(.115,.045,.252),.02,red)
    box('ReverseLens',(s*1.21,-5.775,1.067),(.115,.045,.086),.02,light)
    box('RoofMarker',(s*1.22,3.21,2.792),(.148,.069,.065),.031,light)
box('Nose',(0,3.235,1.143),(2.82,.09,.317),.043,belt)
box('Grille',(0,3.278,1.143),(.96,.055,.21),.027,trim)
for h in (1.09,1.145,1.2):
    box('Bar',(0,3.306,h),(.836,.018,.017),.007,chrome)
for s in (-1,1):
    box('Bezel',(1.1*s,3.274,1.143),(.378,.093,.264),.044,dark)
    box('Headlight',(1.1*s,3.32,1.143),(.296,.045,.196),.022,light)
    box('Bumper',(0,4.46*s-1.25,.626),(2.98,.199,.224),.095,trim)
    box('BumperLip',(0,4.555*s-1.25,.65),(2.68,.051,.06),.024,chrome)
box('Underbody',(0,-1.25,.423),(2.29,8.31,.205),.075,trim)
for rear in [True,False]:
    w=1.596 if rear else 1.003
    door=empty('TailDoor' if rear else 'SideDoor',(-.81,-5.84,1.73) if rear else (1.641,0,1.73))
    door.parent=root
    door.rotation_euler.z=math.radians(-110 if rear else -87)
    box('DoorPanel',(w/2,0,0),(w,.099,2.081),.046,white,door)
    box('Inlay',(w/2,.05,.115),(w-.149,.026,1.629),.012,chrome,door)
    box('DoorBand',(w/2,-.046,-.587),(w-.036,.027,.317),.012,belt,door)
    box('Pull',(w-.128,-.074,-.13),(.064,.057,.251),.026,trim,door)
    for z in (-.71,.71):
        box('Hinge',(0,.05,z),(.095,.166,.17),.029,chrome,door)
bpy.ops.object.select_all(action='DESELECT')
bpy.context.view_layer.objects.active=root
root.select_set(True)
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath("Source/Camper.blend"))
bpy.ops.export_scene.gltf(filepath=os.path.abspath("Roadlight/assets/Camper.glb"),export_format='GLB',export_yup=True,export_apply=True,export_texcoords=False,export_animations=False)
