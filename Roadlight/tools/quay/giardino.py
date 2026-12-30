"""Solaria park, enclosed gardens and street elevations. Coordinates in metres."""
from riva import *
import shapely.ops
import courts
from shapely import Point, Polygon, LineString, box as rect, union_all as union

# Runs end at the centres of gate jambs. The gaps also locate the paths.
outline=[(-174,-87.54),(-174,-80.4),(-162,-73.42),(-156,-70),
         (-151.84,-67.63),(-140,-64.02),(-126,-61.53),(-120,-61.53),
         (-116,-70),(-108,-70),(-104,-74),(-104,-91),(-108,-99),
         (-113,-105),(-122,-106),(-126,-106),(-129,-106),(-134,-97.4),
         (-152,-96.87),(-163,-103),(-174,-103),(-174,-92.3)]
gaps=[3,6,14,21]
boundary=Polygon(outline)
hub=(-138.,-82.)
routes=[
 [(-154.84,-67.03),(-152,-72),(-149,-77),(-144,-81),hub],
 [(-123,-58),(-123,-66),(-125,-72),(-131,-78),hub],
 [(-124,-113),(-124,-100),(-129,-95),(-134,-90),hub],
 [(-157,-82),(-148,-82),hub],
 [(-157,-92),(-151,-91),(-145,-92),(-135,-97),(-125,-99),(-116,-98),
  (-111,-93),(-110,-86),(-112,-81),(-120,-80),(-126,-82),hub],
 [(-129,-76),(-133,-71),(-138,-70),(-143,-71),(-149,-77)],
 [(-172,-87),(-170,-96),(-165,-98),(-156,-97),(-151,-91)]]
def curve(pts):
    return LineString(spline([(x,0,z) for x,z in pts],6)[:,::2])
greenways=union([curve(p).buffer(1.49 if i<4 else 1.118,quad_segs=5) for i,p in enumerate(routes)])
greenways=greenways.union(Point(hub).buffer(6.812,quad_segs=20))

def pier(high):
    if not high:
        # Cast garden newel, with a tapered bronze acorn. Use fewer faces
        # for the low repeated runs than for the park's masonry pillars.
        box(0,.06,0,.376,.49,.376,'a37259',3)
        box(0,.51,0,.145,.572,.145,teal,1)
        box(0,.292,0,.39,.082,.39,stone,7)
        box(0,.746,0,.207,.059,.207,brass,1)
        lathe(0,.769,0,[(0,.102),(.062,.078),(.128,.023)],brass,1,8)
        hit(0,.32,0,.28,1.01,.28)
        return
    k=1.
    panel(0,.125*k-.13,0,k*.665,.25*k+.39,k*.665,'99826e',7)
    panel(0,.684*k,0,.538*k,.956*k,.538*k,'aa6149',3)
    for y,w,d,c in [(.236,.649,.112,stone),(1.125,.616,.104,stone),
                     (1.21,.681,.081,cream),(1.277,.593,.063,teal)]:
        panel(0,y*k,0,w*k,d*k,w*k,c,7 if c!=teal else 1,.016)
    lathe(0,1.298*k,0,[(0,.163*k),(.077*k,.158*k),(.145*k,.088*k),(.233*k,.022*k)],brass,1,10)
    hit(0,.562*k,0,.518*k,1.63*k,.518*k)

