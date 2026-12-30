"""Riva promenade, port architecture and street displays. Bake after lido.py."""
from lido import *
from curves import *

old=json.loads((out/'district.json').read_text())
aqua='227a81'
lagoon='125365'
scarlet='bd4136'
peach='eea866'
bone='ffe6bc'
porcelain='f9dec0'
indigo='2d3955'
leaf='44643e'
wood='b37648'
metal='4b6470'
pale='9cded0'
sail='ffe8b8'
red='be4438'
chalk='fff7d6'
sky='69b6c6'
rays='ffb847'
font='URWGothic-Demi'

def site(name):
    p=old[name]
    begin(name,p['at'],p['yaw'])
    batch('shell')

def strip(points,r,c,m=1,n=7):
    for a,b in zip(points,points[1:]):pole(a,b,r,c,m,n)

def ellipse(x,y,z,r,d,col,m=1):
    pole((x,y,z-d/2),(x,y,z+d/2),r,col,m,32)

def sides(w,d):
    for k in range(4):
        with at(0,0,-d/2,k*pi/2):
            with at(0,0,(d if k%2==0 else w)/2):
                yield k,w if k%2==0 else d

def profile(w,d,y,t,r,c,m=0):
    # Hull-like wraparound soffit with tangent quarter circles in plan.
    rim=[]
    for k in range(4):
        for j in range(9):
            a=pi*(k+j/8)/2
            rim.append(((w/2-r)*[1,-1,-1,1][k]+r*cos(a),(d/2-r)*[1,1,-1,-1][k]+r*sin(a)))
    n=len(rim)
    v=[(x,y+h,z) for h in (-t/2,t/2) for x,z in rim]
    faces=[range(n),range(2*n-1,n-1,-1)]
    for i in range(n):
        j=(i+1)%n
        faces.append((i,n+i,n+j,j))
    emit(v,faces,c,m)

def rosette(x,y,z,r,c):
    ellipse(x,y,z,r,.096,indigo)
    arc(x,y,z+.072,r*.88,r*.121,.098,c,1,0,pi*2,36)
    for j in range(12):
        with at(x,y,z+.084,0,0,j*pi/6):
            pole((0,.18*r,0),(0,.87*r,0),.027,brass)
    ellipse(x,y,z+.132,r*.224,.065,gilt,11)

def scallop(x,y,z,w,col):
    # Tensioned scalloped fabric, raised seams and iron stays.
    with at(x,y,z):
        n=int(w/.35)|1
        for j in range(n):
            c=col if j%2==0 else cream
            l=w*(j/n-.5);r=l+w/n
            def p(t):return -.16*t-.47*t*t,t*1.248
            for k in range(5):
                a,b=p(k/5),p((k+1)/5)
                pts=[(l,*a),(l,*b),(r,*b),(r,*a)]
                quad(*pts,c);quad(*pts[::-1],c)
            box((l+r)/2,-.698,1.244,w/n,.153,.043,c)
            arc((l+r)/2,-.774,1.244,.001,w/n*.486,.045,c,0,pi,pi*2,8)
        for s in S:
            x=s*(w*.5-.06)
            pole((x,-1.27,0),(x,-.61,1.232),.034,brass)
            pole((x,0,0),(x,-.61,1.232),.031,brass)
        pole((-w/2,-.626,1.22),(w/2,-.626,1.22),.044,ink)

def doors(c):
    panel(0,1.487,.094,2.187,3.083,.21,c,1)
    for s in S:
        panel(.493*s,1.395,.211,.935,2.737,.151,walnut,5)
        window(.493*s,1.69,.292,.627,1.794,c,3)
        panel(.493*s,.374,.332,.747,.49,.12,c)
        for j in [1.03,1.56]:pole((.134*s,j,.312),(.134*s,j,.539),.029,brass)
        pole((.134*s,.998,.539),(.134*s,1.591,.539),.038,brass)
        for j in [1.18,1.79]:panel(1.154*s,j,.122,.208,.092,.28,brass,1)
        panel(1.154*s,1.52,.088,.152,3.051,.203,c,1)
    for j in range(7):box((j-3)*.267,2.923,.244,.173,.105,.051,gilt,9)

def exterior(w,d,h,wall,c,m,style):
    box(0,h/2-.81,-d/2,w,h+1.62,d,wall,m,0,True)
    box(0,-.497,-d/2,w+.228,1.667,d+.226,c,4)
    for k,a in sides(w,d):
        for s in S:
            x=s*(a/2-.239)
            panel(x,h/2,.056,.387,h,.167,c if style==1 else bone)
            for y in [.35,3.14,h-.394]:panel(x,y,.107,.453,.214,.237,brass if style==1 else stone,1)
        if k==0:continue
        for i in [-1,0,1]:
            window(i*a*.31,1.786,.011,1.739,2.182,c,style+i+k)
            for j in range(int((h-3.68)/3.)):
                window(i*a*.31,5.214+j*3.086,.011,1.464,1.932,c,i+j+k,k!=2 and i==0)
        for s in S:
            cyl(s*(a/2-.58),h/2,.137,.071,h,c,1,8)
            for y in np.arange(1,h,2):cyl(s*(a/2-.58),y,.137,.092,.088,brass,1,8)
        if style==3:
            for x in [-2.59,0,2.59]:
                with at(x,3.035,.182):scallop(0,0,0,2.493,teal)

