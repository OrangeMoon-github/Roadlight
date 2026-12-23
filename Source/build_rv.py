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
cut(shell,box('Rear',(0,-5.75,1.73),(2.20,.65,2.12),.003))
# Both sides use continuous replaceable wall panels. The runtime subtracts
# only the currently installed doors, glazing and walk-through extensions.
for side in [-1,1]:
    cut(shell,box('LowerSkin',(1.5*side,-.995,1.13),(.50,4.45,.92)))
    cut(shell,box('UpperSkin',(1.5*side,-2.115,2.19),(.50,6.69,1.20)))
for y in (-4.56,2.06):
    for s in (-1,1):
        cut(shell,drum('Arch',(1.392*s,y,.52),.748,.68,dark,r=0))
        # A hollow well with an inboard wall; leave the upper 20 cm clear for jounce.
        box("WheelWell",((1.082 if y>0 else 1.177)*s,y,.893),(.06,1.486,.74),.044,white)
        box("WheelWellTop",(1.29*s,y,1.288),(.50,1.47,.072),.033,white)
        for side in (-1,1):
            box("WheelWellEnd",(1.29*s,y+.721*side,.924),(.49,.052,.711),.024,white)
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
    plug=box("CabPlugR" if s==1 else "CabPlugL",(s*1.494,2.105,2.07),(.114,1.603,1.153),.016,white)
cut(shell,box("RoofOpening",(0,-1.3,2.95),(1.04,1.16,.7),.026))
# Rake the whole cab, including the actual seals and side window apertures.
def rake(y,z):
    return y-.42*max(0,z-1.39)*max(0,min(1,(y-1.23)/1.86))
for obj in list(root.children):
    if obj.type!='MESH' or obj.name.startswith('WheelWell'):continue
    for v in obj.data.vertices:
        x,y,z=obj.location+v.co
        v.co.y=rake(y,z)-obj.location.y
    obj.data.update()
# Keep the cab (including its raked glass opening) when exchanging a coach.
# The removable left wall is filled by variable-width panels at runtime.
def duplicate_mesh(src,name):
    node=src.copy()
    node.data=src.data.copy()
    node.name=name
    bpy.context.collection.objects.link(node)
    return node
tour=duplicate_mesh(shell,"CoachTour")
shell.name="CabShell"
cut(shell,box("SplitCab",(0,-3.87,1.7),(5,10,4)))
cut(tour,box("SplitCoach",(0,6.13,1.7),(5,10,4)))

alpine=duplicate_mesh(tour,"CoachAlpine")
cut(alpine,box("Clerestory",(0,-3.93,2.96),(2.24,2.66,.65)))
# Only the touring body is shown while editing. Both are exported for the game.
alpine.hide_set(True)
amber=finish('Amber',.66)
alloy=finish('Nickel',.52)
lens=finish('Lens',.62)
def line(name,a,b,r,mat):
    a,b=Vector(a),Vector(b)
    part=box(name,(a+b)*.5,(r,r,(a-b).length),r*.35,mat)
    part.rotation_euler=(b-a).to_track_quat('Z','Y').to_euler()
    return part
def hoop(name,x,y,z,ra,rb,depth,mat,start=0,end=2*pi,steps=64):
    pts=[];faces=[]
    for i in range(steps+1):
        t=start+(end-start)*i/steps
        for h,r in ((0,ra),(depth,ra),(depth,rb),(0,rb)):
            pts.append((x+h,y+r*math.cos(t),z+r*math.sin(t)))
        if i:
            for j in range(4):
                n=i*4+j;m=i*4+(j+1)%4
                faces.append((n-4,m-4,m,n))
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(pts,[],faces if depth>0 else [f[::-1] for f in faces])
    mesh.update()
    o=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(o)
    o.parent=root
    mesh.materials.append(mat)
    return bevel(o,.006,2)
# Swept shoulders taper into the cab and tail. The waist remains a planar
# mounting surface; neither shoulder nor rocker crosses the opening envelope.
def sweep(name,side,y0,y1,profile,material):
    pts=[];faces=[]
    count=len(profile)
    for i in range(49):
        t=i/48
        h=math.sin(min(1,min(t,1-t)*5)*pi/2)
        for x,z in profile:
            pts.append((side*(1.46+(x-1.46)*h),y0+(y1-y0)*t,z))
        if i:
            for j in range(count):
                a=i*count+j
                b=i*count+(j+1)%count
                faces.append((a-count,a,b,b-count))
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(pts,[],faces if side==1 else [f[::-1] for f in faces])
    mesh.update()
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    obj.parent=root
    mesh.materials.append(material)
    for face in mesh.polygons:face.use_smooth=True

