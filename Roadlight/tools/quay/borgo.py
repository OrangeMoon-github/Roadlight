"""Lake Waka hinterland. Distances in metres. Station t runs west along Via Waka (x=-t)."""
from riva import *
import lido, riva, giardino
import facades as joinery
from shapely import LineString, Point, Polygon, box as rect
from shapely import union_all as union, segmentize, constrained_delaunay_triangles


root=Path('assets/borgo')
root.mkdir(exist_ok=True)
rng=random.Random(34911)
# The quay and the main road keep their surveyed elevations. Ease the two shoulders
# into terraces, feathering to the existing valley and leaving the northern inlet intact.
def terraces():
    changes=[]
    for j in range(271,299):
        z=j*10000/999-2912.5
        for i in range(754,789):
            t=7950-i*16000/1599
            r=route(t)
            alpha=ease(26,31,abs(z-r))*ease(-190,-158,z)*(1-ease(28,61,z))*(1-ease(376,402,t))
            if not alpha:continue
            target=2.92*ease(72,139,t)-9.51*ease(176,328,t)
            h=float(heightmap[j,i])
            if abs(target-h)<.001:continue
            heightmap[j,i]=h+alpha*(target-h)
            changes.append([j*1600+i,round(float(heightmap[j,i]),6)])
    # Level the raised quays under the public buildings without moving the shoreline.
    for j in range(272,299):
        for i in range(750,768):
            t=7950-i*16000/1599
            z=j*10000/999-2912.5
            weight=max((1-ease(13,20,abs(t-x)))*(1-ease(17,25,abs(z-k))) for x,k in
                        [(405,-157),(375,-142),(337,-46),(378,-13),(347,21),(318,26),(301,26)])
            if weight and heightmap[j,i]>-7.54:
                heightmap[j,i]+=weight*(-6.59-heightmap[j,i])
                changes.append([j*1600+i,round(float(heightmap[j,i]),6)])
    (root/'grade.json').write_text(json.dumps(changes,separators=(',',':')))
terraces()

def level(t,z):return grade(t,z)+.168-.125*(1-ease(37,69,t))
# Roads follow two different sides of the ridge. The intervening hill is car-free.
# Both side streets turn to follow the crest, then split into short courts.
def line(*pts):return LineString([(-t,z) for t,z in pts])
# A service village by the highway is separated from the port by a planted saddle.
# The headland, north market, ridge and theatre crescent all feed the beacon square.
north=line((37,-96),(57,-96),(94,-111),(129,-119),(164,-115),(193,-125),(208,-135),(220,-129),(263,-112),(282,-113),(311,-119),(336,-122),(361,-121),(377,-126),(407,-137),(429,-162),(444,-193),(445,-217))
south=line((37,22),(61,22),(92,6),(134,-1),(181,-27),(215,-27),(252,-13),(272,-12),(300,-19),(321,-28),(347,-31),(366,-31))
harbour_drive=line((365,-80),(339,-80),(315,-87),(298,-83),(286,-77))
east_drive=line((37,-66),(55,-66),(73,-62),(84,-62))
cross_city=line((94,-111),(86,-93),(84,-62),(102,-49),(142,-56),(179,-77),(219,-80))
ridge=line((208,-135),(205,-108),(219,-80),(222,-54),(215,-37),(215,-27))
coast=line((286,-114),(286,-15))
quay=line((362,-80),(362,-49),(366,-31),(362,-11),(354,1),(331,9),(303,9),(276,5),(251,-13))
cap=line((445,-217),(419,-212),(397,-193),(388,-162),(393,-132))
mill=line((390,-168),(369,-165),(343,-155),(315,-143),(286,-114))
bay=line((354,1),(367,24),(352,52),(322,77),(284,75),(261,56),(254,21),(251,-13))
garden=line((331,9),(333,39),(319,57),(289,55),(267,39),(254,21))
drives=[(north,3.72),(south,3.56),(harbour_drive,4.47),(east_drive,4.11),(cross_city,3.59),
        (ridge,3.68),(coast,4.05),(quay,3.44),(cap,3.31),(mill,3.62),(bay,3.42),(garden,3.08)]
passages=[
 line((363,-80),(363,-108),(367,-124)),
 line((400,-99),(406,-118),(402,-139),(382,-151),(381,-166)),
 line((407,-136),(431,-130),(446,-153),(459,-184),(468,-217),(445,-217)),
 line((432,-131),(413,-111),(400,-100)),line((408,-136),(410,-165),(397,-191)),
 line((410,-165),(427,-160),(447,-154)),line((443,-191),(420,-190),(397,-193)),
 line((402,-115),(381,-124),(371,-139),(350,-151)),
 line((379,-123),(350,-113),(326,-103),(286,-97)),
 line((286,-43),(266,-39),(235,-52),(222,-54)),
 line((255,-69),(254,-55),(245,-47)),line((265,-87),(266,-70)),
 line((216,-71),(222,-70),(275,-70),(286,-77)),
 line((287,-77),(312,-63),(324,-44)),line((337,-80),(350,-62),(361,-61)),
 line((221,-79),(230,-91),(253,-82),(278,-90),(286,-87)),
 line((314,-87),(311,-104)),line((288,-52),(311,-58),(334,-67),(337,-80)),
 line((399,-36),(395,-36),(383,-31),(366,-31)),line((342,-121),(342,-101),(337,-99),(311,-104),(286,-97)),
 line((362,-46),(339,-46),(320,-43),(311,-24)),
 line((260,-111),(268,-94),(286,-97)),line((233,-124),(235,-103),(256,-97),(267,-97)),
 line((362,-45),(377,-44),(394,-44),(395,-36)),line((362,-110),(385,-115),(397,-115)),
 line((396,-36),(392,-13),(383,9),(367,24)),
 line((335,-31),(340,-6),(331,10)),line((362,-26),(348,-16),(326,-6),(297,-2),(284,-15)),
 line((286,-15),(278,6),(287,31),(306,44),(332,39),(355,44)),
 line((315,10),(317,-6),(307,-22)),line((286,32),(258,37)),
 line((276,5),(272,20),(293,27),(295,56),(279,70)),line((333,39),(366,24)),
 line((319,57),(322,77),(303,94)),line((254,21),(231,14),(214,-26)),
 line((205,-109),(188,-92),(163,-88),(150,-60)),
 line((37,-22),(64,-22),(102,-49)),line((84,-62),(65,-45),(52,-22)),
 line((84,-62),(67,-80),(57,-96)),line((205,-108),(225,-120)),
 line((93,6),(98,-16),(137,-24),(161,-57)),line((219,-80),(194,-66),(181,-27))]
def soften(g,r):
    return g.buffer(r,quad_segs=5).buffer(-r,quad_segs=5)
limit=rect(-477,-248,-37,127)
corridor=union([p.buffer(w) for p,w in drives])
limit-=union([rect(-397,-100.02,-365,-59.98),rect(-404,-99.46,-397,-60.54),
              rect(-404,-60.54,-397.32,-33.51)])
# The back of each court has a different setback. Filter slivers before triangulation.
veh=soften(union([p.buffer(w,cap_style='flat') for p,w in drives]+[Point(-377,-126).buffer(8.45),Point(-366,-31).buffer(7.85)]),4.4)
plazas=[rect(-172,-92,-151,-75),rect(-348,-69,-319,-56),rect(-67,-32,-43,-14),
        rect(-352,-133,-322,-114),rect(-392,-47,-371,-24),rect(-418,-149,-394,-125),
        rect(-386,-138,-367,-121),rect(-355,3,-298,23),Point(-413,-189).buffer(8.4),
        Point(-307,57).buffer(9.2),Point(-231,-81).buffer(7.92)]
foot=union([p.buffer(1.586) for p in passages]+[g.buffer(1.49) for g in plazas])
apron=soften(veh.buffer(2.28).union(foot),1.24)
roadbed=veh.intersection(limit)
pavement=apron.intersection(limit)
buildings=[]
def surface(x,z):
    h=level(-x,z)
    return h+(-6.407-h)*ease(390,397,-x)*(1-ease(3,9,abs(z+36)))

# The carriageway is one surveyed area. Continue beyond both cutting planes so a
# flat line cap cannot grow a pavement across an open junction or the turning court.
def tie_ins():
    global veh,roadbed
    entries=[]
    for z,half,outer in [(-96,3.72,4.),(-66,4.11,4.5),(22,3.56,4.5)]:
        entries.append(Polygon([(x,z+s*w) for s in S for x,w in
            ([(-47,half),(-41,half+.045),(-37,outer),(-32,outer)] if s<0 else
             [(-32,outer),(-37,outer),(-41,half+.045),(-47,half)])]))
    # Short shared approach to the covered yard and the mooring lane.
    entries.extend([rect(-47,-26.5,-32,-17.5),rect(-370,-84.47,-362,-75.53)])
    veh=soften(union([veh,*entries]),.91).simplify(.007)
    roadbed=veh & limit

# Paint both paving and trims against the same grade lattice. The previous
# column cut alone stretched a single triangle along the entire north edge.
columns=[i*16000/1599-7950 for i in range(746,795)]
rows=[j*10000/999-2912.5 for j in range(265,307)]
def paint(g,h,c,m,scale=None):
    if g.is_empty:return
    for polygon in shapely.get_parts(g):
        if polygon.area<.00001:continue
        lo,_,hi,_=polygon.bounds
        cuts=[lo]+[x for x in columns if lo+.0001<x<hi-.0001]+[hi]
        for a,b in zip(cuts,cuts[1:]):
            strip=polygon.intersection(rect(a,-248,b,127))
            if strip.area<.00001:continue
            _,bottom,_,top=strip.bounds
            breaks=[bottom]+[z for z in rows if bottom+.0001<z<top-.0001]+[top]
            for u,v in zip(breaks,breaks[1:]):
                chunk=strip if len(breaks)==2 else strip.intersection(rect(a,u,b,v))
                if chunk.area<.00001:continue
                for tri in constrained_delaunay_triangles(chunk).geoms:
                    if tri.area<1.e-7:continue
                    pts=list(tri.exterior.coords)[:3]
                    if not shapely.is_ccw(tri.exterior):pts.reverse()
                    emit([(x,surface(x,z)+(h*scale(x,z) if scale else h),z) for x,z in pts],[[0,2,1]],c,m)

def reveal(edges,lo,hi,c,m,scale=None):
    for edge in shapely.get_parts(edges):
        if edge.length<.001:continue
        v=list(segmentize(edge,1.6).coords)
        for (x,z),(i,k) in zip(v,v[1:]):
            y=surface(x,z);h=surface(i,k)
            a=scale(x,z) if scale else 1.
            b=scale(i,k) if scale else 1.
            face=[(x,y+hi*a,z),(i,h+hi*b,k),(i,h+lo*b,k),(x,y+lo*a,z)]
            quad(*face,c,m)
            quad(*face[::-1],c,m)