def ocean(name,title,wall,c):
    # Curving streamlined station. Roof lounge recedes behind the bow and twin funnels.
    site(name)
    exterior(10.44,9,7.334,wall,c,0,1)
    doors(c)
    for s in S:
        window(s*3.066,1.687,.082,3.049,2.217,c,2+int(s))
        for j in range(3):
            x=s*(1.014+j*1.546)
            window(x,5.349,.041,1.17,1.692,c,j+2)
        for y in [4.22,6.576]:
            panel(s*2.443,y,.101,4.85,.085,.235,c,1)
    with at(0,0,-4.5):
        for y,dx,t,col in [(3.027,1.333,.18,ink),(3.18,1.398,.139,brass),(3.57,1.346,.685,c),
            (3.94,1.417,.058,mint),(4.058,1.342,.174,c),(7.139,1.238,.267,c),(7.334,1.276,.073,brass),
            (7.493,1.211,.273,cream),(7.696,1.065,.157,c)]:
            profile(10.922+dx,9.728+dx*1.47,y,t,1.397,col,11 if col==mint else 1)
        profile(7.414,5.738,8.701,2.212,1.016,wall)
        profile(7.672,5.951,9.856,.218,1.168,c,1)
        for x in [-2.212,-1.106,0,1.106,2.212]:
            ellipse(x,8.803,2.876,.425,.136,ink)
            arc(x,8.803,2.964,.39,.074,.092,brass,1,0,2*pi,20)
            pole((x-.314,8.652,2.949),(x+.244,9.032,2.949),.026,sky)
        for x in [1.516,2.62]:
            with at(x,9.937,-.138,0,-.153):
                lathe(0,0,0,[(0,.478),(1.487,.415),(1.602,.493),(1.738,.493)],scarlet,1,20)
                for y,col in [(.851,cream),(1.044,cream),(1.643,ink)]:cyl(0,y,0,.479,.164,col,1,20)
                cyl(0,1.748,0,.413,.031,ink)
        cyl(-1.887,11.706,0,.048,4.144,brass)
        for i in range(3):pole((-2.861+i*.186,12.537+i*.468,0),(-.913-i*.186,12.537+i*.468,0),.027,cream)
        lantern(-1.887,13.826,0,.679)
    letters(0,3.561,1.376,7.697,.498,title,milk,11,font)
    for x in range(-5,6):lantern(x*.921,2.79,1.067,.38)
    rail(0,7.775,.819,9.426,.887)
    batch('detail')
    for s in S:
        with at(s*5.623,7.775,-4.56,pi/2):rail(0,0,0,8.804,.887)
    save(smooth=True)

def hall(name,title,c,wall):
    # Great span, copper barrel vault, cast-iron fanlights and sawtooth ribs.
    site(name)
    exterior(10.5,9,7.173,wall,c,3,2)
    doors(c)
    for x in [-3.216,0,3.216]:
        if x:window(x,1.713,.029,2.443,2.281,c,int(x)+2)
        window(x,4.957,.026,2.117,1.872,c,1)
        for a in [1.149,1.318]:arc(x,5.543,.253,a,.097,.297,cream if a<1.2 else c,1)
        for s in S:panel(x+s*1.152,4.73,.141,.152,1.652,.249,stone)
        for j in range(9):
            a=pi*j/8
            pole((x,5.543,.232),(x+1.164*cos(a),5.543+1.164*sin(a),.232),.033,brass)
        arc(x,5.543,.308,.41,.051,.093,brass)
        scallop(x,3.126,.233,3.182,c)
    for y,h,col in [(3.211,.187,brass),(3.653,.731,c),(4.033,.068,cream),(7.119,.269,stone),(7.341,.153,c)]:
        panel(0,y,.168,10.857,h,.473,col,1)
    letters(0,3.641,.412,8.473,.497,title,cream,11,font)
    arc(0,5.17,-4.5,5.551,.28,9.481,'2d676a',1,.396,pi-.396,44)
    for z in np.linspace(-9.3,.31,11):arc(0,5.17,z,5.812,.087,.124,brass,1,.396,pi-.396,36)
    for z in [.126,-9.126]:
        with at(0,7.344,z,pi if z<0 else 0):
            for j in range(32):
                a=.399+j*(pi-.798)/32;b=.399+(j+1)*(pi-.798)/32
                p,q=5.678*cos(a),5.678*cos(b)
                quad((q,0,0),(p,0,0),(p,5.678*sin(a)-2.139,0),(q,5.678*sin(b)-2.139,0),lagoon,1)
            for j in range(-6,7):
                x=j*.741
                h=sqrt(5.588**2-x*x)-2.165
                box(x,h/2,.036,.063,h,.14,cream,1)
            arc(0,-2.174,.139,5.373,.195,.15,cream,0,.419,pi-.419,38)
            rosette(0,1.353,.149,1.282,brass)
    for s in S:
        with at(s*4.934,0,.305):
            panel(0,4.072,0,.778,8.214,.816,stone)
            for y in [.326,3.141,7.849]:panel(0,y,0,.986,.193,1.002,c,1)
            lantern(0,8.294,0,1.614)
    save(smooth=True)

def terrace(name,title,c,wall):
    site(name)
    exterior(10.5,9,10.071,wall,c,0,3)
    doors(c)
    for x in [-3.152,3.152]:
        window(x,1.713,.055,2.516,2.331,c,5)
        scallop(x,3.044,.217,3.263,c)
    for j in range(2):
        y=5.387+j*3.085
        for x in [-3.239,0,3.239]:
            window(x,y,.014,1.365,2.363,c,int(x)+j)
            for s in S:
                a=x+s*1.09
                panel(a,y,.141,.481,2.384,.187,c)
                for k in range(11):
                    with at(a,y-.983+.19*k,.231,0,.28):box(0,0,0,.375,.101,.061,lagoon)
        panel(0,y-1.326,.592,10.689,.217,1.562,cream)
        rail(0,y-1.205,1.249,10.352,.852)
        for x in [-4.779,-1.509,1.509,4.779]:
            pole((x,y-1.995,.096),(x,y-1.459,1.264),.067,c)
        for s in S:
            with at(s*5.166,y-1.205,.676,pi/2):rail(0,0,0,1.149,.852)
    panel(0,3.407,.178,7.879,.812,.338,walnut,5)
    letters(0,3.433,.36,6.74,.551,title,gilt,11,'C059-Bold')
    cornice(10.5,9,10.12,c)
    for s in S:
        for x in [-4.47,-1.49,1.49,4.47]:
            panel(x,11.533,-4.5+s*3.645,.154,2.573,.154,walnut,5)
        panel(0,12.8,-4.5+s*3.645,9.72,.217,.193,wood,5)
    for j in range(21):box((j-10)*.459,12.944,-4.5,.117,.156,8.163,oak,5)
    for j in range(5):
        for i in range(10):
            x=j*1.764-4.407+i*.1764
            y=lambda a:12.837-.324*sin(a*pi*.1)
            quad((x,y(i),-8.1),(x,y(i),-.886),(x+.1764,y(i+1),-.886),(x+.1764,y(i+1),-8.1),cream if j%2 else c)
    save(smooth=True)