for s in [-1,1]:
    sweep("Shoulder",s,-5.61,2.37,[(1.47,2.805),(1.552,2.805),(1.578,2.825),(1.584,2.862),(1.572,2.91),(1.54,2.955),(1.495,2.987),(1.427,3.006),(1.397,2.984)],white)
    sweep("Rocker",s,-3.755,1.247,[(1.46,.478),(1.525,.478),(1.562,.506),(1.593,.559),(1.591,.605),(1.573,.644),(1.536,.662),(1.46,.649)],white)
    sweep("RockerLine",s,-3.695,1.184,[(1.54,.523),(1.581,.523),(1.592,.546),(1.546,.546)],trim)
    box("RoofRail",(1.28*s,-1.55,3.06),(.067,7.60,.102),.028,alloy)
    box("Gutter",(1.55*s,-1.721,2.806),(.037,7.49,.025),.009,alloy)
    for y in [-5.37,-2.01,.08,1.98]:
        box("Marker",(1.57*s,y,2.75),(.052,.161,.056),.022,amber)
    for y in [-5.49]:
        box("BodySeam",(s*1.546,y,1.721),(.012,.022,2.15),.004,alloy)
    for y in (-4.56,2.06):
        # The liner covers the inside of the aperture without filling the wheel travel.
        plate=drum("WheelBackplate",(s*(1.127 if y>0 else 1.22),y,.52),.732,.014,dark,r=.002)
        for v in plate.data.vertices:
            v.co.x=min(v.co.x,.096)
        plate.data.update()
        hoop('ArchLiner',s*1.102,y,.52,.722,.748,.457*s,dark,-.10,pi+.10,56)
        hoop('WheelArch',s*1.51,y,.52,.737,.799,.095*s,white,-.07,pi+.07,56)
        hoop('Lip',s*1.55,y,.52,.723,.742,.046*s,trim,-.066,pi+.066,56)
        box('SplashGuard',(s*1.414,y-.711,.348),(.298,.043,.434),.019,dark)
    # Twin wiper arms lie on the sloping windshield.
    line("WiperArm",(s*.99,3.282,1.452),(s*.59,3.197,1.646),.028,dark)
    line("WiperBlade",(s*1.14,3.172,1.707),(s*.087,3.238,1.566),.032,dark)
    box('CabSignal',(1.551*s,2.87,1.302),(.069,.193,.084),.028,amber)
for y in (-3.65,1.35):
    box("RoofVentBase",(0,y,3.034),(1.3,.91,.088),.038,trim)
    box("RoofVent",(0,y,3.128),(1.23,.85,.174),.079,white)
    for j in range(10):
        box("VentSlot",(-.419+j*.093,y+.388,3.12),(.042,.082,.07),.014,alloy)
for s in (-1,1):
    for y in (-4.56,2.06):
        w=empty("Wheel_"+("R" if s==1 else "L")+("F" if y>0 else "B"),(1.41*s,y,.52))
        w.parent=root
        rubber=empty("Rubber_"+("R" if s==1 else "L")+("F" if y>0 else "B"),(0,0,0))
        rubber.parent=w
        drum("Tyre",(0,0,0),.51,.33,dark,rubber,.048)
        # Raised sidewall beads and shoulder grooves.
        for radius in (.364,.439):
            bpy.ops.mesh.primitive_torus_add(major_segments=64,minor_segments=8,major_radius=radius,minor_radius=.006)
            bead=bpy.context.object
            bead.name='Bead'
            bead.parent=rubber
            bead.location=(.164*s,0,0)
            bead.rotation_euler.y=pi/2
            bead.data.materials.append(trim)
        drum("Rim",(.15*s,0,0),.337,.073,alloy,w,.024)
        drum("Inset",(.181*s,0,0),.267,.024,alloy,w,.009)
        drum("Hub",(.197*s,0,0),.114,.031,trim,w)
        for j in range(40):
            t=pi*j/20
            pad=box("Tread",(0,.514*math.cos(t),.514*math.sin(t)),(.278,.012,.059),.005,dark,rubber)
            pad.rotation_euler.x=t
        for j in range(12):
            t=pi*j/6
            drum("HubVent",(.197*s,.244*math.cos(t),.244*math.sin(t)),.035,.012,dark,w,.004)
        for j in range(6):
            t=pi*j/3
            drum("Lug",(.206*s,.155*math.cos(t),.155*math.sin(t)),.022,.026,alloy,w,.005)
    for a,b in [(-5.51,-3.22),(1.23,3.01)]:
        box('BeltSide',(s*1.544,(a+b)/2,1.359),(.024,b-a,.189),.011,belt)
        box('Pinstripe',(s*1.544,(a+b)/2,1.247),(.019,b-a,.016),.007,trim)
    box('RearStop',(s*1.21,-5.738,1.196),(.15,.084,.441),.039,trim)
    box('RearStopLens',(s*1.21,-5.775,1.257),(.115,.045,.252),.02,red)
    box('ReverseLens',(s*1.21,-5.775,1.067),(.115,.045,.086),.02,light)

# Short, sloping scuttle and a continuous front fascia. The windshield
# sill is at 3.25 m and the bumper is the leading edge at 3.62 m.
nose=box('Scuttle',(0,3.219,.96),(3.075,.52,.893),.163,white)
for v in nose.data.vertices:
    t=max(0.,(v.co.y+.055)/.315)
    v.co.x*=1-.022*t
    if v.co.z>.15:v.co.z-=.077*t
