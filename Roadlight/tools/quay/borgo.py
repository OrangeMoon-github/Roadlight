"""Lake Waka hinterland. Distances in metres. Station t runs west along Via Waka (x=-t)."""
from riva import *
import lido, riva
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
limit-=union([rect(-397,-100,-365,-60),rect(-404,-99.46,-397,-60.54),
              rect(-404,-60.54,-397.32,-33.51)])
# The back of each court has a different setback. Filter slivers before triangulation.
veh=soften(union([p.buffer(w,cap_style='flat') for p,w in drives]+[Point(-377,-126).buffer(8.45),Point(-366,-31).buffer(7.85)]),4.4)
plazas=[rect(-171,-89,-150,-76),rect(-348,-69,-319,-56),rect(-67,-32,-43,-14),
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

def paint(g,h,c,m):
    if g.is_empty:return
    # Slice at height-sample columns so even the widest squares follow the terrain.
    for polygon in shapely.get_parts(g):
        if polygon.area<.001:continue
        lo,_,hi,_=polygon.bounds
        cuts=[lo]+[x for x in columns if lo+.001<x<hi-.001]+[hi]
        for a,b in zip(cuts,cuts[1:]):
            chunk=polygon.intersection(rect(a,-248,b,127))
            for tri in constrained_delaunay_triangles(chunk).geoms:
                v=np.array(tri.exterior.coords)[:3]
                if not shapely.is_ccw(tri.exterior):v=v[::-1]
                if tri.area<1.e-6:continue
                emit([(x,surface(x,z)+h,z) for x,z in v],[[0,2,1]],c,m)
columns=[i*16000/1599-7950 for i in range(746,795)]
def roads():
    # Continuous rather than overlapping ribbons, including the gutters at each junction.
    for j,(a,b) in enumerate([(-477,-382),(-382,-300),(-300,-208),(-208,-130),(-130,-37)]):
        for s in S:
            bounds=rect(a,-248 if s<0 else -71,b,-71 if s<0 else 127)
            begin('Lanes%d%s'%(j,'N' if s<0 else 'S'))
            batch('walk')
            g=veh.intersection(limit).intersection(bounds)
            paint(g,0,'605c61',8)
            pavement_piece=pavement.intersection(bounds)
            gutter=veh.buffer(.276)
            kerb=veh.buffer(.541)
            paint((gutter-veh)&pavement_piece,.012,'857c76',18)
            paint((kerb-gutter)&pavement_piece,.061,'e6ceae',7)
            paint((veh.buffer(.686)-kerb)&pavement_piece,.067,'ad8f71',18)
            paint((veh.buffer(2.29)-veh.buffer(.686))&pavement_piece,.067,'cec0ad',7)
            paint(pavement_piece-veh.buffer(2.29),.067,'af9682',18)
            batch('shell')
            # Close stepped curb reveals with vertical returns. Subdivide in actual metres
            # to preserve the changing grade through the curves.
            for rim,lo,hi in [(veh,0,.012),(gutter,.012,.061),(kerb,.061,.067)]:
                for edge in shapely.get_parts(rim.boundary.intersection(bounds).intersection(limit)):
                    if edge.length<.01:continue
                    v=list(segmentize(edge,2.).coords)
                    for (x,z),(i,k) in zip(v,v[1:]):
                        y=surface(x,z);h=surface(i,k)
                        face=[(x,y+hi,z),(i,h+hi,k),(i,h+lo,k),(x,y+lo,z)]
                        quad(*face,'a09078')
                        quad(*face[::-1],'a09078')
            for poly in shapely.get_parts(pavement_piece):
                if poly.area<.005:continue
                for ring in [poly.exterior,*poly.interiors]:
                    v=list(segmentize(ring,2.).coords)
                    for (x,z),(i,k) in zip(v,v[1:]):
                        y=surface(x,z)+.066;h=surface(i,k)+.066
                        quad((x,y,z),(i,h,k),(i,h-.49,k),(x,y-.49,z),'927862',3)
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
def gable(w,d,h,rise,wall,top,c):
    # Folded ridge, boxed eaves, staggered slate courses, flared lower edges.
    a=w*.5+.39
    for s in S:
        end=0 if s>0 else -d
        v=[(-a,h-.16,end),(a,h-.16,end),(0,h+rise,end)]
        emit(v,[[0,1,2] if s>0 else [2,1,0]],wall,3)
        with at(0,h,end,0 if s>0 else pi):
            window(0,rise*.32,.03,1.11,rise*.457,c,1)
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
    x=w*.244
    box(x,h+rise-.88,-d*.74,.846,3.12,.735,'9b5846',3)
    for dy in [.436,.667]:panel(x,h+rise+dy,-d*.74,1.023,.124,.865,stone)
    for s in S:lathe(x+s*.204,h+rise+.725,-d*.74,[(0,.163),(.249,.12),(.36,.171),(.414,.167)],copper,3,16)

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
                window(x,.898,.025,w/7-.296,1.36,c,0)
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
            if h>5:window(s*a*.212,4.86,.03,1.422,1.665,c,k+1)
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
    window(1.123,1.717,.061,2.38,1.913,c,0)
    with at(1.12,3.247,.251):scallop(0,0,0,2.747,c)
    with at(1.114,.644,.393):
        panel(0,0,0,2.652,.311,.47,c,1)
        for j in [-1,0,1]:vine(j*.78,.16,.192,j%2)
    pole((-.407,2.107,0),(-.407,2.107,.649),.039,iron)
    lantern(-.407,2.104,.532,.786)
    for i,k in enumerate([.0,.156]):
        box(0,h-.197+k,-d/2,w+.24+i*.103,.129,d+.255+i*.12,c if i==0 else cream)
    gable(w,d,h,2.357,wall,top,c)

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
                    window(i*a*.299,(2.718 if industrial else 1.844)+j*3.072,.026,2.33 if industrial else 1.333,3.318 if industrial else 1.813,c,i+k+j)
        for s in S:
            x=s*(a*.5-.178)
            box(x,h/2,.054,.347,h,.142,stone,0)
            for i in range(1,int(h)):
                box(x,i,.108,.407,.236,.132,cream)
    if industrial:workshop(name,w,d,h,c,top)
    else:
        house_entry(c,list(types).index(name)+4)
        for j in range(1,int(h/3)):
            for i in [-1,0,1]:
                window(i*w*.31,1.977+j*3.062,.028,1.516,1.894,c,j+i,i==0)
            box(0,j*3.07+.328,-d/2,w+.38,.144,d+.38,cream)
        drains(w,d,h,c)
        if name in ['Lanterna','Bianca']:
            cornice(w,d,h,c);hip(w,d,h+.142,2.57,top,.477)
        else:gable(w,d,h,2.64 if h<4 else 3.406,wall,top,c)
        if name in ['Garda','Albaia','Fico']:
            with at(0,3.512,.472):scallop(0,0,0,3.31,c)
    save(smooth=True)

# Manual anchors along named streets. Offset is measured on the normal to the road,
# so that front doors address the bend rather than a fixed world axis.
sites=[]
yards=[]
def site_at(name,t,z,yaw,margin=.48):
    w,d=types[name][:2]
    center=np.array([-t,z])
    m=rot(yaw)[::2,::2]
    def frame(a,b,c,e):return Polygon(center+np.array([[a,c],[b,c],[b,e],[a,e]])@m.T)
    g=frame(-w*.5,w*.5,-d,.46)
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
    print('SITES',len(sites))

legacy=[rect(-169,-84,-155,-72),rect(-397,-100,-365,-60)]

moves={}
quay_catalog=json.loads(Path('assets/quay/district.json').read_text())
riva_catalog=json.loads(Path('assets/riva/district.json').read_text())
def replan():
    # Keep the identity, interaction nodes, trim and interior of each relocated shop.
    for name,attic,x,z,yaw,w,d in [
        ('boat',7,-378,-20,pi,16,13),('market',4,-405,-150,0,16,13),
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

def homes():
    for (name,pos,yaw),g in zip(sites,buildings):
        if name not in manifest:
            begin(name,pos,yaw)
            prototype(name)
        else:
            key='CourtHouse'+str(len(manifest))
            manifest[key]=dict(prototype=name,at=pos,yaw=yaw)
    for start in range(0,len(sites),12):
        begin('Doorsteps'+str(start));batch('shell')
        for name,(x,y,z),yaw in sites[start:start+12]:
            w,d=types[name][:2]
            with at(x,y,z,yaw):
                panel(0,-.08,-d*.5+.33,w+.36,.16,d+1.088,'bfb29b',7)
                hit(0,-.08,-d*.5+.33,w+.36,.16,d+1.088,True)
                dy=y-surface(x+sin(yaw)*2,z+cos(yaw)*2)
                n=max(1,round(dy/.153))
                for j in range(n):
                    panel(0,-.104-j*dy/n,1.012+.31*j,2.926-.077*j,.199,.346,stone,7)
                length=n*.31+.32
                with at(0,-.066-dy*.46,.836+length*.5,0,atan2(dy,length)):
                    hit(0,0,0,2.44,.112,hypot(length,dy),True)
        save()

def entrance_paths():
    global pavement
    # Pick the nearest path visible from the front stoop. Keep driveways off other lots.
    paths=[]
    block=union(legacy+buildings)
    curb=pavement.boundary
    points=shapely.get_coordinates(segmentize(curb,1.6))
    for x,z,yaw in [(p[0],p[2],yaw) for _,p,yaw in sites]+[(v['at'][0],v['at'][2],v['yaw']) for k,v in moves.items() if k.startswith(('terrace','coffee','book','boat','market'))]:
        head=np.array([sin(yaw),cos(yaw)])
        pt=np.array([x,z])+head*1.842
        if pavement.contains(Point(*pt)):continue
        cost=np.linalg.norm(points-pt,axis=1)+np.maximum((pt-points)@head,0)*1.7
        for i in np.argsort(cost)[:72]:
            a=points[i];b=(a+pt)/2+head*.854
            if np.linalg.norm(pt-a)>7:b+=(rng.uniform(-1,1),rng.uniform(-1,1))
            way=LineString([pt,b,a])
            if way.intersects(block):continue
            paths.append(way.buffer(.764,quad_segs=4))
            break
    aprons=[]
    for key,width in [('coffee',15),('market',16),('cinema',17),('book',14.6),('boat',16),('record',14),('LakesideInn',19)]:
        v=moves[key]
        x,y,z=v['at']
        u=width*.5+.74
        sign=1 if not v['yaw'] else -1
        aprons.append(rect(x-u,z-sign*16.4,x+u,z+sign*5.7))
    pavement=(pavement|union(paths+aprons)) & limit

def stairs():
    begin('Scalinata')
    batch('shell')
    # A stair flight crosses the contour, then the landing gives a view over the harbour.
    for a,b in [(223,230),(233,242),(246,255),(259,266),(269,274)]:
        def h(t):return surface(-t,-70)+.067
        n=round((h(a)-h(b))/.125)
        for j in range(n):
            t=a+(b-a)*j/n
            dx=(b-a)/n
            y=h(t)+.024
            panel(-t-dx/2,y-.113,-70,dx+.008,.226,3.228,'d4c4ad',7,.013)
            box(-t-dx+.058,y+.003,-70,.049,.009,3.226,'a6805a',1)
            for side in S:panel(-t-dx/2,y-.123,-70+1.585*side,dx+.029,.429,.161,'b9a58c',3)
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

def street_life():
    loggia('Galleria',16.3,-42,-pi/2,'G A L L E R I A',teal)
    loggia('Veranda',-16.4,-48,pi/2,'V E R A N D A',wine)
    # Reuse the old station lots without reintroducing a second commercial centre.
    for key,kind,x,z,yaw in [('Gate0','Garda',-10.4,-6,pi/2),('Gate1','Bianca',14,-78.7,-pi/2),
            ('Gate2','Fico',12,-56,-pi/2),('Gate3','Oliva',-13,-34,pi/2),('Gate4','Oliva',-13,-57.3,pi/2),
            ('Gate5','Albaia',-52,-23,pi/2)]:
        if kind in manifest:manifest[key]=dict(prototype=kind,at=[x,.083,z],yaw=yaw)
    # A portico and two public gardens separate the moving traffic from front doors.
    for key,x,z,a in [('MarineCourt',-386,-33,pi/2),('FoundryCourt',-331,-129,0),('Sundial',-328,17,pi),('Mercato',-398,-146,0),('Springs',-319,53,pi)]:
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

    # Every lamp has a lens and a separate emissive core. Only selected corners cast light.
    occupied=union(legacy+buildings+[rect(-405,-102,-364,-58),rect(-44,-74,-36,-58)])
    reserved=[]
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
            if veh.distance(q)<1.1 or occupied.distance(q)<2 or not pavement.contains(q) or any(g.distance(q)<7 for g in reserved):continue
            if any(abs(x-v['at'][0])<1.66 and abs(z-v['at'][2])<6 for k,v in moves.items() if k in quay_catalog):continue
            reserved.append(q)
            with at(x,surface(x,z)+.065,z,theta+s*pi/2):
                streetlight()
                if i%3==0:light(.69,3.881,0,6.38,.761)
            # The grate follows the tangent. Each cast-iron frame spans one gutter.
            x,z=pt+normal*(w+.132)*s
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
        if veh.distance(pt)<.77 or occupied.distance(pt)<1.3 or any(g.distance(pt)<1.6 for g in reserved):continue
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
            if p.length<65 or other.distance(p.interpolate(d))<2:continue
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
    avoid=union([*legacy,*yards,*buildings,pavement,rect(-394,-115,-358,-43),rect(-406,-70,-395,-32)])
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
                with at(u,h,v,a-.062+rng.uniform(-.042,.042),.023,rng.uniform(-.054,.054)):
                    panel(0,.496,0,.144,1.34,.144,oak,5,.014)
                    box(0,1.131,0,.16,.088,.16,iron,1)
                if prev is not None:
                    start=np.array(prev)
                    end=np.array([u,h,v])
                    along=end-start
                    l=np.linalg.norm(along)
                    for y in [.316,.814]:
                        with at(*((start+end)/2+[0,y,0]),atan2(-along[2],along[0]),0,atan2(along[1],hypot(along[0],along[2]))):
                            box(0,0,0,l+.021,.118,.078,'a07655',5)
                    with at(*((start+end)/2+[0,.491,0]),atan2(-along[2],along[0])):hit(0,0,0,l,1.031,.118)
                prev=(u,h,v)
        save(smooth=True)

def islands():
    # Tree pits fit inside the residual parcels between kerbs. Preserve shop exits
    # and both long sightlines from the pier. All positions are world coordinates.
    lots=union([*legacy,*buildings,*yards,rect(-394,-112,-363,-46),rect(-411,-99,-393,-32)])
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
    for x,z in [(-411,-146),(-398,-146),(-386,-130),(-395,-119),(-305,14),(-326,14),
                (-335,-64),(-343,-64),(-393,-32),(-390,-41),(-375,-40),(-114,-66),
                (-324,-130),(-342,-129),(-405,-132),(-339,0),(-316,3),(-234,-85)]:
        pt=Point(x,z)
        if not pavement.contains(pt) or veh.distance(pt)<1.66 or lots.distance(pt)<.845:continue
        if any(pt.distance(g)<3.65 for g in occupied):continue
        y=surface(x,z)+.067
        mesh.info.setdefault('trees',[]).append([x,y,z,rng.uniform(4.31,6.09),rng.randrange(4)])
        hit(x,y+.671,z,.759,1.37,.759)
    print('Inner gardens',len(trees),len(mesh.info.get('trees',[])))
    save(smooth=True)

def assemble():
    lots()
    entrance_paths()
    homes()
    roads()
    stairs()
    street_life()
    ecotone()
    islands()
    lido.harbour(True)
    riva.marina(False)
    output()
def output():
    removed=[k for k in old if k.startswith(('boulevard','stop'))]
    (root/'plan.json').write_text(json.dumps(dict(moves=moves,remove=removed,roads=[list(p.coords) for p,w in drives]),separators=(',',':')))
    protected=union([pavement,*legacy,*yards,rect(-404,-100,-365,-60),rect(-398,-111,-366,-50),rect(-68,-36,-39,-12)])
    x,z=np.meshgrid(np.arange(-512,0)+.5,np.arange(-272,160)+.5)
    shapely.contains_xy(protected.buffer(1.162),x,z).astype('u1').tofile(root/'paved.bin')
if __name__=='__main__':assemble()