def enclosure(points,height,park=False,skip=()):
    # A single elevation for each joint. Tilt each span to meet both sockets.
    for i,(a,b) in enumerate(zip(points,points[1:]+points[:1])):
        if i in skip:continue
        vec=np.subtract(b,a)
        span=np.linalg.norm(vec)
        if span<.1:continue
        yaw=atan2(-vec[1],vec[0])
        count=max(1,round(span/(4.34 if park else 3.74)))
        for j in range(count):
            u=np.array(a)+vec*j/count
            v=np.array(a)+vec*(j+1)/count
            hu,hv=height(*u),height(*v)
            if not park and j==count-1 and (i+1)%len(points) in skip:
                with at(v[0],hv,v[1],yaw):pier(False)
            if not park or j or ((i-1)%len(points) not in skip):
                with at(u[0],hu,u[1],yaw):pier(park)
            x,z=(u+v)*.5
            length=hypot(hv-hu,span/count)
            k=1. if park else .638
            with at(x,(hu+hv)*.5,z,yaw,0,atan2(hv-hu,span/count)):
                box(0,.114*k-.11,0,length,.483*k+.32,.336*k,'ac725a',3)
                panel(0,.372*k,0,length,.106*k,.446*k,'e0c09c',7,.011 if park else 0)
                hit(0,.42*k,0,length,1.39*k,.32*k)
                for y in [.526,1.028,1.135]:
                    box(0,y*k,0,length,.046*k,.091*k,brass if y>1.1 else teal,1)
                n=max(2,round(length/(.253 if park else .318)))
                for r in range(1,n):
                    t=length*(r/n-.5)
                    box(t,.786*k,0,.033,.714*k,.036,teal,1)
                    if r%3==1 and r<n-1:
                        for s in S:
                            with at(t+s*.094*k,.78*k,0,0,0,s*.401):
                                box(0,0,0,.027,.48*k,.041,brass if park else teal,1)

def portal(w,main):
    for s in S:
        x=w*s*.5
        with at(x,0,0):
            panel(0,-.041,0,.88,.861,.868,'97806c',7)
            panel(0,1.366,0,.714,2.093,.722,'b6684d',3)
            for y in [.422,2.246,2.471]:
                panel(0,y,0,.883,.13,.884,stone,7)
            panel(0,2.366,0,.813,.083,.813,teal,1)
            for t in S:
                panel(0,1.316,.367*t,.428,1.248,.067,teal,1)
                with at(0,1.32,.411*t,0,0,pi/4):
                    panel(0,0,0,.244,.244,.043,brass,1)
            lathe(0,2.536,0,[(0,.314),(.139,.236),(.209,.122)],teal,1,16)
            lantern(0,2.741,0,1.41)
            hit(0,1.25,0,.806,3.51,.806)
    if not main:return
    for z in [-.178,.178]:
        for r,c in [(w*.5,teal),(w*.5-.18,brass)]:
            arc(0,2.292,z,r,.088,.091,c,1,.068,pi-.068,48)
        for j in range(15):
            a=.178+j*(pi-.356)/14
            pole(((w*.5-.156)*cos(a),2.292+(w*.5-.156)*sin(a),z),
                 ((w*.5+.04)*cos(a),2.292+(w*.5+.04)*sin(a),z),.024,teal,1,7)
    top=2.292+w*.5
    for s in S:
        arch_y=2.292+sqrt((w*.5)**2-1.011**2)
        pole((s*1.011,arch_y,-.206),(s*1.011,arch_y,.206),.056,brass)
        pole((s*1.011,top-.648,0),(s*1.011,arch_y,0),.041,brass)
    panel(0,top-.923,0,2.693,.684,.21,brass,1,.086)
    for s in S:
        with at(0,top-.923,0,0 if s>0 else pi):
            panel(0,0,.109,2.587,.598,.069,teal,1,.049)
            letters(0,0,.151,2.231,.264,'S O L A R I A',cream,9,font)
    light(0,2.84,0,5.1,.87)

def pool(y,radius,tier,n,rings):
    # A single skin, without a second refracting underside. UV.x stores
    # the tier index. Keep wind and impact relief on a dense radial grid.
    batch('pool')
    v=[(0,y,0)]
    faces=[]
    for j in range(rings):
        r=radius*(j+1)/rings
        for i in range(n):
            a=i*2*pi/n
            v.append((r*cos(a),y,r*sin(a)))
            k=1+j*n+i
            l=1+j*n+(i+1)%n
            faces.append([0,l,k] if not j else [k-n,l-n,l,k])
    emit(v,faces,'ffffff',tier)
    batch('shell')