# Locate zebra stripes on straight approaches, outside the swept junction area.
# Their same four cut planes control ramp height, tactile paving and lane paint.
zebras=[]
crossings=Polygon()
def place_crossings():
    global crossings
    frames=[]
    for route,width,x,z in [(north,3.72,-404,-136),(north,3.72,-365,-122),
            (south,3.56,-346,-31),(garden,3.08,-332,29),(quay,3.44,-313,9),
            (quay,3.44,-362,-67),(coast,4.05,-286,-66),(harbour_drive,4.47,-350,-80),
            (east_drive,4.11,-50,-66),(cross_city,3.59,-161,-67),(ridge,3.68,-220,-69),
            (mill,3.62,-360,-161),(quay,3.44,-362,-38)]:
        station=route.project(Point(x,z))
        for shift in [0,2,-2,4,-4,6,-6,8,-8,10,-10]:
            d=station+shift
            if d<4 or d>route.length-4:continue
            p=np.array(route.interpolate(d).coords[0])
            f=unit(np.array(route.interpolate(d+2).coords[0])-route.interpolate(d-2).coords[0])
            n=np.array([-f[1],f[0]])
            def frame(l,w):return Polygon([p+f*a+n*b for a,b in [(-l,-w),(l,-w),(l,w),(-l,w)]])
            apron=frame(2.36,width+1.91)
            if not pavement.covers(apron) or not roadbed.covers(frame(2.24,width-.046)):continue
            if (apron&roadbed).difference(frame(2.4,width+.057)).area>.008:continue
            if any(apron.distance(other)<.22 for other in [*facades,*frames,legacy[0]]):continue
            if apron.intersects(rect(-277,-72,-226,-68)):continue
            frames.append(apron)
            zebras.append((p,f,n,width))
            break
    crossings=union(frames)
    print('Crosswalks',len(zebras))

def drop_kerb(g):
    # Keep all matching vertices at the same height on the two sides of each seam.
    def factor(x,z):return 1.
    pieces=[(g,factor)]
    for p,f,n,w in zebras:
        if g.distance(Point(p))>w+2.6:continue
        def ramp(x,z,p=p,f=f,n=n,w=w):
            dx=x-p[0];dz=z-p[1]
            t=abs(dx*f[0]+dz*f[1])
            r=abs(dx*n[0]+dz*n[1])-w
            return max(.19,min(1.,.19+max((t-1.43)/.92,(r-.58)/1.21)*.81))
        clip=Polygon([p+f*a+n*b for a,b in [(-2.35,-w-1.79),(2.35,-w-1.79),(2.35,w+1.79),(-2.35,w+1.79)]])
        remaining=pieces.pop(0)[0]
        pieces.insert(0,(remaining-clip,factor))
        inside=remaining&clip
        if inside.area==0 and inside.length==0:continue
        for a,b in [(-2.35,-1.43),(-1.43,1.43),(1.43,2.35)]:
            band=Polygon([p+f*t+n*r for t,r in [(a,-w-2),(b,-w-2),(b,w+2),(a,w+2)]])
            pieces.append((inside&band,ramp))
    return pieces

def crosswalks():
    begin('PedestrianPriority')
    batch('detail')
    for p,f,n,w in zebras:
        def patch(a,b,u,v,c,h,m):
            pts=[p+f*t+n*r for t,r in [(a,u),(a,v),(b,v),(b,u)]]
            quad(*[(x,surface(x,z)+h,z) for x,z in pts],c,m)
        # Short paint sections follow the changing crossfall without floating at bends.
        for j in range(-5,6):
            v=(w-.72)*j/5.
            for a in [-1.23,0]:patch(a,a+1.23,v-.173,v+.173,'e8deca',.009,0)
        for s in S:
            r=s*(w+.842)
            for j in range(6):
                a=-1.113+j*.372
                # tactile ceramic tiles and studs
                patch(a,a+.364,r-.162,r+.162,'e6b568',.042,10)
                for i in range(4):
                    for k in range(3):
                        x,z=p+f*(a+.054+i*.085)+n*(r-.103+.103*k)
                        cyl(x,surface(x,z)+.047,z,.017,.012,'eec885',10,6)
    save()


def roads():
    place_crossings()
    crosswalks()
    # Buffer once, then intersect with tiles. A tile seam is never a free edge.
    gutter=veh.buffer(.254,quad_segs=4)
    kerb=veh.buffer(.532,quad_segs=4)
    band=veh.buffer(.674,quad_segs=4)
    flags=veh.buffer(2.284,quad_segs=4)
    inner=pavement-flags
    perimeter=(pavement.boundary-limit.boundary)-veh.buffer(.71)
    skirt=inner & perimeter.buffer(.172,quad_segs=3)
    # Recessed courses around building aprons, including the back doors.
    margin=(inner-skirt)&union([g.buffer(.32,quad_segs=3) for g in facades])
    stonework=(inner-skirt)-margin
    patio=stonework & forecourts
    surfaces=[(roadbed,0,'605c61',8),((gutter-veh)&pavement,.012,'827874',18),
              ((kerb-gutter)&pavement,.061,'e4ccab',7),((band-kerb)&pavement,.067,'a38b76',18),
              ((flags-band)&pavement,.067,'cfc0ad',7),(skirt,.067,'bba388',7),
              (margin,.067,'867060',18),(patio,.067,'ccb39a',19),
              (stonework-patio,.067,'af9883',18)]
    edges=[(rim.boundary&limit,lo,hi,'9c8771',0) for rim,lo,hi in
           [(veh,0,.012),(gutter,.012,.061),(kerb,.061,.067)]]
    edges.append((perimeter,-.414,.067,'907661',3))
    for j,(a,b) in enumerate([(-477,-382),(-382,-300),(-300,-208),(-208,-130),(-130,-37)]):
        for s in S:
            bounds=rect(a,-248 if s<0 else -71,b,-71 if s<0 else 127)
            begin('Lanes%d%s'%(j,'N' if s<0 else 'S'))
            batch('walk')
            for j2,(g,h,c,m) in enumerate(surfaces):
                piece=g&bounds
                if j2 not in (1,2,3,4):paint(piece,h,c,m)
                else:
                    for poly,scale in drop_kerb(piece):paint(poly,h,c,m,scale)
            batch('shell')
            for edge,lo,hi,c,m in edges:
                if lo<0:reveal(edge&bounds,lo,hi,c,m)
                else:
                    for poly,scale in drop_kerb(edge&bounds):reveal(poly,lo,hi,c,m,scale)
            save()

# A kit of timber fishermen's houses, shuttered villas and tall glazed machine halls.
# Individual buildings use shared meshes. Their sills, garden walls and yards are site specific.
types={
 'Garda':(9.6,8.7,6.72,'e4b47e',teal,'365768'),
 'Fico':(8.9,7.4,3.66,'e2ceaf','425e5e','995645'),
 'Albaia':(9.65,8.66,6.65,'bc7359','314960','535568'),
 'Mora':(9.21,7.4,3.8,'cf9366',wine,'415965'),
 'Lanterna':(10.5,9,9.48,'d8956f',wine,slate),
 'Bianca':(10.5,9,6.65,'edd3a0',teal,'984e38'),
 'Vetro':(11.8,10.82,6.12,'a85a4b',teal,'314857'),
 'Officina':(12.6,11.94,7.38,'bc795d',ink,'486462'),
 'Fonderia':(14.2,12.13,7.56,'a85949',wine,'3e5363')}
def gable(w,d,h,rise,wall,top,c,name):
    # Folded ridge, boxed eaves, staggered slate courses, flared lower edges.
    a=w*.5+.39
    for s in S:
        end=.014 if s>0 else -d-.014
        v=[(-a,h-.16,end),(a,h-.16,end),(0,h+rise,end)]
        emit(v,[[0,1,2] if s>0 else [2,1,0]],wall,3)
        with at(0,h,end,0 if s>0 else pi):
            joinery.attic(w,rise,c,name)
            for b in S:
                pole((b*a,-.13,.139),(0,rise,.139),.083,cream,0)
        with at(0,h+rise,-d/2,0 if s>0 else pi,0,-atan2(rise+.16,a)):
            l=hypot(rise+.16,a)
            panel(l*.5,0,0,l,.18,d+.96,top,12)
            for j in range(1,round(l/.332)):
                box(j*.332,.095,0,.059,.041,d+.952,top,1)
            for z in [d*.5+.463,-d*.5-.463]:
                panel(l*.5,0,z,l+.12,.29,.132,c,1)
                pole((0,.141,z),(l,.141,z),.034,brass)
    pipe([(0,h+rise+.088,.54),(0,h+rise+.088,-d-.54)],.138,copper)
    joinery.ridge_detail(w,d,h,rise,c)
    x=w*.244
    box(x,h+rise-.88,-d*.74,.846,3.12,.735,'9b5846',3)
    for dy in [.436,.667]:panel(x,h+rise+dy,-d*.74,1.023,.124,.865,stone)
    for s in S:
        with at(x+s*.204,h+rise+.725,-d*.74):
            lathe(0,0,0,[(0,.163),(.249,.12),(.33,.135),(.36,.171),(.414,.167)],copper,1,16)
            cyl(0,.418,0,.129,.013,ink,0,16)
            cyl(0,.121,0,.154,.041,brass,1,16)

def drains(w,d,h,c):
    batch('detail')
    for s in S:
        x=s*(w*.5-.286)
        pipe(spline([(x,.146,.491),(x,.229,.198),(x,.623,.126),(x,h-.753,.126),(x,h-.378,.136),(x+.353*s,h-.17,.185)],3),.076,c)
        for j in np.arange(.51,h-.52,1.42):cyl(x,j,.129,.092,.069,brass,1)
        pipe([(x+s*.588,h-.292,-d-.355),(x+s*.588,h-.292,.251),(x+.332*s,h-.227,.22)],.092,c)
    batch('shell')