nose.data.update()
box('SillSeal',(0,3.254,1.423),(2.639,.052,.055),.022,trim)
box('FrontBand',(0,3.444,1.171),(2.903,.124,.269),.058,belt)
for s in [-1,1]:
    box('Return',(s*1.533,3.142,1.329),(.047,.31,.187),.015,belt).rotation_euler.x=-.149
    box('CornerBand',(s*1.473,3.362,1.278),(.051,.249,.161),.021,belt).rotation_euler.z=s*.571
    box('Bezel',(s*1.034,3.476,1.061),(.679,.129,.339),.064,trim)
    box('Reflector',(s*1.034,3.541,1.061),(.607,.039,.266),.018,alloy)
    box('Headlight',(s*.955,3.556,1.061),(.378,.036,.182),.017,light)
    box('Indicator',(s*1.243,3.56,1.061),(.127,.041,.197),.019,amber)
    box('LampCover',(s*1.034,3.571,1.061),(.627,.047,.279),.023,lens)
    box('FogHousing',(1.047*s,3.599,.635),(.317,.043,.113),.02,dark)
    box('FogGlass',(1.047*s,3.616,.635),(.236,.023,.076),.011,lens)
    box('RoofMarker',(s*1.16,2.643,2.77),(.161,.077,.057),.026,amber)
box('GrilleSurround',(0,3.479,1.038),(1.359,.115,.394),.055,alloy)
box('Grille',(0,3.536,1.038),(1.295,.081,.349),.038,dark)
for j in range(5):
    box('Bar',(0,3.578,.913+.062*j),(1.165+.014*j,.022,.017),.008,trim if j%2 else alloy)
box('Badge',(0,3.587,1.039),(.191,.029,.106),.014,belt)
box('BadgeInset',(0,3.604,1.039),(.104,.015,.025),.007,white)
box('Bumper',(0,3.406,.645),(3.001,.393,.348),.138,trim)
box('LowerIntake',(0,3.596,.696),(1.284,.04,.102),.019,dark)
box('Plate',(0,3.611,.559),(.492,.028,.118),.013,alloy)
box('RearBumper',(0,-5.716,.555),(2.985,.219,.221),.082,trim)
box('BumperLip',(0,-5.827,.584),(2.66,.032,.044),.014,alloy)
box('Underbody',(0,-1.25,.423),(2.29,8.31,.205),.075,trim)
for rear in [True,False]:
    # The hinge pin remains outboard so the side leaf can fold back 180°.
    # All offsets here are in the closed leaf frame, with +Y pointing inwards.
    aperture=1.62 if rear else 1.02
    w=aperture-.014
    pivot=empty('TailDoor' if rear else 'SideDoor',(-.81,-5.837,1.73) if rear else (1.637,0,1.73))
    pivot.parent=root
    pivot.rotation_euler.z=math.radians(-110 if rear else -90)
    door=empty("DoorLeaf",(.007,.137,0))
    door.parent=pivot
    box('DoorPanel',(w/2,0,0),(w,.102,2.106),.022,white,door)
    box('Inlay',(w/2,.051,.115),(w-.149,.022,1.629),.010,white,door)
    box('DoorBand',(w/2,-.052,-.371),(w-.006,.011,.189),.004,belt,door)
    if not rear:box('DoorStripe',(w/2,-.052,-.483),(w-.006,.011,.016),.004,trim,door)
    for side in [-1,1]:
        box('GripSeat',(w-.121,side*.058,-.119),(.108,.018,.323),.008,trim,door)
        for z in [-.24,.002]:
            box('GripFoot',(w-.121,side*.083,z),(.042,.068,.042),.014,alloy,door)
        box('Pull',(w-.121,side*.116,-.119),(.041,.041,.282),.019,amber,door)
    frame=empty("DoorRebate",(-.81,-5.70,1.73) if rear else (1.50,0,1.73))
    frame.parent=root
    frame.rotation_euler.z=0 if rear else pi/2
    for side in [-1,1]:
        x=aperture/2+side*(aperture/2-.009)
        box("Jamb",(x,.066,0),(.055,.032,2.152),.007,white,frame)
        box("Gasket",(x,.05,0),(.043,.012,2.136),.005,dark,frame)
        z=side*1.05
        box("SillSeal",(aperture/2,.066,z),(aperture,.032,.058),.007,alloy,frame)
        box("Gasket",(aperture/2,.05,z),(aperture,.012,.044),.005,dark,frame)
    for z in (-.71,.71):
        box("HingePin",(0,0,z),(.049,.049,.19),.019,chrome,pivot)
        box("Arm",(.043,.049,z),(.114,.106,.066),.012,alloy,pivot)
        box("HingeSeat",(-.055,-.13,z),(.148,.093,.094),.015,trim,frame)
bpy.ops.object.select_all(action='DESELECT')
bpy.context.view_layer.objects.active=root
root.select_set(True)
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath("Source/Camper.blend"))
alpine.hide_set(False)
bpy.ops.export_scene.gltf(filepath=os.path.abspath("Roadlight/assets/Camper.glb"),export_format='GLB',export_yup=True,export_apply=True,export_texcoords=False,export_animations=False)