def spire(name,title,c,wall):
    site(name)
    exterior(10.5,9,10.312,wall,c,3,4)
    doors(c)
    for s in S:
        window(s*3.164,1.723,.034,2.573,2.278,c,2)
        for j in range(2):
            window(s*3.324,5.521+3.245*j,.038,1.863,2.14,c,j,True)
        for j in range(4):
            x=s*(.297+j*.367);h=16.52-j*.776
            panel(x,(h+3)/2,.5,.361,h-3,1.346,c if j%2 else stone,1,.047)
            panel(x,(h+4)/2,1.193,.073,h-4,.087,gilt,11)
        for j in range(3):
            if s==1:panel(0,10.413+j*.56,-4.547,10.819-1.144*j,.526,9.434-1.153*j,c if j%2 else cream,1)
        panel(s*4.833,6.729,.293,.286,7.395,.495,c,1)
    with at(0,0,-4.389):
        for y,d,h,col in [(3.071,12.1,.174,brass),(3.53,12.,.849,c),(4.021,12.11,.114,gilt)]:
            profile(11.4,d,y,h,1.12,col,1)
    letters(0,3.526,1.627,8.66,.601,title,milk,11,font)
    rosette(0,10.451,1.364,1.377,c)
    for j in range(7):
        panel(0,12.86-j*.143,1.212,1.527-j*.174,.064,.079,brass,1)
    save(smooth=True)

def architecture():
    ocean('villa12','M A R I N A    /    0 1',cream,lagoon)
    hall('villa13','M E R C A T O',wine,'c06446')
    terrace('villa14','L A   V E L A',teal,'eeb378')
    spire('villa15','L I D O    C L U B',teal,'ae5341')
    # Diverge individual sites without changing the shared prototypes elsewhere.
    hall('residence11','F O R N O    S O L E',lagoon,'b65b42')
    ocean('residence32','L A K E   R A D I O','f0c68d',wine)
    terrace('residence8','C A S A   L U N A','943842','f0c483')
    spire('residence27','A U R O R A',wine,'c7794e')


def cabin():
    # A crowned coachroof with flared sides, rolled gutters and flush bronze portholes.
    cross=[]
    for u in np.linspace(0,1,27):
        x=-1.886+2.886*u
        t=2*u-1
        b=.908-.186*t*t-.084*u
        h=1.318-.186*t*t
        row=[(x,.642,-b),(x,h-.13,-b*.932)]
        row += [(x,h+.068*cos(a*pi*.5),b*.86*a) for a in np.linspace(-1,1,17)]
        row += [(x,h-.13,b*.932),(x,.642,b)]
        cross.append(row)
    skin(cross,cream,0)
    for i in [0,-1]:
        r=cross[i]
        emit(r,[range(len(r)) if i==-1 else range(len(r)-1,-1,-1)],oak,5)
    for s in S:
        pipe([r[2 if s<0 else -3] for r in cross],.043,wood,5)
        for a in [-1.354,-.733,-.112,.509]:
            u=(a+1.886)/2.886
            z=(.908-.186*(2*u-1)**2-.084*u)*.96*s
            with at(a,.967,z,0,-.133*s):
                ellipse(0,0,0,.169,.063,ink)
                torus(0,0,s*.034,.147,.147,.022,brass,n=22)
                ellipse(0,0,.036*s,.128,.015,sky,6)
        pipe(spline([(-4,.819,s*.671),(-3.84,1.282,s*.693),(-3.612,1.391,s*.725),(-2.827,1.317,s*.763),(-2.663,.828,s*.763)]),.025,brass)
        for x in [-2.696,1.557,2.393]:
            cyl(x,.864,s*.624,.054,.278,metal,1)
            cyl(x,.984,s*.624,.082,.062,brass,1)
    for j in range(4):panel(-.468+.107*j,1.398,0,.086,.053,.68,wood,5)
    u=np.linspace(0.,1.,121)
    pipe([(1.677+(.089+.0014*j)*cos(t),.795+.00008*j,.018+(.089+.0014*j)*sin(t)) for j,t in enumerate(u*pi*12)],.011,cream,0,6)

def speedster():
    # Split wraparound curved windscreen and fluted leather bench upholstery.
    base=[];top=[]
    for a in np.linspace(-1.52,1.52,33):
        base.append((.697+.82*cos(a),.578,.831*sin(a)))
        top.append((.488+.719*cos(a),.973+.122*cos(a),.789*sin(a)))
    skin([base,top],sky,6,True)
    for row in [base,top]:pipe(row,.022,brass)
    for i in [0,16,-1]:pipe([base[i],top[i]],.026,metal)
    for x in [-1.897,.032]:
        oval(x,.514,0,.662,.236,1.452,cream,0,.47)
        oval(x-.245,.737,0,.198,.501,1.439,red,0,.44)
        for j in range(7):
            oval(x-.141,.714,(j-3)*.177,.137,.315,.172,cream,0,.58)
    for s in S:
        pipe(spline([(-1.096,.483,s*.899),(-1.441,1.498,s*.816),(-1.32,1.742,s*.86),(.212,1.742,s*.86),(.567,1.576,s*.791),(.693,.605,s*.803)]),.026,brass)
    with at(.658,.898,-.382,pi/2,.373):
        torus(0,0,0,.18,.18,.018,walnut)
        ellipse(0,0,0,.051,.087,brass)
        for j in range(3):
            a=j*2*pi/3
            pole((0,0,0),(.18*cos(a),.18*sin(a),0),.012,brass)
    for j in range(8):
        rows=[]
        for x in np.linspace(-1.59,.464,15):
            rows.append([(x,1.744+.204*(1-(k/4)**2)-.047*((x+.56)**2),k*.237) for k in np.linspace(j-4,j-3,4)])
        for reverse in [False,True]:skin(rows,red if j%2 else cream,0,reverse)
    oval(-3.28,.418,0,.562,.827,.61,ink,1,.52)
    oval(-3.28,.707,0,.582,.341,.621,red,1,.5)
    for j in S:box(-3.28,.576,.312*j,.342,.034,.025,brass)

def sheer(a,sloop):
    t=.5+a/(8.4 if sloop else 6.5)
    w=(1.16 if sloop else 1.05)*(.026+.974*(1-t**3.41)*(.746+.318*sin(t*pi)))
    y=.68+.218*t**3+.094*(1-t)**4 if sloop else .52+.216*t**3
    return y,w

def tie_off(x,z,yaw,sloop,side,bitts):
    # Bake each hanging line in hull coordinates. The dock ends stay put during roll.
    mesh.info['ties']=[]
    for i,(bx,by,bz) in enumerate(bitts):
        a=np.sign((rot(-yaw)@[bx-x,0,bz-z])[0])
        a*=2.92 if sloop else 2.26
        h,w=sheer(a,sloop)
        b=side*(w-.064)
        batch('shell')
        # Raised bronze cleat with a crossed hitch on a two-footed saddle.
        panel(a,h+.022,b,.352,.048,.134,iron,1,.017)
        for sign in S:
            cyl(a+.075*sign,h+.089,b,.032,.118,brass,1,12)
        pipe(spline([(a-.208,h+.159,b),(a-.114,h+.132,b),(a+.114,h+.132,b),(a+.208,h+.159,b)]),.029,brass)
        pipe([(a+.147*cos(t),h+.123+.05*sin(2*t),b+.064*sin(2*t)) for t in np.linspace(0,2*pi,37)],.018,cream,0)
        end=np.array([a,h+.119,b])
        anchor=rot(-yaw)@[bx-x,by+7.56,bz-z]
        mesh.info['ties'].append([*anchor,*end])
        batch('line'+str(i))
        pipe([anchor*(1-t)+end*t-[0,.233*sin(pi*t),0] for t in np.linspace(0,1,17)],.022,cream,0,10)