def workshop(name,w,d,h,c,top):
    # A clerestory with three asymmetric saw teeth and standing-seam flashings.
    step=d/3.
    joinery.clerestory(w,h,step,c)
    for j in range(3):
        z=-j*step
        with at(0,h,z):
            tilt=atan2(1.851,step)
            with at(0,.955,-step/2,0,-tilt):
                panel(0,0,0,w+.796,.147,hypot(1.851,step)+.37,top,12)
                for x in np.arange(-w/2,w/2,.677):box(x,.069,0,.038,.054,hypot(1.851,step)+.36,ink,1)
            panel(0,1.83,0,w+.837,.216,.236,c,1)
            for k in range(7):
                x=(k-3)*w/7
                window(x,.898,.025,w/7-.463,1.36,c,0)
            for s in S:
                v=[(s*w/2,0,0),(s*w/2,0,-step),(s*w/2,1.828,0)]
                emit(v,[[0,1,2] if s>0 else [2,1,0]],'c08162',3)
    for s in S:
        x=s*w*.34
        window(x,2.544,.081,w*.205,3.594,c,2)
        for i in range(5):box(x,1.245+i*.601,.223,w*.201,.038,.082,ink,1)
        for i in range(4):box(x+(i-1.5)*w*.055,2.51,.224,.044,3.529,.08,ink,1)
        panel(s*(w*.223),2.48,.14,.39,5.11,.41,stone)
    for j in range(13):
        panel((j-6)*.348,2.14,.13,.344,4.18,.19,c,1,.016)
    for s in S:
        for j in range(2):
            with at(1.076*s,1.108+j*1.874,.259,0,0,s*(j*2-1)*.702):box(0,0,0,2.719,.113,.081,oak,5)
        for j in [.23,2.08,4.061]:box(s*1.091,j,.255,2.08,.12,.156,brass,1)
        with at(2.72*s,3.704,.441):lantern(0,0,0,1.05)
        pole((s*2.72,3.777,.094),(s*2.72,3.777,.48),.064,brass)
    panel(0,4.644,.574,5.712,.216,1.547,top,1)
    panel(0,h-.674,.156,w+.12,1.002,.414,c,1)
    for dy in [-.427,.427]:box(0,h-.674+dy,.385,w,.042,.059,brass,1)
    letters(0,h-.674,.391,w*.721,.517,{'Vetro':'V E T R O   •   12','Officina':'O F F I C I N A','Fonderia':'F O N D E R I A'}[name],cream,11,font)
    if name=='Fonderia':
        with at(-w*.331,h+1,-d*.71):
            lathe(0,0,0,[(0,1.12),(1.53,1.11),(1.62,.865),(8.442,.579),(8.619,.742),(9,.738),(9,.506),(8.41,.403)],'a35742',3,36)
            for y in [1.577,4.672,7.946,8.915]:
                cyl(0,y,0,1.024-.029*y,.137,ink,1,28)
            for s in S:cyl(s*.249,4.26,.924,.043,8.135,iron,1)
            for j in range(24):pole((-.24,j*.332+.393,.924),(.24,j*.332+.393,.924),.022,brass)
    else:
        for i in range(2):
            x=.256*w+i*1.166
            lathe(x,h,-d*.746,[(0,.521),(2.172,.438),(2.281,.563),(2.401,.621),(2.794,.483),(2.864,.14)],top,1,20)
            for j in range(4):cyl(x,h+1.69+j*.146,-d*.746,.491,.053,brass,1,18)

def courtyard_house(w,d,h,wall,c,top,name):
    # Narrow plots retain the deep eaves, rain gutters and projecting shop window.
    box(0,h*.5-1,-d/2,w,h+2,d,wall,3,0,True)
    box(0,-.239,-d/2,w+.156,1.201,d+.126,'917469',3)
    for k,a in sides(w,d):
        for s in S:
            x=s*(a/2-.223)
            panel(x,h/2,.069,.274,h,.137,stone)
            for i in np.arange(1,h,.86):box(x,i,.101,.341,.181,.142,cream)
            if k!=0:window(s*a*.226,1.847,.03,1.466,1.811,c,k)
            if h>5:
                window(s*a*.212,4.86,.03,1.422,1.665,c,k+1)
                if k==0 or (k in (1,3) and s>0 and name=='Oliva'):
                    joinery.guard(s*a*.212,3.85,1.723,c)
    drains(w,d,h,c)
    with at(-1.572,0,.061):
        panel(0,1.351,.056,1.63,2.757,.157,c)
        panel(0,.58,.176,1.294,.791,.093,wood,5)
        window(0,1.799,.171,.886,1.272,c,0)
        pole((.56,1.096,.271),(.56,1.478,.323),.053,brass)
        for s in S:panel(.841*s,1.339,.196,.172,2.755,.247,stone)
        arc(0,2.733,.175,.73,.193,.321,cream,0)
        for t in np.linspace(.18,pi-.18,6):
            pole((0,2.691,.246),(.759*cos(t),2.703+.759*sin(t),.241),.021,brass)
    if name in ('Oliva','Cedro'):
        joinery.bay(1.123,1.825,2.382,1.774,c)
    else:
        window(1.123,1.717,.061,2.38,1.913,c,0)
    with at(1.12,3.247,.251):scallop(0,0,0,2.747,c)
    with at(1.114,.494,.393):
        panel(0,0,0,2.652,.311,.47,c,1)
        for j in [-1,0,1]:vine(j*.78,.16,.192,j%2)
    pole((-.407,2.107,0),(-.407,2.107,.649),.039,iron)
    lantern(-.407,2.104,.532,.786)
    for i,k in enumerate([.0,.156]):
        box(0,h-.197+k,-d/2,w+.24+i*.103,.129,d+.255+i*.12,c if i==0 else cream)
    gable(w,d,h,2.357,wall,top,c,name)

def infill():
    # Place only in the remaining short frontages. Check the entire projection
    # and a pedestrian approach, not just the centre of a frontage.
    types.update({'Oliva':(6.32,5.61,6.52,'c78061',teal,'424a54'),
                  'Cedro':(6.19,5.86,3.95,'e7b47e','714442','995846'),
                  'Rame':(6.38,6.09,6.43,'e3c496',ink,'875348')})
    reserves=union([*legacy,*buildings,rect(-72,-34,-38,-11),rect(-396,-112,-364,-48)])
    clear=union([reserves.buffer(1.27),veh.buffer(1.11),pavement.buffer(-.29)])
    shapely.prepare(clear)
    raised=[]
    for path in [north,quay,mill,bay,harbour_drive,coast,garden,cap,ridge,south,*passages]:
        for side in S:
            for offset in np.arange(4,path.length-3,3.2):
                p=path.interpolate(offset)
                if p.x>-214:continue
                direction=unit(np.array(path.interpolate(offset+1).coords[0])-path.interpolate(offset-1).coords[0])
                yaw=atan2(direction[1],-direction[0])+(pi if side>0 else 0)
                a=rot(yaw)[::2,::2]
                d=7.48 if path in (north,quay,mill,bay,harbour_drive,coast,garden,cap,ridge,south) else 3.16
                foot=np.array(p.coords[0])-a@[0,d]
                if foot[0]<-441 or foot[1]<-205 or foot[1]>81:continue
                if min(grade(-foot[0],foot[1]),grade(-foot[0]+5,foot[1]))< -7.11:continue
                g=Polygon(foot+np.array([[-3.3,.681],[3.3,.681],[3.3,-6.25],[-3.3,-6.25]])@a.T)
                if shapely.intersects(clear,g) or any(g.distance(o)<1.3 for o in raised):continue
                if g.intersects(LineString([foot,p.coords[0]])) and reserves.intersects(LineString([foot,p.coords[0]])):continue
                before=len(sites)
                site_at(rng.choice(['Oliva','Rame','Cedro']),-foot[0],foot[1],yaw)
                if len(sites)>before:raised.append(g)
                if len(raised)>=37:return


def prototype(name):
    w,d,h,wall,c,top=types[name]
    if w<7:
        batch("shell")
        courtyard_house(w,d,h,wall,c,top,name)
        save(smooth=True)
        return
    industrial=h>6 and w>11
    batch('shell')
    box(0,h*.5-1,-d*.5,w,h+2,d,wall,3 if name not in ['Mora','Fico','Bianca'] else 0,0,True)
    box(0,-.549,-d*.5,w+.187,1.71,d+.19,'947e71',3)
    for k,a in sides(w,d):
        if k!=0:
            for j in range(1 if industrial else int(h/3)):
                for i in [-1,0,1]:
                    projecting=not industrial and i==0 and k!=2 and name in ['Fico','Albaia'] and j==0
                    if projecting:
                        joinery.bay(0,1.844,1.848,1.792,c)
                    else:
                        window(i*a*.299,(2.718 if industrial else 1.844)+j*3.072,.026,2.33 if industrial else 1.333,3.318 if industrial else 1.813,c,i+k+j)
                    if not industrial and j and i==0:
                        joinery.guard(0,1.844+j*3.072-1.095,1.689,c)
                    if not industrial and j==0 and i==(k+len(name))%3-1 and not projecting:
                        giardino.sill_box(i*a*.299,.774)
        for s in S:
            x=s*(a*.5-.178)
            box(x,h/2,.054,.347,h,.142,stone,0)
            for i in range(1,int(h)):
                box(x,i,.108,.407,.236,.132,cream)
    if industrial:workshop(name,w,d,h,c,top)
    else:
        house_entry(c,list(types).index(name)+4,w)
        for j in range(1,int(h/3)):
            for i in [-1,0,1]:
                window(i*w*.31,1.977+j*3.062,.028,1.516,1.894,c,j+i,i==0)
            box(0,j*3.07+.328,-d/2,w+.38,.144,d+.38,cream)
        drains(w,d,h,c)
        if name in ['Lanterna','Bianca']:
            cornice(w,d,h,c);hip(w,d,h+.142,2.57,top,.477)
        else:gable(w,d,h,2.64 if h<4 else 3.406,wall,top,c,name)
        if name=='Fico':
            with at(0,3.582,.389):scallop(0,0,0,3.11,c)
        elif name in ('Garda','Albaia'):
            for s in S:
                with at(s*min(3.175,w*.5-1.84),3.32,.21):scallop(0,0,0,2.23,c)
    save(smooth=True)

# Manual anchors along named streets. Offset is measured on the normal to the road,
# so that front doors address the bend rather than a fixed world axis.
port_houses=union([rect(-394,-111,-368,-99),rect(-394,-61,-369,-48)])
sites=[]
yards=[]
def site_at(name,t,z,yaw,margin=.48):
    w,d=types[name][:2]
    center=np.array([-t,z])
    m=rot(yaw)[::2,::2]
    def frame(a,b,c,e):return Polygon(center+np.array([[a,c],[b,c],[b,e],[a,e]])@m.T)
    g=frame(-w*.5,w*.5,-d,.46)
    # Four original waterfront properties already stand on the ends of the plaza.
    if g.distance(port_houses)<1.15:return
    if any(g.distance(o)<margin for o in buildings+legacy) or g.distance(corridor)<.6 or g.intersects(veh.buffer(.52)) or (g&pavement).area>4.:
        return
    if min(grade(-x,k) for x,k in g.exterior.coords)<-7.42:return
    y=max(surface(x,k) for x,k in g.exterior.coords)+.114
    sites.append((name,[-t,y,z],yaw))
    buildings.append(g)
    yards.append(frame(-w*.5-.221,w*.5+.221,-d-.22,1.046))

