"""Shared street fittings for Borgo. Model centres are at the top of the paving."""
from riva import *

def settee():
    # Steam-bent back, split slats, rolled cast iron end frames and brass rivets.
    for j in range(6):
        t=(j-2.5)*.093
        with at(0,.464+.29*t*t,t,0,-.58*t):
            panel(0,0,0,2.16,.064,.084,wood if j%2 else 'a66039',5,.012)
            for x in [-.887,.887]:cyl(x,.032,0,.011,.005,brass,1,7)
    for j in range(4):
        with at(0,.683+j*.106,-.268-j*.021,0,-.196):
            panel(0,0,0,2.163,.085,.058,oak if j==2 else wood,5,.013)
            for x in [-.887,.887]:pole((x,0,.022),(x,0,.033),.011,brass,1,7)
    for x in [-.887,.887]:
        for s in S:
            lathe(x,0,.217*s,[(-.035,.089),(.067,.089),(.099,.049),(.246,.041)],teal,1,10)
            pipe(spline([(x,.229,.218*s),(x,.36,.166*s),(x,.405,0),(x,.428,-s*.279)],4),.035,ink,1,7)
        pipe(spline([(x,.411,.219),(x,.622,.222),(x,.701,.128),
            (x,.696,-.211),(x,.567,-.261),(x,.407,-.28)],4),.029,teal,1,7)
        pole((x,.41,-.256),(x,1.055,-.383),.035,teal,1,7)
        with at(x,.695,-.031):panel(0,0,0,.084,.053,.371,wood,5,.021)
    hit(0,.42,-.038,2.15,.84,.64)

def shelter(bikes):
    # Fully open loggia. Curved zinc canopy with standing seams and a glazed
    # centre strip, paired corbels and a length of downpipe inside each jamb.
    panel(0,-.13,0,5.62,.298,2.711,'bdac97',7,.049)
    hit(0,-.13,0,5.62,.298,2.711,True)
    for s in S:
        x=s*2.463
        for j in S:
            z=j*1.011
            lathe(x,.021,z,[(0,.184),(.13,.18),(.18,.143),(.49,.118),(.533,.076),
                (2.444,.066),(2.519,.124),(2.672,.141)],teal,1,12)
            for y,r in [(.15,.183),(.52,.128),(2.473,.116),(2.627,.153)]:cyl(x,y,z,r,.047,brass,1,12)
            hit(x,1.352,z,.238,2.694,.238)
            pipe(spline([(x,1.986,z),(x-.089*s,2.224,z),(x-.438*s,2.561,z),(x-.785*s,2.627,z)]),.039,teal)
        with at(x,2.652,0,pi/2):
            panel(0,0,0,2.69,.152,.137,teal,1)
            for a in np.arange(.33,2.89,.311):
                pole((0,0,0),(cos(a)*1.354,sin(a)*.714,0),.019,brass,1,6)
        panel(0,2.674,s*1.176,5.795,.209,.194,teal,1)
        box(0,2.646,s*1.28,5.797,.024,.029,brass,1)
        with at(s*1.29,2.117,.584):
            lantern(0,0,0,.994)
            pole((0,.489,0),(0,1.196,0),.035,brass)
    for j in range(14):
        x=(j-6.5)*.41
        def point(a,x):return (x,2.74+.729*sin(a),1.366*cos(a))
        for a in range(14):
            u,v=pi*a/14,pi*(a+1)/14
            verts=[point(u,x-.206),point(v,x-.206),point(v,x+.206),point(u,x+.206)]
            for r in S:quad(*verts[::r],sky if 5<=a<=8 else '356461',6 if 5<=a<=8 else 15)
        if j%2==0 or j in [1,13]:
            pipe([point(a,x) for a in np.linspace(0,pi,23)],.028,brass if j in [0,13] else iron,1,7)
    with at(0,.021,0):
        for s in S:
            with at(1.244*s,0,-.196):
                if bikes:cycle_stand()
                else:settee()
        for x in [-2.13,0,2.13]:
            pole((x,.062,-1.108),(x,1.036,-1.108),.048,teal)
        for y in [.198,.258,1.055]:panel(0,y,-1.108,4.919,.063,.086,brass if y>1 else teal,1)
        hit(0,.569,-1.108,4.88,1.04,.122)

def parterre(length):
    # Layered masonry coping, timber inset, ceramic end caps. The shrub and
    # flower anchors are transformed into the same local space as the box.
    panel(0,.097,0,length,.341,.616,'936956',3,.037)
    panel(0,.287,0,length+.031,.222,.648,'b68869',3,.031)
    panel(0,.42,0,length+.086,.081,.708,'e9cda6',7,.019)
    panel(0,.467,0,length-.116,.037,.537,walnut,20,.014)
    hit(0,.19,0,length,.52,.644)
    for x in [-length/2+.095,length/2-.095]:
        panel(x,.272,0,.226,.477,.698,teal,1)
        panel(x,.519,0,.244,.058,.715,brass,1)
    for j,x in enumerate(np.linspace(-length/2+.477,length/2-.477,round(length/.72))):
        mesh.info.setdefault('bloom',[]).append([*(mesh.O+mesh.M@[x,.464,.04*(-1)**j]),.67+.044*(j%3)])

def garden_seat():
    with at(0,0,.296):settee()
    with at(0,0,-.427):parterre(3.33)

def signboard():
    for s in S:
        with at(0,.581,s*.193,0,-s*.308):
            for x in [-.367,.367]:panel(x,0,0,.069,1.264,.069,oak,5,.01)
            panel(0,.059,0,.691,.907,.083,wood,5)
            panel(0,.059,s*.047,.623,.84,.024,ink,1)
            if s>0:
                letters(0,.285,.064,.472,.126,'CAFE',cream,0)
                for j in range(4):
                    panel(-.067,.113-j*.103,.063,.24+.046*(j%3),.015,.005,stone)
                    box(.19,.113-j*.103,.063,.061,.022,.005,cream)
        pole((-.367*s,.429,-.252),(-.367*s,.429,.252),.019,brass)
    hit(0,.546,0,.811,1.094,.68)

def kiosk(kind):
    if kind=='Terrace':bistro(wine)
    elif kind=='Ice':bistro(teal)
    elif kind=='Pastry':cart(teal,'L I D O')
    elif kind=='Canopy':shelter(False)
    elif kind=='Bikeport':shelter(True)
    elif kind=='Windowbox':parterre(2.46)
    elif kind=='Salon':garden_seat()
    elif kind=='Board':signboard()
    elif kind=='Racks':
        cycle_stand()
        hit(0,.481,0,1.839,.946,1.011)
    elif kind=='Stock':
        for j in range(4):
            for k in range([3,2,2,1][j]):crate((j-1.5)*.593,.318*k,0)
        hit(0,.377,0,2.384,.751,.476)