def hull(name,x,z,color,sloop,yaw,side,bitts):
    begin(name,(x,-7.56,z),yaw)
    mesh.info['float']=True
    batch('shell')
    # Forty-one stations lofted around a keel, a rising sheer and a turned-in transom.
    sections=[]
    for i in range(41):
        t=i/40
        a=(t-.5)*(8.4 if sloop else 6.5)
        y,w=sheer(a,sloop)
        sections.append([(a,y,w),(a,y-.057,w*1.018),(a,y-.096,w*1.02),
            (a,y-.163,w*1.015),(a,.086,w*.94),(a,-.046,w*.876),
            (a,-.31,w*.568),(a,-.423,0.)])
    for a,b in zip(sections,sections[1:]):
        for side in S:
            def pt(k,i):
                x,y,z=k[i];return (x,y,z*side)
            for i,c in enumerate([wood,brass,cream,color,cream,scarlet,walnut]):
                q=[pt(a,i),pt(a,i+1),pt(b,i+1),pt(b,i)]
                quad(*(q if side>0 else q[::-1]),c,1 if i==1 else 15)
            if not sloop and abs(a[0][0])<=2.1:
                def lip(k,f):
                    x,y,w=k[0]
                    return (x,y,w*side*f)
                q=[lip(a,1),lip(b,1),lip(b,.79),lip(a,.79)]
                quad(*(q if side==1 else q[::-1]),wood,5)
        for y,c in [(0,wood),(-.266,walnut)]:
            q=[(k[0][0],k[0][1]+y,s*k[0][2]) for k,s in [(a,-1),(a,1),(b,1),(b,-1)]]
            if sloop or y or abs(a[0][0])>2.1:quad(*q,c,5)
    for s in S:
        pipe([(k[0][0],k[0][1],s*k[0][2]) for k in sections],.047,oak,5)
        pipe([(k[3][0],k[3][1],s*k[3][2]) for k in sections],.014,brass)
    for k in [sections[0],sections[-1]]:
        face=k+[(x,y,-z) for x,y,z in k[-2::-1]]
        emit(face,[range(len(face)) if k is sections[0] else range(len(face)-1,-1,-1)],color)
    for s in S:
        for a in [-2.46,1.652]:
            h,w=sheer(a,sloop)
            f=s*(w+.139)
            torus(a,h+.033,w*s,.048,.044,.014,brass,n=18)
            pipe(spline([(a,h+.043,w*s),(a,h+.066,s*(w+.061)),(a,h+.019,f),(a,.447,f)]),.016,cream,0)
            lathe(a,.075,f,[(0,.034),(.014,.071),(.041,.097),(.081,.106),(.292,.106),(.336,.095),(.364,.071),(.381,.037)],milk,0,18)
            for j in [.153,.369]:cyl(a,j,f,.108,.038,blue,1,18)
    tie_off(x,z,yaw,sloop,side,bitts)
    batch('shell')
    if sloop:
        # Cambered cloth keeps a convex belly between the seams.
        cabin()
        pole((.571,1.3,0),(.571,9.869,0),.067,cream)
        pole((.571,1.697,0),(-3.681,1.697,0),.057,oak)
        for a in [-3.894,4.105]:pole((a,.878,0),(.571,9.729,0),.016,cream)
        for j in [-1,1]:
            for i in range(16):
                for k in range(10):
                    def loft(a,b):
                        u=a/16;v=b/10
                        r=(4.021 if j<0 else 3.221)*(1-u)
                        return (.571+j*(.104+r*v),(1.792 if j<0 else 1.139)+u*(7.483 if j<0 else 7.91),
                            .457*sin(v*pi)*sin(.295+2.84*u)+.065*j)
                    q=[loft(i,k),loft(i+1,k),loft(i+1,k+1),loft(i,k+1)]
                    c=color if i in (3,4,13) else ('ebc997' if k in (0,9) else milk)
                    quad(*q,c,16);quad(*q[::-1],c,16)
        lantern(.571,9.962,0,.54)
    else:
        speedster()
    hit(0,.185,0,6.222 if sloop else 5.19,1.167,1.756)
    save(smooth=True)

def boardwalk(x,z,w,d,y):
    # Planks follow the short axis. A single proxy avoids pinning capsules between boards.
    if d>w:
        with at(x,y,z,pi/2):boardwalk(0,0,d,w,0)
        return
    box(x,y-.163,z,w,.243,d,walnut,5)
    hit(x,y-.124,z,w,.248,d,True)
    n=round(w/.263)
    for i in range(n):
        a=x-w/2+(i+.5)*w/n
        box(a,y-.037,z,w/n-.009,.074,d,['b67449','b97d51','b5784f','b4764e','b97b53'][i%5],17 if abs(mesh.M[0,0])>.5 else 5)
    for s in S:
        box(x,y-.284,z+d*.49*s,w,.233,.16,walnut,5)
        box(x,y-.103,z+(d*.5+.019)*s,w,.123,.065,teal,1)
        for i in range(round(w/3.5)+1):
            a=x-w*.5+.143+(w-.286)*i/round(w/3.5)
            cyl(a,y-2.86,z+(d*.5-.254)*s,.184,5.372,walnut,5,10)

def lines(x,z,w,y,angle=0,glow=False):
    with at(x,y,z,angle):
        n=round(w/3.22)
        for i in range(n+1):
            a=w*i/n
            lathe(a,0,0,[(-.226,.134),(.073,.147),(.158,.103),(.993,.103),(1.027,.143),(1.138,.136)],walnut,5,10)
            for h in [.148,.957,1.133]:cyl(a,h,0,.136,.063,brass,1,10)
            if glow and i%2==0:lantern(a,1.242,0,.841)
            if i==n:continue
            for h in [.992,.493]:
                strip([(a+w*j/(8*n),h-.148*sin(pi*j/8),0) for j in range(9)],.029,cream,0,6)
        hit(w/2,.507,0,w,1.014,.18)