def lots():
    replan()
    # Walk the frontage from each square into the next block. Small lots at the
    # headland and orchard ends leave sightlines across the lake between gardens.
    def frontage(p,side,orders):
        for distance,index,gap in orders:
            point=p.interpolate(distance)
            heading=unit(np.array(p.interpolate(distance+1).coords[0])-p.interpolate(distance-1).coords[0])
            yaw=atan2(heading[1],-heading[0])+(pi if side>0 else 0)
            site_at(list(types)[index],-point.x+sin(yaw)*gap,point.y-cos(yaw)*gap,yaw)
    for kind,t,z,yaw in [(6,311,-127,.26),(6,353,-134,.04),(7,262,-126,.05),
            (8,281,-124,-.14),(6,240,-133,-.45),(3,305,-48,pi),(2,242,-5,pi),
            (5,49,-105,.11),(2,70,-111,.45),(3,78,23,-2.59),(0,48,30,3.09),
            (3,189,-137,.28),(1,134,18,-2.49),(3,168,-9,3.02),(1,99,-124,.37),
            (3,237,39,2.64),(1,272,84,2.96),(3,288,99,2.82),(1,281,112,-2.55),
            (3,234,66,.86),(0,302,85,2.98),(1,362,-18,pi),(2,364,15,-1.54),
            (2,420,-139,.71),(0,396,-122,-2.72),(3,465,-230,.5),(1,421,-235,-.25)]:
        site_at(list(types)[kind],t,z,yaw)
    for path,cycle in [(cap,[2,0,1,5]),(mill,[6,2,7,0]),(bay,[0,1,2,3]),(garden,[3,1,0,2]),
                       (shapely.reverse(north),[5,4,0,2]),(ridge,[3,1,2]),(coast,[0,5,2]),
                       (harbour_drive,[5,2,4]),(south,[1,2,0,5]),(quay,[0,3,2])]:
        for sign in [-1,1]:
            picks=[]
            start=(167 if path is south else 8)+rng.uniform(0,7)
            while start<min(path.length-5,218 if path not in [south,north] else 380):
                picks.append((start,rng.choice(cycle),rng.uniform(6.95,9.43)))
                start+=rng.uniform(12.88,16.06)
            frontage(path,sign,picks)
    infill()
    tie_ins()

legacy=[rect(-169,-84,-155,-72),rect(-397,-100.02,-365,-59.98)]

moves={}
quay_catalog=json.loads(Path('assets/quay/district.json').read_text())
riva_catalog=json.loads(Path('assets/riva/district.json').read_text())
def replan():
    # Keep the identity, interaction nodes, trim and interior of each relocated shop.
    for name,attic,x,z,yaw,w,d in [
        ('boat',7,-378,-20,pi,16,13),('market',4,-405,-155,0,16,13),
        ('book',5,-347,14,pi,14.6,12),('cinema',2,-318,19,pi,17,14),('record',3,-301,19,pi,14,12),('coffee',0,-337,-53,pi,15,12)]:
        y=surface(x,z)+.073
        for key in [name,'attic'+str(attic)]+({'market':['fruit'],'cinema':['rivoli']}.get(name,[])):
            moves[key]=dict(at=[x,y+((11.05 if name=='cinema' else 7.6) if key.startswith('attic') else 0),z],yaw=yaw)
        g=Polygon([np.array([x,z])+rot(yaw)[::2,::2]@[u,v] for u,v in [(-w/2-1,1),(w/2+1,1),(w/2+1,-16),(-w/2-1,-16)]])
        legacy.append(g)
        yards.append(g)
    moves['LakesideInn']=dict(at=[-375,-6.355,-138],yaw=0)
    legacy.append(rect(-385,-148,-365,-134))
    # New addresses for every property formerly fronting the single ascent.
    # Front doors point at a court, stair or nearby lane.
    addresses=[(228, -97, 0.18), (252, -87, -0.28), (343, -90, -0.09), (357, -97, -0.46), (233, -65, 3.16), (245, -65, 3.14), (265, -64, 3.27), (314, -76, 3.41), (302, -62, -1.57), (264, -43, 0.0), (302, -48, -1.57), (313, -43, 0.2), (235, -134, -0.32), (257, -125, -0.25), (419, -175, 0.93), (404, -216, -2.57), (422, -115, 2.35), (431, -147, 1.01), (323, -17, -2.74), (277, -33, -1.57), (229, -41, 0.37), (283, 89, 2.7), (257, 69, 2.1), (299, 84, 3.35), (241, 41, 1.76)]
    addresses.extend([(362,-178,.25),(338,-170,.31),(397,-215,.81),(372,-184,.34),
            (453,-226,.25),(426,-224,-.16),(320,-158,.72),(310,-142,.71),(300,-111,-1.44),
            (335,-39,-3.1),(254,69,1.22),(305,101,-2.89),(247,7,-1.56),(205,-70,-1.37),
            (191,-89,.01),(199,-111,-1.5),(225,-116,-2.93),(213,-146,-.17),(196,-138,.26)])
    uses=[(k,v) for k,v in old.items() if k.startswith(('villa','residence')) and v['at'][0]>-370]
    for t,z,a in addresses:
        if not uses:break
        for dt,dz in sorted(((i,j) for i in range(-8,9,2) for j in range(-8,9,2)),key=lambda p:sum(x*x for x in p)):
            g=Polygon(np.array([-t-dt,z+dz])+np.array([[-5.63,1.75],[5.63,1.75],[5.63,-9.57],[-5.63,-9.57]])@rot(a)[::2,::2].T)
            if g.distance(veh)<1.36 or (g & pavement).area>9 or min(grade(-x,q) for x,q in g.exterior.coords)<-7.4:continue
            if any(g.distance(o)<.66 for o in legacy):continue
            t+=dt;z+=dz;break
        else:continue
        print('address',t,z,a)
        k,v=uses.pop(0)
        pos=np.array(v['at'])
        yaw=v['yaw']
        y=max(surface(x,b) for x,b in g.exterior.coords)+.112
        loc=np.array([-t,y,z])
        moves[k]=dict(at=list(loc),yaw=a)
        for key,b in (old|riva_catalog).items():
            if not key.startswith(('terrace','Oriel','Ivy')):continue
            p=rot(-yaw)@(np.array(b['at'])-pos)
            if abs(p[0])<3.6 and abs(p[2])<1.35 and abs(b['yaw']-yaw)<.001:
                moves[key]=dict(at=list(loc+rot(a)@p),yaw=a)
        legacy.append(g)
    assert not uses and len(moves)==134
    # Move the entire instrument and its rotating armature together, clear of the bend.
    for key in ['Solarium','Ephemeris']:
        p=riva_catalog[key]
        x,y,z=p['at']
        moves[key]=dict(at=[x,y,z-5.84],yaw=p['yaw'])
    legacy[0]=rect(-168.35,-89.45,-155.91,-77.98)
    # The former boulevard was higher here. Seat the portal on both new verges.
    portal=old['ViaWaka']
    x,_,z=portal['at']
    moves['ViaWaka']=dict(at=[x,surface(x,z)+.065,z],yaw=portal['yaw'])

# Each lot has a level sill but its street is graded. Resolve the complete stair
# footprint (including the rail ends) before building the connecting paths.
from dataclasses import dataclass

@dataclass
class Entry:
    x:float
    z:float
    yaw:float
    width:float
    depth:float
    offset:float
    landing:float
    key:str
    def point(self,x,z):
        return (self.x+x*self.cs+z*self.sn,self.z-x*self.sn+z*self.cs)
    def frame(self,a,b,c,d):
        return Polygon([self.point(x,z) for x,z in [(a,c),(a,d),(b,d),(b,c)]])
    def street(self,x,z):
        return surface(*self.point(x,z))+.067
    def __post_init__(self):
        self.cs,self.sn=cos(self.yaw),sin(self.yaw)
        w=self.width/2
        self.body=self.frame(-w,w,-self.depth,.19)
        self.base=self.frame(-w-.171,w+.171,-self.depth-.174,self.landing)
        self.half=1.09 if self.width<7 else (1.835 if self.width>11 else 1.355)
        # Follow the entrance, not the highest rear corner. Only the masonry
        # foundation may be buried on the uphill side, never the shop window.
        self.y=max(self.street(-w,.24)+.055,self.street(w,.24)+.055,
                   self.street(self.offset,self.landing)+.065,
                   self.street(-w,-self.depth)-.50,self.street(w,-self.depth)-.50)
        self.count=0
        for _ in range(9):
            end=self.landing+.306*self.count
            rise=max(.035,self.y-self.street(self.offset,end))
            if rise/(self.count+1)<.166:break
            self.count+=1
        while self.count and self.stair_box().distance(veh)<.76:self.count-=1
        self.end=self.landing+self.count*.306
        self.drop=self.y-self.street(self.offset,self.end)
        self.toe=self.point(self.offset,self.end+.46)
        self.footprint=self.base.union(self.stair_box())
        assert self.footprint.distance(veh)>.23,(self.key,self.x,self.z)
    def stair_box(self):
        a=self.half+.113
        return self.frame(self.offset-a,self.offset+a,self.landing-.05,self.landing+.306*self.count+.09)