def basin():
    # Fluted enamel basin and a pair of graded spill bowls.
    lathe(0,0,0,[(-.44,3.398),(.053,3.398),(.141,3.212),(.193,3.046),
         (.453,2.91),(.536,3.022),(.633,3.074),(.728,3.055),(.754,2.858),
         (.705,2.789),(.2,2.682)],'d8b892',7,64)
    for i in range(24):
        with at(0,0,0,i*pi/12):
            panel(0,.37,2.951,.29,.379,.159,teal,1,.038)
            with at(0,.394,3.037,0,0,pi/4):panel(0,0,0,.128,.128,.041,brass,1)
            hit(0,.356,2.944,.782,.726,.406)
    pool(.599,2.793,0,144,51)
    # Inlaid rings read through the rippled surface.
    for r in [1.034,1.118,2.427,2.526]:
        with at(0,.205,0,0,pi/2):arc(0,0,0,r,.043,.014,teal,1,0,2*pi,80)
    for y,r in [(.084,3.37),(.539,3.041),(.692,3.088)]:
        with at(0,y,0,0,pi/2):arc(0,0,0,r,.039,.042,brass,1,0,pi*2,64)
    lathe(0,.49,0,[(0,.913),(.33,.91),(.38,.84),(.483,.582),(1.191,.311),
        (1.683,.27),(2.39,.175),(2.722,.123),(2.821,.052)],teal,1,32)
    hit(0,1.21,0,1.07,2.422,1.07)
    for tier,(y,r) in enumerate([(1.604,1.59),(2.68,.786)],1):
        lathe(0,y,0,[(-.448,.207),(-.371,.47*r),(-.217,.74*r),
                     (-.076,.97*r),(0,r),(.099,r*.988),(.102,.922*r),(-.044,.842*r),(-.149,.566*r)],teal,1,48)
        with at(0,y+.068,0,0,pi/2):arc(0,0,0,r*.979,.051,.048,brass,1,0,2*pi,48)
        pool(y+.066,r*.928,tier,96 if tier==1 else 64,27 if tier==1 else 14)
        for j in range(8):
            with at(0,y,0,j*.25*pi):
                pole((0,.073,.858*r),(0,.076,r+.125),.067,brass)
                # The jet exits horizontally and accelerates towards the lower bowl.
                batch('jets')
                times=np.linspace(0,1.024,24)
                fall=y+.076-(.599 if tier==1 else 1.67)
                pipe([(0,.076-fall*t*t,r+.117+.413*t) for t in times],
                     [.053/(1.+(2.*fall*t/.413)**2)**.21 for t in times],'ffffff',tier,10)
                batch('shell')
    for s in S:
        with at(0,3.394,0,s*pi/4):
            arc(0,0,0,.498,.046,.056,brass,1,0,pi*2,32)
    lathe(0,3.394,0,[(-.176,.03),(-.136,.13),(0,.175),(.136,.13),(.176,.03)],'ffc96b',9,16)
    light(0,3.23,0,4.35,.873)