def ring(x,y,z,scale=1):
    for i in range(8):
        arc(x,y,z,.287*scale,.111*scale,.107*scale,cream if i%2 else red,0,i*pi/4,(i+1)*pi/4,8)
    arc(x,y,z,.427*scale,.019*scale,.027*scale,cream,0,0,2*pi,36)
    for i in range(4):
        with at(x,y,z,0,0,pi/8+i*pi/2):box(0,.371*scale,0,.046*scale,.169*scale,.12*scale,cream)

def marina(boats=True):
    begin('WakaMarina',(-400,-6.34,-36))
    batch('shell')
    boardwalk(0,-13.504,5.358,22.05,0)
    boardwalk(-20.5,0,46.358,4.96,0)
    # A floating finger below the fixed public pier.
    boardwalk(-36.68,7.48,2.199,10,-.449)
    with at(-36.68,-.225,3.929,0,.154):
        panel(0,-.092,0,2.083,.156,3.038,wood,17)
        hit(0,-.079,0,2.085,.159,3.038,True)
        for s in S:box(s*.976,0,0,.096,.098,3.037,brass,1)
    lines(-2.45,-24.34,21.71,0,-pi/2,True)
    lines(2.449,-24.34,26.581 if boats else 22.53,0,-pi/2,True)
    lines(-43.41,-2.309,40.67,0,0,True)
    lines(-43.41,2.297,4.999,0)
    lines(-34.983,2.297,37.35,0,0,True)
    lines(-43.42,-2.281,4.551,0,-pi/2)
    for x in [-41,-30,-15]:
        ring(x,.786,-2.154)
    for i in range(4):
        for s in S:
            with at(-36.68+s*.867,-.452,6.078+i*1.985):
                lathe(0,0,0,[(0,.141),(.057,.128),(.29,.066),(.301,.128),(.32,.145),(.361,.141),(.377,.12)],teal,1,20)
                cyl(0,.328,0,.139,.041,brass,1)
    for z in [-20,-9]:
        with at(-2.313,0,z):streetlight()
        light(-1.56,3.89,z,5,.67)
    for x in [-9,-24,-39]:
        with at(x,0,-2.062,-pi/2):streetlight()
        light(x,3.88,-1.3,5,.63)
    for a in [-32.79,-26.3]:
        lathe(a,0,-2.367,[(0,.155),(.052,.154),(.108,.086),(.218,.082),(.244,.144),(.281,.134)],teal,1,20)
    for x,y,z in [(-36.68+s*.867,-.452,6.078+i*1.985) for i in (0,3) for s in S]+[(a,0,-2.367) for a in [-32.79,-26.3]]:
        pipe([(x+.107*cos(t),y+.129+t*.007,z+.107*sin(t)) for t in np.linspace(0,4*pi,44)],.022,cream,0)
    save(smooth=True)
    def pontoon(s):
        return [(-436.68+s*.867,-6.61,-36+6.078+i*1.985) for i in (0,3)]
    if not boats:return
    hull('Alba',-439.46,-27.589,'228680',True,pi/2,1,pontoon(-1))
    hull('Brio',-434.019,-27.708,scarlet,False,-pi/2,1,pontoon(1))
    hull('Nora',-429.531,-40.732,'c04c3a',True,.034,1,[(a,-6.17,-38.367) for a in [-432.79,-426.3]])

def cycle(c):
    # Step-through commuter frame with a sprung saddle and an open wire pannier.
    for s in S:
        x=.546*s
        for r,t,col in [(.289,.048,ink),(.273,.016,metal),(.298,.006,cream)]:
            arc(x,.341,0,r,t,.047,col,1,0,pi*2,32)
        arc(x,.341,0,.355,.019,.084,c,1,.429,pi-.37,19)
        for j in range(16):
            a=pi*j/8
            pole((x,.341,.033*(-1)**j),(x+.274*cos(a),.341+.274*sin(a),0),.0045,metal,1,4)
        ellipse(x,.341,0,.045,.137,brass)
        strip([(x,.341,s*.058),(x-.097,.733,s*.052),(x-.192,.836,0)],.018,c)
        for a in [-1,1]:
            pole((x,.341,s*.039),(x+a*.294,.551,s*.037),.006,ink)
    strip([(-.545,.341,0),(-.036,.291,0),(-.214,.915,0)],.033,c)
    strip([(-.545,.341,0),(-.207,.769,0),(-.036,.291,0),(.431,.753,0),(.375,1.078,0)],.027,c)
    pole((-.174,.542,0),(.419,.826,0),.021,c)
    pole((-.554,.341,.079),(-.022,.284,.079),.051,c)
    ellipse(-.035,.289,.08,.116,.055,ink)
    arc(-.035,.289,.118,.083,.019,.018,brass,1,0,pi*2,14)
    for s in S:
        pole((-.035,.289,s*.116),(.071*s,.289+s*.1,s*.125),.013,metal)
        panel(.071*s,.289+s*.1,s*.16,.089,.029,.109,ink)
        strip([(.383,1.069,0),(.371,1.069,s*.182),(.293,1.116,s*.257),(.154,1.116,s*.26)],.018,brass)
        pole((.146,1.116,s*.26),(.274,1.116,s*.26),.028,walnut)
    panel(-.229,.922,0,.298,.084,.184,walnut,5,.033)
    panel(-.544,.751,0,.441,.036,.166,metal,1)
    for j in range(7):
        a=j/6
        for s in S:
            pole((.483+.238*a,.788,.14*s),(.445+.313*a,1.023,.201*s),.008,brass)
            pole((.593+s*.12,.788,.28*a-.14),(.603+s*.156,1.023,.403*a-.201),.008,brass)
    for h in [.788,1.023]:
        w=.142 if h<.9 else .204
        strip([(.598+w*.78*a,h,w*b) for a,b in [(-1,-1),(1,-1),(1,1),(-1,1),(-1,-1)]],.012,brass)
    hit(0,.51,0,1.76,1.017,.422)

def cycle_stand():
    for z in [-.361,.371]:
        with at(0,0,z):
            for x in [-.409,.409]:cyl(x,.306,0,.039,.629,lagoon,1)
            arc(0,.614,0,.371,.072,.069,lagoon,1)
    for s in S:
        with at(s*.118,0,s*.469,pi if s==1 else 0):cycle(red if s==1 else teal)