entries=[]
facades=[]
doors=[]
def configure_lots():
    # Rehouse the villa that used to overlap the south pier. Complete the
    # winding frontages along the uphill lane, leaving the ridge park open.
    for t,z,a,kind in [(413.03,-106.57,2.439,'Mora'),(261.04,-37.39,-2.745,'Fico'),
        (250.10,-41.98,-2.745,'Mora'),(247.16,-80.63,3.515,'Mora'),
        (236.45,19.21,-2.846,'Fico'),(218.21,-7.4,-1.973,'Mora'),
        (207.53,-142.54,-.062,'Fico'),(199.9,-86.14,-.075,'Mora'),
        (48.1,-58.45,pi,'Garda'),(60.1,-58.45,pi,'Fico'),(48.1,-73.7,0,'Mora'),
        (63.06,-79.88,-2.129,'Fico'),(46,14.45,0,'Fico'),(61.97,13.01,-.476,'Mora'),
        (74.16,-33.39,-.618,'Albaia'),(83.05,-39.71,-.618,'Fico'),(73.25,-24.4,2.524,'Fico'),
        (97.81,-61.34,.625,'Mora'),(114.36,-58.83,-.173,'Fico'),(93.28,-88.64,1.635,'Fico'),
        (138.84,-110.28,3.255,'Fico'),(150.5,-108.94,3.255,'Albaia'),
        (166.38,-61.15,2.625,'Fico'),(189.85,-64.29,5.034,'Mora')]:
        site_at(kind,t,z,a)
    print('SITES',len(sites))
    for name,pos,yaw in sites:
        w,d=types[name][:2]
        e=Entry(pos[0],pos[2],yaw,w,d,-1.572 if w<7 else 0,.908,name)
        entries.append(e)
        pos[1]=e.y
    for k,v in moves.items():
        if not k.startswith('terrace'):continue
        x,y,z=v['at']
        e=Entry(x,z,v['yaw'],10.5,9,0,1.386,k)
        entries.append(e)
        # Move the shell, its oriels, vines and terrace in lockstep.
        for other,loc in moves.items():
            if not other.startswith(('villa','residence','Oriel','Ivy','terrace')):continue
            a,b,c=loc['at']
            if abs(loc['yaw']-e.yaw)<.001 and hypot(a-x,c-z)<3.59:
                loc['at'][1]=b+(e.y-y)
    facades.extend(e.base for e in entries)
    print('FRONTS',len(entries),'stairs',sum(e.count>0 for e in entries),'max rise',
          max(e.drop/(1+e.count) for e in entries))

def stoop(e):
    # Splayed stair cheeks, honed nosing, grooved top course and recessed plinth.
    w,d=e.width,e.depth
    x=e.offset
    a=e.half
    with at(0,0,(e.landing-d-.174)/2):
        base=d+e.landing+.174
        box(0,-.836,0,w+.162,1.468,base-.115,'937967',3)
        panel(0,-.147,0,w+.251,.084,base-.046,'90705a',18,.012)
        panel(0,-.063,0,w+.342,.126,base,'d6bda0',7,.016)
        hit(0,-.099,0,w+.339,.198,base,True)
    n=e.count
    dy=e.drop/(n+1)
    lip=e.landing
    if n:
        for i in range(n):
            z=lip+.306*(i+.5)
            top=-(i+1)*dy
            # Recess the riser behind the tread. Never share a top face.
            panel(x,top-.164,z,2*a-.046,.19,.304,'b39479',18,.009)
            panel(x,top-.037,z+.013,2*a+.029,.074,.328,'dec6a4',7,.012)
            box(x,top-.047,z+.181,2*a-.038,.012,.014,'966947',1)
            for s in S:
                panel(x+s*(a+.049),top-.147,z,.126,.382,.304,'af896e',3,.009)
                panel(x+s*(a+.049),top+.081,z,.159,.086,.324,stone,7,.012)
        length=n*.306+.132
        with at(x,-e.drop*.5,lip+length*.5,0,atan2(e.drop,length)):
            hit(0,-.061,0,a*2,.122,hypot(length,e.drop),True)
        if n>=3:
            for s in S:
                u=x+s*(a+.05)
                for j in [0,n-1]:
                    z=lip+.137+.306*j
                    y=-(1+j)*dy
                    cyl(u,y+.527,z,.037,.874,teal,1,10)
                    cyl(u,y+.166,z,.063,.152,brass,1,10)
                    cyl(u,y+.923,z,.057,.07,brass,1,10)
                pipe([(u,-dy+.841,lip+.033),(u,-dy+.976,lip+.083),
                      (u,-dy+.976,lip+.137),(u,-n*dy+.976,e.end-.169),
                      (u,-n*dy+.952,e.end-.089),(u,-n*dy+.822,e.end-.066)],.043,brass)
                with at(u,-e.drop*.5+.51,lip+length*.5,0,atan2(e.drop,length)):
                    hit(0,0,0,.121,.986,hypot(length,e.drop))
    # Set an iron shoe scraper with inset slats in the stone sill.
    if w<11:
        panel(x,.012,lip-.221,1.342,.024,.351,iron,1,.009)
        for i in range(-7,8):box(x+i*.086,.026,lip-.221,.042,.007,.304,'957759',1)
    if e.key.startswith('terrace'):
        for s in S:
            panel(s*3.94,.112,.974,2.325,.238,.576,teal,1)
            panel(s*3.94,.261,.974,2.379,.092,.64,stone,7)
            box(s*3.94,.317,.974,2.189,.028,.51,walnut,3)
            mesh.info.setdefault('gardens',[]).append([s*3.94,.332,.974])

def homes():
    for name,pos,yaw in sites:
        if name not in manifest:
            begin(name,pos,yaw)
            prototype(name)
        else:
            key='CourtHouse'+str(len(manifest))
            manifest[key]=dict(prototype=name,at=pos,yaw=yaw)
    for start in range(0,len(sites),12):
        begin('Doorsteps'+str(start));batch('shell')
        for e in entries[start:min(start+12,len(sites))]:
            with at(e.x,e.y,e.z,e.yaw):stoop(e)
        save()
    for e in entries[len(sites):]:
        begin(e.key,(e.x,e.y,e.z),e.yaw)
        batch('shell')
        stoop(e)
        save()

def entrance_paths():
    global pavement,forecourts
    configure_lots()
    # Paved through alleys, a loop behind the hillside cottages and a short mews
    # leading around the back of the last villa. No blind isolated pieces.
    shortcuts=[line((279,70),(275,83),(286,93),(290,106),(300,106),(309,91),(303,94)),
        line((261,56),(249,62),(238,65),(227,55),(232,20)),
        line((419,-212),(417,-225),(419,-235)),line((400,-100),(416,-117)),
        line((310,-104),(298,-99),(298,-83)),line((350,-151),(348,-144),(368,-143)),
        line((356,44),(355,33),(349,30),(346,21)),line((286,-43),(286,-31),(260,-36)),
        line((342,-101),(342,-111),(363,-108)),line((366,-31),(353,-45),(340,-46)),
        line((352,-133),(331,-131),(307,-139)),line((215,-27),(219,-12),(229,14))]
    shops=[]
    gardens=[]
    for key,width,depth in [('coffee',15,12),('market',16,13),('cinema',17,14),
            ('book',14.6,12),('boat',16,13),('record',14,12),('LakesideInn',17,9)]:
        v=moves[key]
        x,y,z=v['at']
        u=width*.5
        sign=1 if not v['yaw'] else -1
        g=rect(x-u,z-sign*depth,x+u,z)
        facades.append(g)
        # Do not run pavement under floors. A small bearing under the walls
        # closes gaps around the open front door and the rear service entrance.
        shops.append(g.buffer(-.14,join_style='mitre'))
        gardens.append(rect(x-u-1.22,z-sign*(depth+2.62),x+u+1.22,z+sign*5.92))
        doors.extend([rect(x-1.53,z-sign*(depth+3),x+1.53,z+sign*6.72)])
    doors.append(rect(-372.5,-137.45,-362.72,-134.67))
    obstacles=union([*facades,port_houses,legacy[0],rect(-58.42,-27.5,-51.5,-18.5)])
    forecourts=union([*gardens,*[e.frame(-e.width/2-.52,e.width/2+.52,-.3,e.end+.927) for e in entries]])
    pads=union([*gardens,*[e.base.buffer(.664,join_style='mitre') for e in entries],
                rect(-395,-114,-367,-99),rect(-396,-62,-367,-46),rect(-67,-29,-43,-16)])
    through=union([p.buffer(.984,quad_segs=4) for p in shortcuts])
    streets=union([apron,veh.buffer(2.28),through,*gardens])&limit
    # Start on the stair centre, continue into the nearest public strip, not
    # merely to its rim. The connection has a real width even at acute corners.
    targets=shapely.get_coordinates(segmentize(streets.buffer(-.62).boundary,.99))
    block=obstacles.buffer(.36)
    shapely.prepare(block)
    ways=[]
    for e in entries:
        front=e.point(e.offset,e.end+.51)
        head=np.array([e.sn,e.cs])
        start=e.point(e.offset,e.landing-.2)
        door=LineString([start,front]).buffer(.974,quad_segs=4)
        doors.append(door)
        if streets.contains(Point(front)):continue
        dist=np.linalg.norm(targets-front,axis=1)+np.maximum(0,(front-targets)@head)*1.55
        for j in np.argsort(dist)[:180]:
            end=targets[j]
            if block.intersects(LineString([front,end])):continue
            ways.append(LineString([start,front,end]).buffer(.881,quad_segs=4))
            break
    all_paths=soften(union([streets,pads,*doors,*ways]),.68)
    # Close very narrow grass splinters only, retaining sizeable planting pockets.
    all_paths=union([Polygon(p.exterior,[r for r in p.interiors if Polygon(r).area>3.3])
                     for p in shapely.get_parts(all_paths) if p.area>1])
    pavement=((all_paths.simplify(.012)|veh.buffer(.722))&limit)-union(shops)
    assert roadbed.difference(pavement).area<.01
    print('PAVING',len(shapely.get_parts(pavement)),len(ways),'links')

def stairs():
    begin('Scalinata')
    batch('shell')
    # A stair flight crosses the contour, then the landing gives a view over the harbour.
    for a,b in [(227,231),(233,242),(246,255),(259,266),(269,274)]:
        def h(t):return surface(-t,-70)+.067
        n=round((h(a)-h(b))/.125)
        for j in range(n):
            t=a+(b-a)*j/n
            dx=(b-a)/n
            y=h(t)+.024
            panel(-t-dx/2,y-.113,-70,dx,.226,3.228,'d4c4ad',7,.013)
            box(-t-dx+.058,y+.003,-70,.049,.009,3.226,'a6805a',1)
            for side in S:panel(-t-dx/2,y-.123,-70+1.585*side,dx-.003,.429,.161,'b9a58c',3)
        for side in S:
            z=-70+side*1.495
            for t in np.linspace(a,b,round((b-a)/2.25)+1):
                lathe(-t,h(t),z,[(-.055,.119),(.193,.122),(.22,.067),(.928,.057),(1.025,.085)],teal,1,12)
                cyl(-t,h(t)+.872,z,.08,.078,brass,1)
            pipe(spline([(-a+.11,h(a)+.742,z),(-a+.18,h(a)+.969,z),(-a,h(a)+1.024,z),(-a-.81,h(a+.81)+1.024,z),(-b+.911,h(b-.911)+1.024,z),(-b,h(b)+1.024,z),(-b-.19,h(b)+.953,z),(-b-.15,h(b)+.749,z)],6),.047,brass)
            with at(-(a+b)/2,h((a+b)/2)+.517,z,0,0,atan2(h(a)-h(b),b-a)):
                hit(0,0,0,b-a,1.04,.121)

    save(smooth=True)