def solaria(surface,pavement,veh,paint,reveal):
    def ground(x,z):return surface(x,z)+.067
    begin('SolariaWalk')
    paths=greenways-veh.buffer(.774)
    extra=paths-pavement
    side=extra & greenways.boundary.buffer(.175)
    batch('walk')
    paint(side,.067,'deb990',7)
    paint(extra-side,.067,'c9ad8c',19)
    batch('shell')
    reveal(greenways.boundary-pavement,-.314,.067,'9b7964',3)
    save()
    begin('SolariaWall')
    batch('shell')
    enclosure(outline,ground,True,gaps)
    for i in gaps:
        a=outline[i];b=outline[(i+1)%len(outline)]
        x,z=np.mean([a,b],axis=0)
        with at(x,ground(x,z),z,atan2(a[1]-b[1],b[0]-a[0])):
            portal(hypot(a[0]-b[0],a[1]-b[1]),i in [3,14])
    save()
    begin('SolariaFountain',(hub[0],ground(*hub),hub[1]))
    batch('shell')
    basin()
    save(smooth=True)
    begin('SolariaGarden')
    batch('detail')
    rng=random.Random(4624)
    old=[Point(x,z) for site in manifest.values() for x,_,z,*_ in site.get('grove',[])]
    # Place both feet on the apron, facing the fountain. Avoid approach fans.
    seats=[(-121,-82,0),(-115,-96,pi),(-164,-95,pi)]
    for angle in [20,195,228,325]:
        a=angle*pi/180
        x,z=hub[0]+6.1*sin(a),hub[1]+6.1*cos(a)
        assert min(curve(path).distance(Point(x,z)) for path in routes)>2.8
        seats.append((x,z,a+pi))
    for x,z,r in seats:
        with at(x,ground(x,z)-.013,z,r):courts.settee()
    for x,z in [(-144,-84),(-132,-80),(-145,-78),(-131,-86),(-114,-96),(-168,-95)]:
        with at(x,ground(x,z)-.07,z):streetlight()
    plots=boundary.buffer(-.78)-union([pavement,greenways]).buffer(.64)
    for j in range(630):
        x,z=rng.uniform(-174,-104),rng.uniform(-106,-62)
        p=Point(x,z)
        if not plots.contains(p) or any(p.distance(q)<4.68 for q in old):continue
        if x< -150 and -90<z< -75:continue
        old.append(p)
        y=grade(-x,z)
        mesh.info.setdefault('grove',[]).append([x,y-.06,z,rng.uniform(5.71,8.53),j%4])
        hit(x,y+1.345,z,.328,2.69,.328)
    for g in shapely.get_parts(plots):
        if g.area<5:continue
        for edge in shapely.get_parts(g.boundary):
            for d in np.arange(.18,edge.length-.46,1.05):
                x,z=edge.interpolate(d).coords[0]
                if rng.random()>.21:mesh.info.setdefault('bloom',[]).append([x,grade(-x,z)-.01,z,rng.uniform(.69,1.)])
    print('Park area',round(boundary.area),'extra trees',len(mesh.info.get('grove',[])))
    save(smooth=True)
    return paths