def parasol(c):
    lathe(0,0,0,[(0,.312),(.089,.32),(.159,.234),(.19,.056),(2.989,.043)],brass,1)
    n=12
    for j in range(n):
        col=c if j%2 else bone
        def spoke(t,r):
            a=(j+t)*2*pi/n
            return r*cos(a),3.031-.149*r-.196*r*r-.069*sin(pi*t)*r,r*sin(a)
        rows=[[spoke(t,r) for t in np.linspace(0,1,9)] for r in np.linspace(.031,1.48,9)]
        trim=[(x,y-.121-.083*sin(pi*t/8),z) for t,(x,y,z) in enumerate(rows[-1])]
        for rev in [True,False]:
            skin(rows,col,16,rev)
            skin([rows[-1],trim],col,16,rev)
        pipe(trim,.011,brass,n=5)
        pipe([r[0] for r in rows],.013,cream,0,5)
        pole((0,2.145,0),spoke(0,1.151),.014,wood)
    lathe(0,3.011,0,[(0,.093),(.057,.092),(.189,.034)],brass,1)

def bistro(c):
    parasol(c)
    lathe(0,.681,0,[(0,.436),(.031,.489),(.052,.601),(.144,.605)],wood,5,24)
    cyl(0,.806,0,.621,.038,brass,1,24)
    cyl(0,.83,0,.592,.025,cream,10,24)
    hit(0,.416,0,1.099,.832,1.099)
    for s in S:
        with at(.958*s,0,0,-s*pi/2):
            for k in S:
                strip([(.304*k,.027,.321),(.164*k,.459,.131),(.174*k,.616,-.233),(.227*k,1.034,-.302)],.023,teal)
                strip([(.268*k,.027,-.281),(.197*k,.467,-.166),(.171*k,.44,.181)],.023,teal)
            for j in range(5):panel(0,.482,j*.09-.18,.469,.053,.082,wood,5,.013)
            for j in range(3):panel(0,.824+j*.081,-.283,.483,.067,.053,c,1,.014)
            hit(0,.493,0,.563,.981,.576)
        with at(s*.33,.846,-.083):
            lathe(0,0,0,[(0,.11),(.014,.115),(.026,.136)],milk,10)
            lathe(0,.026,0,[(0,.054),(.074,.088),(.108,.091),(.109,.079),(.093,.076)],cream,10)
            cyl(0,.12,0,.078,.008,walnut)
            arc(.083,.082,0,.031,.013,.018,cream,10,-pi/2,pi/2,10)
        lathe(.213*s,.847,.237,[(0,.059),(.013,.059),(.136,.052),(.141,.042)],sky,6)
        cyl(.213*s,.891,.237,.046,.083,'f5a431',10)

def crate(x,y,z,w=.576):
    with at(x,y,z):
        for s in S:
            for i in range(3):
                box(0,.061+i*.093,.208*s,w,.078,.036,wood,5)
                box(s*(w/2-.021),.061+i*.093,0,.034,.078,.389,oak,5)
            for r in S:
                box(s*(w/2-.051),.159,r*.167,.056,.314,.057,stone)
        box(0,.034,0,w,.059,.401,oak,5)

def cart(c,label):
    # Pushcart with glazed display, laminated pastries and chalk prices.
    for s in S:
        for x in [-.805,.805]:
            arc(x,.264,s*.469,.209,.054,.064,ink,1,0,2*pi,22)
            for j in range(10):
                a=j*pi/5
                pole((x,.264,s*.473),(x+.219*cos(a),.264+.219*sin(a),s*.473),.008,brass,1,5)
            ellipse(x,.264,s*.469,.047,.111,brass)
            panel(x,1.467,s*.402,.059,2.156,.057,teal,1)
    panel(0,.658,0,2.058,.631,.834,c,1,.061)
    for s in S:
        for i in range(17):box((i-8)*.111,.679,s*.426,.071,.486,.039,wood,5)
        for y in [.421,.937]:box(0,y,s*.451,2.094,.044,.059,brass,1)
    panel(0,1.011,0,2.241,.106,1.014,cream)
    panel(0,.686,.479,1.322,.357,.091,lagoon,1,.031)
    letters(0,.682,.531,1.191,.182,label,milk,9,font)
    for x in [-.577,0,.577]:
        panel(x,1.091,0,.536,.057,.721,walnut,5)
        for j in [-1,0,1]:
            for k in [-1,1]:
                with at(x+.118*k,1.118,.207*j,.1*j):
                    if x>0:
                        lathe(0,0,0,[(0,.064),(.067,.084),(.088,.071)],peach,0,10)
                        lathe(0,.077,0,[(0,.074),(.03,.081),(.053,.043),(.061,.01)],wine,10,10)
                    elif x<0:
                        arc(0,.02,0,.048,.044,.089,'d18432',0,-.475,3.62,9)
                        for a in [.644,1.552,2.523]:
                            with at(0,.02,0,0,0,a):box(.071,0,0,.054,.018,.102,'e8a64a')
                    else:
                        lathe(0,0,0,[(0,.068),(.042,.09),(.078,.073),(.097,.039)],'cf8839',0,10)
                        for a in S:pole((.027*a,.086,-.041),(.027*a,.086,.036),.009,bone,0,5)
        panel(x,1.159,.394,.199,.133,.032,ink)
        letters(x,1.162,.414,.122,.067,'3.50' if x<0 else '2.80',cream,0)
    box(0,1.361,.429,1.917,.582,.021,sky,6)
    for s in S:box(s*.953,1.361,0,.021,.582,.851,sky,6)
    panel(0,1.674,0,1.979,.052,.921,c,1)
    panel(0,2.302,0,2.486,.379,1.291,c,1,.116)
    for s in S:panel(0,2.286,s*.644,2.237,.037,.027,brass,1)
    for i in range(9):
        x=(i-4)*.262
        panel(x,2.512,0,.264,.072,1.306,c if i%2 else cream)
        lantern(x,1.926,.547,.367)
    hit(0,.847,0,2.168,1.695,.919)

def planted(x,z,col):
    lathe(x,0,z,[(0,.296),(.083,.305),(.249,.332),(.413,.393),(.517,.424),(.561,.431),(.576,.473),(.604,.49),(.679,.486),(.711,.462),(.716,.413),(.675,.398)],col,10,36)
    cyl(x,.687,z,.403,.043,walnut,5,36)
    for h,r in [(.111,.323),(.607,.489)]:cyl(x,h,z,r,.031,brass,1,36)
    mesh.info.setdefault('pots',[]).append([*(mesh.O+mesh.M@[x,.703,z])])
    hit(x,.336,z,.769,.672,.769)