# Arcaded garden loggias occupy the former shop pads at the east gateway.
def loggia(key,x,z,yaw,title,c):
    begin(key,(x,.102,z),yaw)
    batch('shell')
    for s in S:
        for i in [-1,0,1]:
            k=i*5.12
            lathe(k,0,3.31*s,[(-.136,.37),(.341,.371),(.438,.288),(.636,.268),(.713,.196),
                (3.131,.173),(3.296,.252),(3.522,.254),(3.694,.316),(4.117,.29)],c,1,16)
            for h,r in [(.647,.304),(3.146,.235),(3.491,.289)]:cyl(k,h,3.31*s,r,.078,brass,1,16)
            hit(k,1.912,3.31*s,.433,3.824,.433)
            with at(k,4.034,0,pi/2):
                arc(0,0,0,3.21,.21,.229,c,1,0,pi,44)
                arc(0,0,0,3.146,.065,.242,brass,1,0,pi,44)
        with at(0,0,s*3.31,0 if s>0 else pi):
            for a in [-2.56,2.56]:
                arc(a,2.661,0,2.395,.19,.205,c,1,.55,pi-.55,26)
                for j in S:
                    pipe(spline([(a+2.54*j,2.904,0),(a+2.12*j,3.438,0),(a+1.49*j,3.908,0),(a+.818*j,3.886,0),(a+.679*j,3.509,0),(a+.874*j,3.461,0)]),.049,brass)
            panel(0,4.16,0,11.652,.384,.449,c,1)
            panel(0,4.62,0,11.61,.737,.367,c,1)
            letters(0,4.602,.209,5.668,.419,title,cream,11,font)
            for y in [4.341,4.973]:box(0,y,.216,11.665,.065,.061,gilt,1)
        for k in [-5.27,5.27]:
            with at(k,0,s*3.31):planted(0,-1.035*s,c)
    for k in range(13):
        a=pi*k/12;b=pi*(k+1)/12
        for j in [-1,1]:
            def pt(side,t):return (5.446*side,4.077+sin(t)*3.334,cos(t)*3.334)
            v=[pt(-1,a),pt(-1,b),pt(1,b),pt(1,a)]
            quad(*(v if j==1 else v[::-1]),'98cbd3',6)
        pole(pt(-1,a),pt(1,a),.053,teal)
    for k in [-5.42,5.42]:
        with at(k,4.063,0,pi/2):
            arc(0,0,0,3.271,.144,.169,brass,1)
            for t in np.linspace(0,pi,11):pole((0,0,0),(cos(t)*3.27,sin(t)*3.27,0),.061,c)
            arc(0,0,0,.857,.157,.245,c,1)
    for x in [-3,0,3]:
        pole((x,4.962,0),(x,7.368,0),.037,brass)
        lantern(x,4.253,0,1.826)
        light(x,3.903,0,5,.78)
    box(0,7.456,0,11.619,.174,.29,brass,1)
    for s in S:
        with at(2.81*s,0,-1.237):
            if s>0:cart(c,'S O L E')
            else:
                bistro(wine)
    save(smooth=True)

fittings=[]
def street_life():
    loggia('Galleria',16.3,-42,-pi/2,'G A L L E R I A',teal)
    loggia('Veranda',-16.4,-48,pi/2,'V E R A N D A',wine)
    # Reuse the old station lots without reintroducing a second commercial centre.
    for key,kind,x,z,yaw in [('Gate0','Garda',-10.4,-6,pi/2),('Gate1','Bianca',14,-78.7,-pi/2),
            ('Gate2','Fico',12,-56,-pi/2),('Gate3','Oliva',-13,-34,pi/2),('Gate4','Oliva',-13,-57.3,pi/2),
            ('Gate5','Albaia',-52,-23,pi/2)]:
        if kind in manifest:manifest[key]=dict(prototype=kind,at=[x,.083,z],yaw=yaw)
    # A portico and two public gardens separate the moving traffic from front doors.
    for key,x,z,a in [('MarineCourt',-386,-33,pi/2),('FoundryCourt',-331,-129,0),('Sundial',-328,17,pi),('Mercato',-398,-151,0),('Springs',-319,53,pi)]:
        if not pavement.contains(Point(x,z)) or veh.distance(Point(x,z))<2.2:continue
        begin(key,(x,surface(x,z)+.073,z),a)
        batch('detail')
        if key=='MarineCourt':cycle_stand()
        elif key=='FoundryCourt':
            for i in range(3):
                crate(-2.11,.315*i,0)
                crate(-1.486,.315*i,0)
            cycle_stand()
        else:bistro(wine if key=='Sundial' else teal)
        for s in S:planted(s*2.252,.215,teal)
        save(smooth=True)

    # Keep plotted kiosks and their planters clear of the new courtyards.
    for key in ['MarineCourt','FoundryCourt','Mercato','Sundial','Springs']:
        if key in manifest:
            x,y,z=manifest[key]['at']
            fittings.append(Point(x,z).buffer(2.75))
    # Every lamp has a lens and a separate emissive core. Only selected corners cast light.
    occupied=union(legacy+buildings+doors+[rect(-405,-102,-364,-58),rect(-44,-74,-36,-58)])
    reserved=fittings
    for j,(p,w) in enumerate(drives):
        begin('LanternRow'+str(j))
        batch('detail')
        for i,d in enumerate(np.arange(10,p.length-5,17.3)):
            pt=np.array(p.interpolate(d).coords[0])
            f=unit(np.array(p.interpolate(d+.6).coords[0])-p.interpolate(d-.6).coords[0])
            normal=np.array([-f[1],f[0]])
            theta=atan2(-f[1],f[0])
            s=(-1)**i
            x,z=pt+normal*(w+1.195)*s
            q=Point(x,z)
            if any(q.distance(other)<4.5 for other,_ in drives if other!=p):continue
            if veh.distance(q)<1.1 or occupied.distance(q)<2 or not pavement.contains(q) or crossings.distance(q)<.74 or any(g.distance(q)<7 for g in reserved):continue
            if any(abs(x-v['at'][0])<1.66 and abs(z-v['at'][2])<6 for k,v in moves.items() if k in quay_catalog):continue
            reserved.append(q)
            with at(x,surface(x,z)+.065,z,theta+s*pi/2):
                streetlight()
                if i%3==0:light(.69,3.881,0,6.38,.761)
            # The grate follows the tangent. Each cast-iron frame spans one gutter.
            x,z=pt+normal*(w+.132)*s
            grate=LineString([(x+k*f[0],z+k*f[1]) for k in (-.39,.39)])
            if veh.distance(grate)<.119:continue
            with at(x,surface(x,z)+.026,z,theta,0,atan2(surface(x+f[0],z+f[1])-surface(x-f[0],z-f[1]),2.)):
                box(0,0,0,.773,.042,.233,ink,1)
                for k in range(-6,7):box(k*.056,.024,0,.019,.026,.226,slate,1)
        save(smooth=True)
    # Enamel blades face approaching traffic. Arrows point along real routes.
    begin('EnamelGuides')
    batch('detail')
    for x,z,yaw,name,sign in [(-47,-70.92,pi/2,'FARO',0),(-67,-105.42,pi/2,'MERCATO',0),
            (-279,-78,pi/2,'PORTO',0),(-291.2,-51,0,'CINEMA',0),(-332,-86.16,pi/2,'FARO',0),
            (-357,-70,pi,'RIVOLI',0),(-396,-135,.38,'HOTEL',1),(-374,-41,0,'MARINA',0)]:
        pt=Point(x,z)
        blade=LineString([(x+s*1.163*cos(yaw),z-s*1.163*sin(yaw)) for s in S])
        if veh.distance(blade)<.19 or veh.distance(pt)<.77 or occupied.distance(pt)<1.3 or any(g.distance(pt)<1.6 for g in reserved):continue
        reserved.append(pt)
        with at(x,surface(x,z)+(.061 if pavement.contains(pt) else -.132),z,yaw):
            lathe(0,0,0,[(-.1,.163),(.06,.188),(.27,.138),(.39,.075),(3.31,.068),(3.38,.14),(3.491,.057)],ink,1,16)
            hit(0,1.481,0,.231,2.963,.231)
            for j in [.18,2.21,3.18]:cyl(0,j,0,.126,.08,brass,1)
            for s in S:
                with at(0,2.743,0,0 if s==1 else pi):
                    panel(0,0,.103,2.251,.663,.122,brass,1,.053)
                    panel(0,0,.171,2.173,.588,.069,teal,1,.029)
                    letters(-.229*s*sign,0,.212,1.416,.275,name,cream,9,font)
                    if not sign:continue
                    for r in S:
                        pole((.71*s*sign,r*.182,.224),(.937*s*sign,0,.224),.026,cream,9)
    save(smooth=True)
    # Painted broken centreline only on vehicle approaches, interrupted at intersections.
    for j,(p,w) in enumerate(drives):
        begin('Waymarks'+str(j))
        batch('shell')
        other=union([g.buffer(k+1.8) for g,k in drives if g!=p])
        for d in np.arange(4,p.length-3,5.6):
            if p.length<65 or other.distance(p.interpolate(d))<2 or crossings.distance(p.interpolate(d))<1.53:continue
            for a,b in [(d-1.,d),(d,d+1.)]:
                v=np.array(p.interpolate(a).coords[0])
                r=np.array(p.interpolate(b).coords[0])
                f=unit(r-v)
                n=np.array([-f[1],f[0]])*.053
                path=[v-n,v+n,r+n,r-n]
                quad(*[(x,surface(x,z)+.014,z) for x,z in path],'e6b875')
        if mesh.groups:save()