def courtside(pockets,keep,surface):
    # Stay just inside planting beds. Leave an open side for maintenance;
    # tiny beds, access routes and steep gaps retain only flowers.
    rng=random.Random(771)
    planted_at=[Point(x,z) for v in manifest.values() for x,_,z,*_ in v.get('grove',[])]
    avoid=union([keep,boundary,rect(-279,-72.4,-225,-67.5)])
    count=0
    initial=len(planted_at)
    beds=0
    rails=[]
    keep_clear=avoid.buffer(.63)
    for start in range(0,len(pockets),26):
        begin('CourtyardIris'+str(start))
        batch('detail')
        for p in pockets[start:start+26]:
            if p.area<8 or p.intersects(boundary):continue
            beds+=1
            core=p.buffer(-.92)-keep_clear
            flowerbed=p.buffer(-.82)
            for j in range(min(5,1+int(p.area/63))):
                if core.area<.7:break
                x,z=shapely.maximum_inscribed_circle(core,tolerance=.19).coords[0]
                q=Point(x,z)
                core-=q.buffer(4.73)
                if any(q.distance(o)<4.414 for o in planted_at):continue
                planted_at.append(q)
                y=grade(-x,z)
                mesh.info.setdefault('grove',[]).append([x,y-.066,z,rng.uniform(4.67,7.14),rng.randrange(4)])
                hit(x,y+1.252,z,.312,2.54,.312)
            for k in range(min(18,round(1.45*p.area**.5))):
                a=p.exterior.interpolate(rng.random(),normalized=True)
                d=shapely.ops.nearest_points(a,flowerbed)[1] if not flowerbed.is_empty else None
                if d is None or avoid.distance(d)<.55:continue
                x,z=d.coords[0]
                if k%4==0:mesh.info.setdefault('hedge',[]).append([x,grade(-x,z)-.057,z,rng.uniform(.71,1.11)])
                else:mesh.info.setdefault('bloom',[]).append([x,grade(-x,z)-.036,z,rng.uniform(.58,.86)])
            if p.area<13:continue
            # Chamfered panels follow the kerb, clipping away existing masonry.
            # Offset the full footprint, including the square corner caps.
            inner=p.buffer(-.334,quad_segs=4)
            safe=p.buffer(-.291)
            for island in shapely.get_parts(inner):
                if island.area<7.2:continue
                # Retain sharp returns. Subdivide long edges so the opening
                # occupies only a short span, never the whole side of a plot.
                rim=island.simplify(.19).exterior
                pts=[]
                for a,b in zip(rim.coords,rim.coords[1:]):
                    length=hypot(b[0]-a[0],b[1]-a[1])
                    for t in np.arange(max(1,round(length/2.75)))/max(1,round(length/2.75)):
                        pt=(a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t)
                        if pts and Point(pt).distance(Point(pts[-1]))<.71:continue
                        pts.append(pt)
                if len(pts)>2 and Point(pts[-1]).distance(Point(pts[0]))<.71:pts.pop()
                n=len(pts)
                if n<3:continue
                spans=[LineString([a,b]) for a,b in zip(pts,pts[1:]+pts[:1])]
                omit={j for j,line in enumerate(spans) if not safe.covers(line) or
                      avoid.distance(line)<.42 or abs(surface(*pts[j])-surface(*pts[(j+1)%n]))>.31*line.length}
                if not omit:
                    omit.add(min(range(n),key=lambda j:abs(spans[j].length-2.08)))
                # No floating single panels or short stubs between openings.
                omit.update([j for j in range(n) if (j-1)%n in omit and (j+1)%n in omit])
                if n-len(omit)<2:continue
                rails.extend(line for j,line in enumerate(spans) if j not in omit)
                enclosure(pts,lambda x,z:surface(x,z)+.016,False,omit)
                count+=1
        if mesh.groups:save()
    print('Garden parcels',beds,'fenced',count,'new trees',len(planted_at)-initial)
    return union(rails)


def trim_borders(paving):
    # Matched to VegetationArt's crown + tip extent including wind sway.
    # Keep all bloom indices stable: Quay selects flower/shrub by index.
    checked=trimmed=0
    for key,site in manifest.items():
        if not key.startswith(('CourtyardIris','InnerGardens','Parterre','Hedgerow','SolariaGarden')):continue
        for kind in ['hedge','bloom']:
            plants=site.get(kind,[])
            for j,plant in enumerate(plants):
                x,y,z,size=plant
                if size<=0:continue
                distance=paving.distance(Point(x,z))
                limit=max(0.,(distance-.072)/1.24)
                if size>limit:
                    plant[3]=limit if limit>=.23 else 0.
                    trimmed+=1
                if plant[3]>0:assert distance>=plant[3]*1.24+.071
                checked+=1
    print('Planted borders',checked,'resized or omitted',trimmed)



def sill_box(x,y):
    # Folded zinc rim, weathered terracotta, copper straps and knee braces.
    old=mesh.kind
    batch('detail')
    with at(x,y,.314):
        panel(0,-.116,0,1.409,.243,.375,'ac6344',0,.046)
        panel(0,-.009,0,1.446,.067,.405,teal,1,.017)
        box(0,.024,0,1.342,.016,.318,'604333')
        for s in S:
            u=.492*s
            box(u,-.121,.19,.068,.244,.021,brass,1)
            box(u,-.253,-.042,.081,.06,.482,teal,1)
            pole((u,-.466,-.265),(u,-.258,.162),.026,teal,1,7)
            pole((u,-.154,.191),(u,-.154,.212),.022,cream,1,8)
        for i in range(5):
            pt=mesh.O+mesh.M@[(i-2)*.256,.015,.033*(i%2)]
            mesh.info.setdefault('bloom',[]).append([*pt,.42 if i%2 else .51])
    batch(old)
