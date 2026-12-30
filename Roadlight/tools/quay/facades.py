"""Street-facing joinery for the Waka cottages and sawtooth sheds.
All details use the shell's coordinate system (+Z outward). No new draw batches.
"""
from riva import *

def bay(x,y,w,h,trim):
    # A three-sided, canted bay. Each pane gets its own room projection.
    with at(x,y,0):
        side=w*.5
        path=[(-side,.042),(-side*.62,.472),(side*.62,.472),(side,.042)]
        batch('shell')
        for dy,th,overhang,material,finish in [
                (-h/2-.112,.214,.073,stone,0),(-h/2+.004,.066,.045,trim,1),
                (h/2+.069,.153,.042,trim,1),(h/2+.164,.048,.079,brass,1)]:
            pts=[(u*(1+overhang/side),dy+t,v+overhang) for t in [-th/2,th/2] for u,v in path]
            # Return the sill and lintel into the wall.
            for j in (0,3,4,7):pts[j]=(*pts[j][:2],-.014)
            emit(pts,[(3,2,1,0),(4,5,6,7)]+[(j,k,k+4,j+4) for j,k in [(0,1),(1,2),(2,3),(3,0)]],material,finish)
        for i,((l,z),(r,q)) in enumerate(zip(path,path[1:])):
            a=hypot(r-l,q-z)*.5
            with at((l+r)*.5,0,(q+z)*.5,atan2(z-q,r-l)):
                batch('parallax')
                quad((-a,-h*.5,0),(a,-h*.5,0),(a,h*.5,0),(-a,h*.5,0),'a47a44')
                batch('detail')
                box(0,.256*h,.026,2*a,.073,.062,trim,1)
                box(0,.256*h,.065,2*a,.014,.023,brass,1)
                if i==1:
                    for s in S:box(s*a*.42,0,.021,.056,h,.072,trim,1)
                for j in range(3 if i==1 else 1):
                    u=2*a*((j+.5)/(3 if i==1 else 1)-.5)
                    for s in S:pole((u,.267*h,.032),(u+s*.17,.49*h,.032),.014,brass,1,5)
        for u,v in path:
            panel(u,0,v,.116,h,.117,trim,1,.019)
            for s in S:box(u,s*(.5*h-.067),v,.142,.105,.144,brass,1)
        for s in S:
            u=s*side*.53
            with at(u,-.5*h-.211,0):
                pipe(spline([(0,-.392,.014),(0,-.27,.127),(0,-.102,.21),(0,0,.462)],3),.047,trim,1,7)
                box(0,-.165,.049,.14,.446,.105,trim,1)
        batch('shell')

def guard(x,y,w,trim):
    # A bowed Juliet guard with joined returns and a continuous brass cap.
    batch('detail')
    with at(x,y,0):
        def pt(t,h):return (t*w*.5,h,.071+.367*(1-t*t))
        for height,r,c in [(.09,.029,trim),(.51,.021,trim),(.655,.033,brass)]:
            pipe([pt(t,height) for t in np.linspace(-1,1,17)],r,c,1,7)
        for j in range(-5,6):
            t=j/5
            pole(pt(t,.064),pt(t,.659),.022 if abs(j)==5 else .014,trim,1,6)
            if not j%2:
                u,v,z=pt(t,.525)
                cyl(u,v,z,.036,.079,brass,1,7)
        for s in S:
            box(s*w*.5,.349,.061,.118,.724,.13,trim,1)
    batch('shell')

def attic(w,rise,trim,style):
    # Clockmakers' fanlight or a shuttered attic with a king post.
    y=rise*.409
    if style in ('Mora','Rame','Garda'):
        r=rise*.219
        ellipse(0,y,.054,r,.113,'264457',1)
        batch('detail')
        arc(0,y,.087,r,.112,.165,cream,0,0,2*pi,32)
        arc(0,y,.151,r*.865,.046,.079,brass,1,0,2*pi,32)
        for i in range(8):
            with at(0,y,.138,0,0,i*pi/4):
                pole((0,0,0),(0,r*.902,0),.023,trim,1,6)
        ellipse(0,y,.156,.112,.065,brass)
        panel(0,y+r+.051,.137,.173,.234,.156,stone)
    else:
        height=rise*.418
        window(0,y,.03,1.11,height,trim,1)
        batch('detail')
        for s in S:
            x=s*.854
            panel(x,y,.079,.344,height+.108,.128,trim,1,.02)
            for i in range(8):
                with at(x,y+(i-3.5)*height/8,.158,0,.48):
                    box(0,0,0,.287,height/9,.066,wood,5)
    for s in S:
        # Follow the actual pitch and terminate the corbels under the overhang.
        for f in (.55,.81):
            x=s*w*.5*f
            top=rise-(rise+.16)*abs(x)/(w*.5+.39)-.087
            box(x,top-.178,.101,.122,.446,.144,trim,5)
            pole((x,top-.349,.115),(x,top-.052,.432),.056,trim,5,6)
            box(x,top-.039,.239,.159,.115,.46,trim,5)
        pole((s*.021,rise-.087,.127),(s*w*.393,.083,.127),.045,trim,5,6)
    batch('shell')

def ridge_detail(w,d,h,rise,c):
    batch('detail')
    for z in [.428,-d-.428]:
        with at(0,h+rise,z):
            lathe(0,0,0,[(0,.113),(.206,.117),(.234,.068),(.354,.049),(.435,.088),(.541,.041),(.58,.006)],brass,1,10)
    # Strap the rain channels into the eaves, with a closed end on each side.
    for s in S:
        x=s*(w*.5+.302)
        for z in np.linspace(-d-.22,.15,max(4,round(d/1.26))):
            pole((x,h-.292,z-.032),(x,h-.292,z+.032),.112,brass,1,10)
            box(s*(w*.5+.138),h-.255,z,.361,.086,.058,c,1)
    batch('shell')

def clerestory(w,h,step,trim):
    # Opaque spandrels close the gaps between the individual clerestory lights.
    for i in range(3):
        with at(0,h,-i*step):
            box(0,.911,-.081,w,1.807,.154,trim,1)
            batch('detail')
            for j in range(8):
                x=(j/7-.5)*w
                box(x,.864,.182,.093,1.722,.126,iron,1)
                for dy in [.206,1.563]:box(x,dy,.257,.129,.089,.053,brass,1)
            for s in S:
                pole((s*w*.5,.01,-step),(s*w*.5,1.85,0),.062,trim,1)
            batch('shell')
    # A return around both service jambs, exposed door track and roller hangers.
    batch('detail')
    panel(0,4.273,.305,4.992,.135,.171,iron,1,.033)
    for s in S:
        for u in [.34,1.842]:
            box(s*u,4.075,.356,.134,.446,.076,iron,1)
            ellipse(s*u,4.284,.412,.121,.086,brass)
            ellipse(s*u,4.284,.469,.046,.049,iron)
        panel(2.363*s,2.132,.19,.163,4.292,.347,iron,1)
        pole((2.32*s,3.664,.282),(2.32*s,4.583,1.24),.047,brass)
        for y in [.418,2.51,3.94]:
            box(s*2.199,y,.362,.427,.114,.074,ink,1)
            for t in S:ellipse(2.199*s+.13*t,y,.409,.032,.031,brass)
        pole((s*.143,1.203,.412),(s*.143,1.606,.412),.037,brass)
        for y in [1.203,1.606]:pole((s*.143,y,.213),(s*.143,y,.413),.036,iron)
    batch('shell')