def plaza():
    # Leave the entire centre of the compass and both street crossings unobstructed.
    for j,(x,z,yaw) in enumerate([(-389.86,-97.412,0),(-377.122,-97.412,0),(-391.781,-62.551,pi),(-375.9,-62.69,pi)]):
        begin('PortLife'+str(j),(x,-6.257,z),yaw)
        batch('detail')
        if j==0:
            cart(wine,'D O L C E')
            crate(-1.539,0,0);crate(-1.539,.31,0)
            planted(1.537,0,teal)
        elif j==1:cycle_stand()
        else:
            bistro([wine,teal][j-2])
            planted(1.931,0,teal)
        save(smooth=True)
    begin('DeckKiosk',(-400,-6.34,-47),-pi/2)
    batch('detail')
    with at(0,0,-1.61):
        cart(teal,'G E L A T O')
        planted(1.79,0,wine)
        crate(-1.59,0,0)
    save(smooth=True)

def court():
    # The slope breaks here. An armillary at the top marks the diagonal turn.
    begin('Solarium',(-162.132,3.226,-77.873),pi)
    batch('shell')
    panel(0,-.529,0,12.331,1.059,11.347,'b4997c',7)
    hit(0,-.096,0,12.331,.192,11.347,True)
    # Rail runs finish on shared corner posts. Open both approaches to the dial.
    hx,hz=5.617,5.104
    for s in S:
        with at(s*hx,0,0,pi/2):
            rail(0,0,0,hz*2,1.13)
            hit(0,.559,0,hz*2,1.118,.133)
        for t in S:
            width=hx-1.842
            center=s*(hx-width/2)
            rail(center,0,t*hz,width,1.13)
            hit(center,.559,t*hz,width,1.118,.133)
            for x in [s*hx,s*1.842]:
                lathe(x,0,t*hz,[(0,.159),(.132,.159),(.209,.094),(1.064,.094),
                      (1.094,.15),(1.179,.15),(1.211,.086),(1.297,.04)],teal,1,12)
                for y in [.16,1.177]:cyl(x,y,t*hz,.152,.034,brass,1,12)
        for z in [-3.04,3.85]:
            with at(4.856*s,0,z):planted(0,0,teal)
    for r in [2.592,2.753,3.913,4.007]:
        with at(0,.015,0,0,-pi/2):arc(0,0,0,r,.061,.022,brass,1,0,pi*2,52)
    lathe(0,0,0,[(0,2.287),(.21,2.282),(.25,2.041),(.489,2.017),(.551,1.706),(.692,1.637),
        (.841,1.452),(1.792,1.098),(1.994,1.369),(2.145,1.374),(2.226,.637),(2.637,.385)],teal,1,32)
    for y,r in [(.21,2.354),(.459,2.059),(.802,1.556),(1.992,1.399),(2.215,.882)]:
        cyl(0,y,0,r,.071,brass,1,36)
    for j in range(24):
        with at(0,1.341,0,j*pi/12):
            with at(0,0,1.287,0,-.351):box(0,0,0,.088,.931,.085,gilt if j%3==0 else brass,11 if j%3==0 else 1)
    hit(0,1.148,0,3.451,2.296,3.451)
    panel(0,1.351,1.433,2.17,.561,.157,ink,1,.079)
    letters(0,1.361,1.526,1.836,.259,'S O L A R I A',gilt,11,font)
    for s in S:
        for i in range(3):
            with at(0,0,0,i*pi/3):
                for a in [1.354,1.512]:
                    pole((s*a,.771,0),(s*2.297,3.439,0),.058,brass)
    # Continuous double meridian supported on two bronze trunnions.
    arc(0,5.943,0,3.312,.137,.158,brass,1,0,pi*2,76)
    arc(0,5.943,0,3.174,.033,.097,mint,11,0,pi*2,76)
    pole((0,2.25,0),(0,9.784,0),.061,brass)
    lantern(0,9.863,0,1.179)
    for side in S:
        with at(4.225*side,0,-4.314,pi/2):
            streetlight()
    light(0,3.912,0,6.,1.169)
    save(smooth=True)
    begin('Ephemeris',(-162.132,9.169,-77.873))
    batch('shell')
    mesh.info['orbit']=True
    for i in range(3):
        with at(0,0,0,i*1.047,.25+i*.401):
            r=2.995-.355*i
            arc(0,0,0,r,.082,.116,[brass,cream,copper][i],1,0,pi*2,64)
            for k in range(36):
                with at(0,0,0,0,0,k*pi/18):
                    box(0,r-.091,0,.026,.304 if k%3==0 else .112,.066,gilt,1)
            with at(0,0,0,0,0,i*1.775+.21):
                lathe(0,r,0,[(-.24,.058),(-.193,.171),(-.097,.226),(.05,.242),(.174,.156),(.225,.066)],teal,1)
                cyl(0,r,0,.251,.057,mint,11)
    for i in range(8):
        with at(0,0,0,i*pi/8):arc(0,0,0,.83,.077,.089,brass,1,0,pi*2,28)
    lathe(0,0,0,[(-.697,.027),(-.6,.379),(-.35,.606),(0,.701),(.35,.606),(.6,.379),(.697,.027)],'ffba57',2,24)
    save(smooth=True)


def oriel(c):
    # Splayed five-light bay. The window supports meet a common sweep at every storey.
    batch('shell')
    points=[(1.132*sin(t),.134+1.128*cos(t)) for t in np.linspace(-pi/2,pi/2,6)]
    for j,((x,z),(a,b)) in enumerate(zip(points,points[1:])):
        with at((x+a)*.5,0,(z+b)*.5,atan2(z-b,a-x)):
            batch('parallax')
            quad((-.354,-1.079,0),(.354,-1.079,0),(.354,1.054,0),(-.354,1.054,0),'dd9957' if j%2 else '55738a')
            batch('detail')
            for h in [.511,.672]:box(0,h,.016,.728,.049,.064,c,1)
            box(0,.858,.016,.038,.42,.064,brass,1)
            for s in S:
                with at(s*.208,.842,.031,0,0,-s*.649):box(0,0,0,.037,.497,.049,brass,1)
    for a,b in points:
        lathe(a,0,b,[(-1.126,.095),(-.96,.082),(-.883,.05),(.869,.05),(.962,.087),(1.132,.091)],c,1,12)
        for h in [-.946,.946]:cyl(a,h,b,.092,.058,brass,1)
    batch('shell')
    lathe(0,0,.082,[(-1.428,.755),(-1.391,.872),(-1.314,1.026),(-1.28,1.161),(-1.16,1.243),(-1.077,1.23)],stone,0,36)
    lathe(0,0,.082,[(1.024,1.215),(1.133,1.286),(1.235,1.235),(1.319,1.11),(1.396,.859),(1.485,.634),(1.561,.51),(1.744,.318),(1.778,.172)],c,1,36)
    for y,r in [(-1.29,1.164),(-1.103,1.236),(1.115,1.295),(1.266,1.206)]:
        cyl(0,y,.082,r,.048,brass,1,36)
    batch('detail')
    for a in np.linspace(-1.34,1.34,9):
        with at(0,0,.082,a):
            pipe(spline([(0,1.137,1.292),(0,1.311,1.122),(0,1.481,.657),(0,1.74,.336)]),.021,brass,n=6)