def ecotone():
    # Curving garden boundaries and weathered post-and-rail fences dissolve to
    # clumps of saplings, then to the game's original blue-noise forest.
    avoid=union([*legacy,*yards,*buildings,port_houses,pavement,rect(-394,-115,-358,-43),rect(-406,-70,-395,-32)])
    trees=[]
    for j,(x,z,rx,rz) in enumerate([(-435,-207,39,34),(-395,-156,42,43),(-341,-138,46,47),(-260,-132,58,44),
        (-325,-77,45,41),(-252,-68,44,43),(-359,-10,37,44),(-307,19,49,51),(-263,53,43,53),
        (-303,84,47,44),(-198,10,51,68),(-154,-70,63,76),(-119,-17,51,68),(-142,-144,67,39),
        (-71,-35,32,88),(-62,29,32,52),(-208,-127,44,41)]):
        begin('Hedgerow'+str(j))
        batch('detail')
        for i in range(92):
            a=rng.random()*2*pi
            d=rng.random()**.56
            u=x+rx*d*cos(a);v=z+rz*d*sin(a)
            if u>-44 or v< -246 or v>142 or grade(-u,v)<-7.125:continue
            if -210<u and v< -180:continue
            clear=avoid.distance(Point(u,v))
            if clear<2.7 or any((u-x0)**2+(v-z0)**2<43 for x0,z0 in trees):continue
            h=grade(-u,v)
            trees.append((u,v))
            if i%3!=2:
                size=rng.uniform(4.88,8.26)*min(1.13,.69+clear*.044)
                mesh.info.setdefault('grove',[]).append([u,h-.071,v,size,rng.randrange(4)])
                hit(u,h+1.362,v,.296,2.724,.296)
            for k in range(1+(i%4==1)):
                sx=u+rng.uniform(-1.84,1.84);sz=v+rng.uniform(-1.84,1.84)
                mesh.info.setdefault('hedge',[]).append([sx,grade(-sx,sz)-.07,sz,rng.uniform(.68,1.32)])
            if len(mesh.info.get('grove',[]))>=(10 if x>-225 else 7):break
        # Fragments of grazing paddocks follow the actual grade, never across a road.
        for k in range(3):
            a=rng.uniform(-2.84,2.84)
            prev=None
            for i in range(11):
                u=x+rx*.89*cos(a+i*.056)
                v=z+rz*.89*sin(a+i*.056)
                if u>-46 or v< -181 or avoid.distance(Point(u,v))<1.877 or grade(-u,v)<-7.08:
                    prev=None
                    continue
                h=grade(-u,v)
                post=(u,h,v,a-.062+rng.uniform(-.042,.042),.023,rng.uniform(-.054,.054))
                if prev is not None:
                    edge=LineString([(prev[0],prev[2]),(u,v)])
                    if edge.length<.49 or avoid.distance(edge)<.49:
                        prev=None
                if prev is None:
                    pending=post
                else:
                    for joint in ([pending,post] if pending else [post]):
                        with at(*joint):
                            panel(0,.496,0,.144,1.34,.144,oak,5,.014)
                            box(0,1.131,0,.16,.088,.16,iron,1)
                    pending=None
                if prev is not None:
                    start=np.array(prev)
                    end=np.array([u,h,v])
                    along=end-start
                    l=np.linalg.norm(along)
                    for y in [.316,.814]:
                        with at(*((start+end)/2+[0,y,0]),atan2(-along[2],along[0]),0,atan2(along[1],hypot(along[0],along[2]))):
                            box(0,0,0,l+.021,.118,.078,'a07655',5)
                    with at(*((start+end)/2+[0,.491,0]),atan2(-along[2],along[0]),0,atan2(along[1],hypot(along[0],along[2]))):hit(0,0,0,l,1.031,.118)
                prev=(u,h,v)
        save(smooth=True)

def islands():
    # Tree pits fit inside the residual parcels between kerbs. Preserve shop exits
    # and both long sightlines from the pier. All positions are world coordinates.
    lots=union([*legacy,*buildings,*yards,port_houses,rect(-394,-112,-363,-46),rect(-411,-99,-393,-32)])
    voids=rect(-450,-204,-217,82)-union([lots.buffer(1.86),pavement.buffer(.811)])
    deck=union([Point(*v['at'][::2]).buffer(3.91) for k,v in moves.items() if k.startswith('terrace')])
    occupied=[Point(x,z) for v in manifest.values() for x,y,z,*other in v.get('grove',[])]
    trees=[]
    for poly in sorted(shapely.get_parts(voids),key=lambda g:-g.area):
        if poly.area<3.15:continue
        p=shapely.maximum_inscribed_circle(poly,tolerance=.24).coords[0]
        if poly.area>197 or grade(-p[0],p[1])< -7.19:continue
        q=Point(p)
        if deck.contains(q) or any(q.distance(v)<4.7 for v in occupied):continue
        occupied.append(q)
        trees.append(p)
    # Smaller unpaved pockets soften both ends of the stair and fill the inner port.
    for u,v in [(-259,-73.7),(-244,-75),(-226,-75),(-273,-66),(-328,-127),(-409,-119),
            (-393,-112),(-398,-52),(-366,-40),(-293,-30),(-363,-139),(-346,-100)]:
        q=Point(u,v)
        if lots.distance(q)>1.7 and pavement.distance(q)>.58 and all(q.distance(g)>4.32 for g in occupied):
            trees.append((u,v));occupied.append(q)
    begin('InnerGardens')
    batch('detail')
    for j,(x,z) in enumerate(trees):
        y=grade(-x,z)
        mesh.info.setdefault('grove',[]).append([x,y-.05,z,rng.uniform(4.92,7.38),j%4])
        hit(x,y+1.282,z,.37,2.624,.37)
        for i in range(4):
            u=x+1.133*cos(2.48*i+j)
            v=z+1.133*sin(2.48*i+j)
            if pavement.distance(Point(u,v))<.282:continue
            mesh.info.setdefault('hedge',[]).append([u,grade(-u,v)-.054,v,rng.uniform(.52,.831)])
        if j%3==0 and pavement.distance(Point(x,z))>1.69:
            # Curved seat wraps a mature tree. Gaps between boards drain to the bed.
            with at(x,y,z,0,-pi/2):
                for r in [1.03,1.19,1.35]:
                    for i in range(12):arc(0,0,.489,r,.141,.067,wood,5,i*pi/6+.009,(i+1)*pi/6-.009,6)
                for i in range(8):
                    with at(0,0,0,0,0,i*pi/4):
                        box(1.259,0,.396,.52,.102,.084,brass,1)
                        box(1.259,0,.119,.134,.106,.578,teal,1)
                        hit(1.259,0,.237,.45,.95,.526)
    # Painted tree tubs on the broad plazas. Avoid either side of the door axes.
    for x,z in [(-411,-151),(-394,-149),(-386,-130),(-395,-119),(-305,14),(-326,14),
                (-335,-64),(-343,-64),(-393,-32),(-390,-41),(-375,-40),(-114,-66),
                (-324,-130),(-342,-129),(-405,-132),(-339,0),(-316,3),(-234,-85)]:
        pt=Point(x,z)
        if not pavement.contains(pt) or veh.distance(pt)<1.66 or lots.distance(pt)<.845:continue
        if any(pt.distance(g)<3.65 for g in occupied) or union(doors+fittings).distance(pt)<1.41:continue
        y=surface(x,z)+.067
        mesh.info.setdefault('trees',[]).append([x,y,z,rng.uniform(4.31,6.09),rng.randrange(4)])
        hit(x,y+.671,z,.759,1.37,.759)
    print('Inner gardens',len(trees),len(mesh.info.get('trees',[])))
    save(smooth=True)

def furnish():
    # Model the whole horizontal envelope, including the parasols, so moving a
    # lamp or a step at bake time cannot put street furniture in a traffic lane.
    import courts
    opts={'Terrace':(3.1,3.1),'Ice':(3.1,3.1),'Board':(.94,.89),'Racks':(2.48,1.44),
          'Canopy':(5.98,2.91),'Bikeport':(5.98,2.91),'Windowbox':(2.61,.818),
          'Salon':(3.62,1.61),'Pastry':(2.64,1.51),'Stock':(2.61,.682)}
    safe=pavement.buffer(-.079)-union([*doors,*facades,crossings,port_houses,
         veh.buffer(.72),rect(-169,-90,-155,-77),rect(-277,-72.25,-226,-67.75),
         rect(-401,-38.24,-388,-34),rect(-56,-28.11,-51.31,-17.4),
         rect(-385,-136.15,-371,-133.72),rect(-399,-114,-395,-98)])
    safe-=union(fittings).buffer(.659)
    trees=[Point(x,z) for v in manifest.values() for x,y,z,*a in v.get('trees',[])]
    safe-=union(trees).buffer(1.36)
    shapely.prepare(safe)
    claimed=[]
    def fit(kind,x,z,angle=0,radius=1.5):
        w,d=opts[kind]
        delta=np.array([[-w,-d],[w,-d],[w,d],[-w,d]])@rot(angle)[::2,::2].T*.5
        for dx,dz in sorted([(i,j) for i in np.arange(-radius,radius+.01,.5)
                    for j in np.arange(-radius,radius+.01,.5)],key=lambda a:a[0]**2+a[1]**2):
            g=Polygon(delta+[x+dx,z+dz])
            if not safe.contains(g) or any(g.distance(a)<.56 for a in claimed):continue
            heights=[surface(i,j)+.067 for i,j in g.exterior.coords]
            if max(heights)-min(heights)>(.17 if kind=='Windowbox' else .079):continue
            pos=[x+dx,surface(x+dx,z+dz)+.067,z+dz]
            name='Court'+kind
            if name not in manifest:
                begin(name,pos,angle)
                batch('detail')
                courts.kiosk(kind)
                save(smooth=True)
            else:
                extra=dict(prototype=name,at=pos,yaw=angle)
                if 'bloom' in manifest[name]:extra['bloom']=manifest[name]['bloom']
                manifest[name+str(len(claimed))]=extra
            claimed.append(g)
            return True
        return False
    # Fresh bread by the landing, a sheltered bicycle bay for the mill hands,
    # outdoor cafe on both sides of its door, a pair of theatre benches.
    for kind,x,z,a,r in [
            ('Bikeport',-341,-131,0,5),('Canopy',-411,-123,pi,5),
            ('Canopy',-384,-43,pi,4),('Canopy',-58,-31,0,3),
            ('Canopy',-154,-88,pi/2,4),('Bikeport',-318,-64,pi,4),
            ('Terrace',-342,-56,0,1),('Ice',-332.5,-56,.12,1.5),
            ('Terrace',-332,-60,.12,1),('Ice',-342,-60,0,1),
            ('Board',-339.33,-54.16,-2.74,1.5),('Windowbox',-343,-62.68,0,2),
            ('Windowbox',-332,-62.68,0,2),('Pastry',-325,-62,pi,2),
            ('Pastry',-380,-39,pi,3),('Terrace',-374,-31,0,3),
            ('Salon',-379,-23,pi,2),('Racks',-368,-34,pi/2,3),
            ('Racks',-311,16,pi,2),('Salon',-324,16,pi,2),('Salon',-296,16,pi,2),
            ('Windowbox',-308,18,pi,2),('Windowbox',-328,18,pi,2),
            ('Racks',-342,12,pi,2),('Pastry',-352,11,pi,2),
            ('Stock',-348,-129,0,2),('Stock',-324,-132,.11,2),('Stock',-334,-127,0,2),
            ('Windowbox',-381,-135,0,2),('Windowbox',-383,-133,0,2),
            ('Salon',-410,-148,0,2),('Pastry',-399,-145,0,3),('Stock',-414,-155,pi/2,2),
            ('Salon',-426,-183,1.21,3),('Salon',-314,59,pi,3),('Salon',-310,53,0,3),
            ('Salon',-162,-91,0,3),('Windowbox',-158,-76,0,2),
            ('Racks',-55,-16,0,3),('Stock',-52,-30,0,2),
            ('Salon',-391,-117,.41,2),('Racks',-356,-106,1.57,2)]:
        fit(kind,x,z,a,r)
    # Only use one side of a residential gap. Keep a clear through route.
    for j,e in enumerate(entries):
        if j%3==0:continue
        side=(-1)**j
        x,z=e.point(side*(e.width/2+1.02),-e.depth*.41)
        fit('Windowbox' if j%4 else 'Salon',x,z,e.yaw+side*pi/2,.5)
    print('Fitted courts',len(claimed))
    fittings.extend(claimed)

def planting():
    # Cultivate landlocked patches. Follow their *actual* outline instead of
    # dropping rectangular planters across the corners of a tapered street.
    pockets=[]
    old_trees=[Point(x,z) for v in manifest.values() for x,y,z,*a in v.get('grove',[])]
    keep=union([*doors,*fittings,*old_trees,*facades,port_houses,legacy[0],crossings])
    pads=union(facades)
    for section in shapely.get_parts(pavement):
        for ring in section.interiors:
            patch=Polygon(ring)
            if patch.area<2 or patch.area>684 or patch.intersects(pads):continue
            if not limit.contains(patch) or patch.distance(roadbed)<.75:continue
            pockets.append(patch)
    # A stone lip and a mulched strip fold the sidewalk edge down into the
    # planting. Cap height is just below paving so no collision rail is needed.
    pockets.sort(key=lambda g:g.centroid.x)
    seq=random.Random(349)
    for start in range(0,len(pockets),18):
        begin('Parterre'+str(start))
        batch('shell')
        for p in pockets[start:start+18]:
            inset=p.buffer(-.148,quad_segs=3)
            soil=inset.buffer(-.583,quad_segs=3)
            paint(p-inset,.052,'bdab91',7)
            if inset.is_empty:continue
            paint(inset-soil,.031,'80674e',20)
            reveal(inset.boundary,.012,.052,'856942',0)
            if not soil.is_empty:reveal(soil.boundary,-.27,.031,'67533c',20)
            # Scatter just inside this strip rather than on the adjacent paving.
            for arc in shapely.get_parts(p.buffer(-.566,quad_segs=3).boundary):
                if arc.length<1.37:continue
                for i,d in enumerate(np.arange(.56,arc.length-.39,1.29)):
                    pt=arc.interpolate(d)
                    if seq.random()<.42 or keep.distance(pt)<.89:continue
                    x,z=pt.coords[0]
                    size=seq.uniform(.434,.666)
                    mesh.info.setdefault('bloom',[]).append([x,surface(x,z)+.012,z,size])
        if mesh.groups:save()
    print('Edged gardens',len(pockets))
    return giardino.courtside(pockets,keep,surface)

def courtyard_rails(rims):
    # Masonry piers, capstones and ironwork framing the garden side of the
    # main alleys. Set back from the walk, never across a doorway or a path.
    begin('MewsWall')
    batch('detail')
    clear=union([pavement,rims.buffer(.42),giardino.boundary,giardino.greenways,port_houses,*facades,*fittings,*doors,rect(-405,-113,-367,-33)])
    trunks=union([Point(x,z) for v in manifest.values() for x,y,z,*a in v.get('grove',[])])
    built=[]
    for i,e in enumerate(entries):
        if e.width>11:continue
        for s in [(-1)**i,-(-1)**i]:
            x=e.width/2+1.398
            def side(t):return e.point(s*x,t)
            axis=LineString([side(.259),side(-e.depth+.442)])
            if clear.distance(axis)<.28 or trunks.distance(axis)<.87:continue
            if any(g.distance(axis)<1.78 for g in built):continue
            built.append(axis)
            for j in range(4):
                u=.259-j*(e.depth-.183)/3
                y=e.street(x*s,u)
                with at(*world(side(u),y),e.yaw):
                    panel(0,-.018,0,.348,.712,.348,'a66c52',3)
                    panel(0,.358,0,.41,.092,.41,'d6b893',7)
                    lathe(0,.386,0,[(0,.119),(.123,.118),(.174,.066),(.687,.048),(.735,.083),(.778,.043)],teal,1,8)
                    cyl(0,1.139,0,.094,.048,brass,1,10)
                if j:
                    dist=(e.depth-.183)/3
                    h=(prev+y)*.5
                    with at(*world(side(u+dist/2),h),e.yaw+pi/2,0,atan2(y-prev,dist)):
                        box(0,-.11,0,dist,.737,.174,'a4775e',3)
                        panel(0,.263,0,dist,.071,.226,'d5b59a',7)
                        for high in [.369,.864,1.016]:
                            box(0,high,0,dist,.043,.069,teal if high<1 else brass,1)
                        count=round(dist/.233)
                        for k in range(1,count):
                            box(dist*(k/count-.5),.682,0,.027,.654,.027,teal,1)
                        hit(0,.393,0,dist,1.226,.207)
                prev=y
            break
    print('Garden walls',len(built))
    if mesh.groups:save()

def world(p,y):return (p[0],y,p[1])


def check_paving_faces():
    # Check positions *after* packing and rounding. A collision sweep cannot
    # reveal two coplanar finishes competing for the same depth samples.
    for key in manifest:
        if not key.startswith(('Doorsteps','terrace','Pontile')):continue
        with open(dest/(key+'_shell.meshbin'),'rb') as f:
            def read(dtype='<f4'):
                return np.frombuffer(f.read(int.from_bytes(f.read(4),'little')),dtype)
            verts=read().reshape(-1,3)
            normals=read().reshape(-1,3)
            read();read()
            faces=read('<i4').reshape(-1,3)
        tops=verts[faces[normals[faces[:,0],1]>.99999]]
        heights=np.round(tops[:,:,1].mean(axis=1),4)
        for y in ([0.] if key=='Pontile' else np.unique(heights)):
            layer=tops[heights==y]
            tiles=shapely.polygons(layer[:,:,[0,2]])
            covered=union(tiles).area
            # Allow for micrometre rounding along diagonal cuts, never a
            # second tread or a star point laid on top of an uncut square.
            assert shapely.area(tiles).sum()-covered<.0001,(key,y,'overlap')
            if key=='Pontile':assert abs(covered-32*32)<.0001,'incomplete compass'

def check_clearance(removed):
    # Test the very same resolved catalogue (including legacy prototypes) as
    # Quay.build. A thin handrail can miss a sweep down the centre of the road.
    from itertools import product
    cat=quay_catalog|old|riva_catalog|manifest
    signs=np.array(list(product(S,repeat=3)))
    asphalt=roadbed.buffer(-.002)
    shapely.prepare(asphalt)
    violations=[]
    checked=0
    for key,site in cat.items():
        if key in removed or key=='lodge':continue
        t=moves.get(key,site)
        pos=np.array(t['at'])
        basis=rot(t['yaw'])
        for a in cat[site.get('prototype',key)].get('boxes',[]):
            center=pos+basis@a[:3]
            half=np.array(a[12:15])*.5
            if center[0]-np.linalg.norm(half)>-37:continue
            axes=basis@np.array(a[3:12]).reshape(3,3).T
            corners=center+(signs*half)@axes.T
            shape=shapely.MultiPoint(corners[:,::2]).convex_hull
            checked+=1
            if asphalt.intersects(shape):
                violations.append((key,center.round(2).tolist()))
    assert not violations,violations[:10]
    assert len(shapely.get_parts(pavement))==1,'detached pavement'
    for e in entries:
        assert pavement.covers(Point(e.toe).buffer(.365)),(e.key,e.toe)
        assert 0<e.drop/(e.count+1)<.18,(e.key,e.drop)
    # Test the baked triangles too. Vertical faces have no collision boxes,
    # so a spurious seam or curb cap would otherwise be invisible to physics.
    tested=0
    for key,v in manifest.items():
        if not key.startswith(("Lanes","Scalinata","MewsWall","Doorsteps","Parterre","CourtyardIris","SolariaWall","SolariaWalk")):continue
        for group in v['batches']:
            with open(dest/(key+'_'+group+'.meshbin'),'rb') as f:
                def read(dtype):
                    return np.frombuffer(f.read(int.from_bytes(f.read(4),'little')),dtype)
                vertices=read('<f4').reshape(-1,3)
                read('<f4');read('<f4')
                finish=read('<f4').reshape(-1,2)[:,0]
                faces=read('<i4').reshape(-1,3)
            pts=vertices[faces[finish[faces[:,0]]!=8]]
            probes=np.concatenate([pts.reshape(-1,3),pts.mean(axis=1)])
            tested+=len(probes)
            bad=shapely.contains_xy(asphalt,probes[:,0],probes[:,2])
            assert not bad.any(),(key,group,probes[bad][:4])
    print('Clearance OK:',checked,'boxes,',tested,'mesh samples,',len(entries),'connected stoops')


def assemble():
    lots()
    entrance_paths()
    homes()
    roads()
    stairs()
    street_life()
    ecotone()
    islands()
    furnish()
    rims=planting()
    courtyard_rails(rims)
    park_walk=giardino.solaria(surface,pavement,veh,paint,reveal)
    giardino.trim_borders(union([pavement,park_walk,roadbed]))
    lido.hotel()
    riva.court()
    lido.harbour(True)
    riva.marina(False)
    output(park_walk)
def output(park_walk):
    removed=[k for k in old if k.startswith(('boulevard','stop'))]
    check_clearance(removed)
    check_paving_faces()
    (root/'plan.json').write_text(json.dumps(dict(moves=moves,remove=removed,half_widths=[w for p,w in drives],roads=[list(p.coords) for p,w in drives]),separators=(',',':')))
    protected=union([pavement,park_walk,*legacy,*yards,rect(-404,-100,-365,-60),rect(-398,-111,-366,-50),rect(-68,-36,-39,-12)])
    x,z=np.meshgrid(np.arange(-512,0)+.5,np.arange(-272,160)+.5)
    shapely.contains_xy(protected.buffer(1.162),x,z).astype('u1').tofile(root/'paved.bin')
if __name__=='__main__':assemble()