def vine(x,y,z,k):
    # Short wind-swept runners. The curled double-sided leaves each have a raised midrib.
    with at(x,y,z):
        for j in range(7):
            a=j*.164-.492
            length=.23+.581*(.5+.5*sin(13.91*j+k*2.1))
            def p(t):return np.array([a+.069*sin(7*t+j),.138-length*t,.106*sin(pi*t*.7)+.041*cos(j)])
            pipe([p(t) for t in np.linspace(0,1,8)],.008,leaf,0,4)
            for i in range(10):
                t=.08*i+.05
                s=(-1)**i
                with at(*p(t),.751*sin(i*3.735+j),.561*cos(i+j),s*(.49+.787*sin(i*1.4+j))):
                    r=.109+.075*(.5+.5*cos(1.79*i+k+j))
                    color=['336549','62813f','719542','437348','4a6c35'][(i+j*2+k)%5]
                    for v in S:
                        q=[(0,0,0),(v*.356*r,-.359*r,.121*r),(0,-r,.15*r),(0,-.543*r,.264*r)]
                        # Split along the raised rib on both sides. Flipping the
                        # vertex order of a non-planar quad changed its diagonal.
                        emit(q,[(0,1,3),(1,2,3),(3,1,0),(3,2,1)],color)
                if i==1 and j%2==0:
                    with at(*p(t)):
                        for a2 in range(5):
                            with at(0,0,.085,0,0,a2*pi*.4):
                                lathe(0,.013,0,[(0,.008),(.033,.03),(.058,.022),(.063,.008)],'ed856b' if k%2==0 else 'f7c769',0,6)

def balconies():
    for j,c in enumerate([teal,wine]):
        begin('Oriel'+str(j),(-143,3,-102));oriel(c)
        save(smooth=True)
    for j in range(2):
        begin('Ivy'+str(j));batch('detail')
        lathe(0,0,0,[(-.134,.557),(-.047,.714),(.089,.697),(.123,.738)],teal if j else walnut,1,18,.242)
        lathe(0,0,0,[(.111,.748),(.142,.748)],brass,1,18,.25)
        vine(0,.116,.192,j)
        save(smooth=True)
    seen=set()
    def place(proto,site_id,point,suffix):
        item=old[site_id]
        coord=(np.array(item['at'])+rot(item['yaw'])@point).tolist()
        loc=dict(at=coord,yaw=item['yaw'])
        if proto not in seen:
            manifest[proto].update(loc);seen.add(proto)
        else:
            manifest[proto+site_id+suffix]=dict(prototype=proto,**loc)
    for i,(key,v) in enumerate(old.items()):
        if not key.startswith(('villa','residence')) or key in manifest:continue
        typ=int(v.get('prototype',key)[5:])
        # Pick unoccupied bays above shop signs. Keep clear of projecting balconies.
        k=(1-typ+1)%3-1
        if typ in (0,1,3,4,5,7,8,10,11):
            place('Oriel'+str(i%2),key,[k*3.2445,5.54,.005],'A')
        for a in [-1,0,1]:
            if (a+typ)%3==0:
                place('Ivy'+str(i%2),key,[a*3.2445,4.995,1.082],'B')
    assert len(seen)==4

def ornate(x,y,z,c):
    # Continuous S-scroll bracket and a pleated shade on a turned backplate.
    with at(x,y,z):
        ellipse(0,0,0,.226,.16,c)
        torus(0,0,.087,.178,.178,.026,brass,n=24)
        pipe(spline([(0,0,.052),(0,.091,.237),(0,.283,.355),(0,.388,.516),(0,.421,.721),(0,.351,.834),(0,.216,.837)]),.037,c)
        pipe(spline([(0,.188,.702),(0,.123,.661),(0,.111,.597),(0,.178,.529),(0,.279,.572),(0,.337,.738)]),.015,brass,n=6)
        for i in range(7):
            t=i/6
            cyl(0,.256-t*.119,.838,.065+t*.044,.023,brass,1,14)
        lathe(0,0,.838,[(-.114,.291),(-.057,.279),(.003,.185),(.094,.119),(.129,.111)],c,1,24)
        cyl(0,-.112,.838,.304,.036,brass,1,28)
        batch('lampglass')
        oval(0,-.235,.838,.349,.404,.349,cream,0,.88)
        batch('wick')
        pipe([(cos(t)*.072,-.191-.102*(t/(6*pi)),.838+.072*sin(t)) for t in np.linspace(0,6*pi,36)],.015,'ffbd6b',0,5)
        batch('detail')

def lamps_and_swags():
    for k in ['villa12','villa13','villa14','villa15']:
        a=old[k]
        begin('PortTrim'+k,a['at'],a['yaw']);batch('detail')
        for s in S:
            ornate(1.345*s,2.294,.224,lagoon if k!='villa13' else wine)
            if k=='villa14':
                vine(s*3.271,4.934,1.381,1)
                vine(s*3.271,8.032,1.381,0)
        if k=='villa12':
            for s in S:
                with at(5.067*s,0,.107,pi/2*s):
                    for h in [2.88,3.721,6.823]:
                        pipe(spline([(0,h,.053),(.01,h,.593),(-.218,h,.962),(-.71,h,1.06),(-1.58,h,1.071),(-1.794,h,.722)]),.042,brass)
        if k=='villa13':
            for x in [-3.216,0,3.216]:
                with at(x,5.543,.415):
                    for i in range(7):
                        a=.124+i*.414
                        arc(0,0,0,1.17,.115,.124,stone,0,a,a+.38,7)
                    for s in S:
                        pipe(spline([(1.12*s,0,0),(.689*s,.13,0),(.457*s,.408,0),(.448*s,.649,0),(.713*s,.704,0),(.782*s,.534,0),(.623*s,.496,0)]),.034,brass)
        save(smooth=True)

if __name__=='__main__':
    architecture()
    marina()
    plaza()
    court()
    balconies()
    lamps_and_swags()
