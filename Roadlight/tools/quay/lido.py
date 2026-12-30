"""Bake the Meridian quarter. Run at the Godot project root, then bake.gd -- lido."""
from mesh import *
import mesh

S=(-1,1)
ink,blue,slate='1d293e','25475d','465368'
copper,brass,gilt='a45836','da9350','ffd482'
cream,stone,milk='ffe5ba','dfbb97','fff1d9'
teal,mint,coral,wine='176363','63ffdc','ff6353','863644'
oak,walnut,iron='a45732','572f2c','283141'
palettes=[
 ('b85d44',teal,'355567'),('db955e',wine,'38495a'),('d07353','2c455e','347979'),
 ('efbb87','236568','924940'),('9d4b43','435576','31485b'),('d38666','753041','337377'),
 ('c17e56','414461','8c4940'),('f2c58e','304865','297673')]
def panel(x,y,z,w,h,d,c,m=0,b=.025):
    box(x,y,z,w,h,d,c,m,b)

def lantern(x,y,z,k=1):
    # Fluted lower cup, hand-blown pear, double suspended tungsten filament and rain cap.
    old=mesh.kind
    def turn(profile,c,m=1):
        lathe(x,y,z,[(a*k,b*k) for a,b in profile],c,m,12)
    turn([(-.16,.07),(-.12,.09),(-.08,.085),(-.04,.14),(0,.14)],ink)
    turn([(-.05,.144),(-.024,.144)],brass)
    batch('lampglass')
    turn([(0,.11),(.11,.15),(.29,.184),(.35,.164),(.38,.13)],'efcda2',0)
    batch('wick')
    turn([(0,.038),(.08,.04),(.14,.064),(.21,.07),(.26,.045),(.28,.012)],'ffcc77',0)
    batch(old)
    turn([(.36,.20),(.38,.21),(.41,.18),(.45,.106),(.51,.065),(.52,.015)],ink)
    turn([(.365,.212),(.38,.216)],brass)
    for i in range(4):
        a=i*pi/2+.65
        pole((x+.12*k*cos(a),y,z+.12*k*sin(a)),(x+.19*k*cos(a),y+.377*k,z+.19*k*sin(a)),.012*k,brass,1,5)

def rail(x,y,z,w,h=1):
    for j in range(round(w/1.4)+1):
        u=x-w/2+j*w/round(w/1.4)
        box(u,y+h/2,z,.072,h,.072,ink,1)
        box(u,y+h-.094,z,.093,.07,.093,brass,1)
    for b in [.16,.75,1]:
        box(x,y+h*b,z,w+.09,.042,.064 if b<1 else .105,ink if b<1 else brass,1)
    for j in range(round(w/.19)):
        box(x-w/2+(j+.5)*w/round(w/.19),y+.45*h,z,.023,.58*h,.023,ink,1)

def window(x,y,z,w,h,trim=ink,v=0,balcony=False):
    old=mesh.kind
    with at(x,y,z):
        box(0,0,.035,w+.22,h+.21,.09,trim)
        batch('parallax')
        quad((-w/2,-h/2,.084),(w/2,-h/2,.084),(w/2,h/2,.084),(-w/2,h/2,.084),
             ['b15435','377981','875364','d39256','4a6780','a47a44','566848'][v%7])
        batch('detail')
        for s in S:
            box(s*(w/2+.07),0,.102,.114,h+.2,.095,cream)
            box(0,s*(h/2+.093),.133,w+.42,.127,.29,stone)
        box(0,h*.22,.121,w,.055,.076,trim,1)
        box(0,0,.12,.058,h,.079,trim,1)
        if w>2:
            for s in S:box(s*w*.285,0,.115,.039,h,.056,trim)
        if v%3==1:
            box(0,h/2+.204,.13,w+.34,.092,.235,cream)
            panel(0,h/2+.105,.249,.22,.275,.104,brass,1)
        if balcony:
            panel(0,-h/2-.21,.47,w+.76,.188,1.12,stone)
            box(0,-h/2-.32,.45,w+.59,.075,1.01,trim)
            rail(0,-h/2-.116,.95,w+.56,.85)
            for s in S:
                with at(s*(w/2+.28),-h/2-.116,.52,pi*.5):
                    rail(0,0,0,.88,.85)
                    pole((.44,-.58,0),(-.31,-.2,0),.058,brass)
        batch(old)

def cornice(w,d,y,c):
    for off,a,h,col in [(-.23,.13,.27,c),(-.073,.25,.063,brass),(.026,.35,.15,cream),(.148,.47,.115,slate)]:
        box(0,y+off,-d/2,w+a*2,h,d+a*2,col,1 if col==brass else 0)
    batch('detail')
    for x in np.arange(-w/2+.32,w/2,.52):
        box(x,y-.295,.145,.18,.257,.224,stone)
    batch('shell')

def hip(w,d,y,h,col,steep=.72):
    # Folded zink roofs with standing seams, ridge flashing and projecting dormers.
    for i in range(4):
        a,b=(w,d) if i%2==0 else (d,w)
        with at(0,y,-d/2,i*pi/2):
            A=a*.5+.29;B=b*.5+.29
            quad((-A,0,B),(A,0,B),(A*steep,h,B*steep),(-A*steep,h,B*steep),col,12)
            pole((A,0,B),(A*steep,h,B*steep),.055,brass)
            batch('detail')
            for x in np.arange(-A+.42,A,.68):
                pole((x,0,B),(x*steep,h,B*steep),.023,ink,1,4)
            batch('shell')
    panel(0,y+h,-d/2,(w+.58)*steep+.12,.18,(d+.58)*steep+.12,slate,1)
    for x in np.arange(-w*.33,w*.42,3.3):
        panel(x,y+.88,-.43,1.62,1.51,1.21,cream)
        panel(x,y+1.69,-.4,1.92,.14,1.47,col,1)
        window(x,y+.93,.19,.91,1.01,ink,int(x))
    with at(w*.205,y+h,-d*.6):
        panel(0,.58,0,.87,1.67,.64,'ad5c48',3)
        for a in [.99,1.39]:panel(0,a,0,.99,.102,.73,cream)
        for s in S:lathe(.226*s,1.41,0,[(0,.144),(.34,.128),(.38,.16),(.47,.16)],copper,1,9)

def canopy(w,c,y=2.98,z=.12):
    n=round(w/.37)|1
    for j in range(n):
        x=w*((j+.5)/n-.5)
        shade=cream if j%2 else c
        with at(x,y-.235,z+.582,0,.389):
            box(0,0,0,w/n,.052,1.26,shade)
        box(x,y-.552,z+1.151,w/n,.186,.064,shade)
        arc(x,y-.63,z+1.15,0,w/n*.5,.06,shade,0,pi,pi*2,8)
    for s in S:pole((s*(w/2-.09),y-.93,z),(s*(w/2-.09),y-.5,z+1.14),.031,brass)

def shopfront(w,title,col,v):
    panel(0,1.89,.065,w-.3,3.59,.14,col)
    for s in S:
        x=s*(w*.25+.34)
        window(x,1.53,.134,w*.5-1.51,1.98,ink,v+int(s))
        canopy(w*.5-1.1,col,2.88,.23) if v%2 else None
        for a in [.931,w/2-.282]:
            panel(s*a,1.66,.221,.19,3,.244,col)
            for y in [.23,2.92]:panel(s*a,y,.22,.267,.14,.33,brass,1)
        panel(s*.393,1.46,.154,.762,2.77,.116,walnut,5)
        window(s*.393,1.811,.201,.485,1.444,col,2)
        panel(s*.393,.571,.244,.562,.58,.065,col)
        pole((s*.119,.87,.289),(s*.119,1.307,.289),.027,brass)
    panel(0,3.396,.198,w-.27,.844,.311,ink,1,.07)
    for s in S:box(0,3.396+s*.338,.363,w-.48,.036,.046,brass,1)
    letters(0,3.396,.367,min(w*.678,len(title)*.45),.409,title,[mint,gilt,coral,cream][v%4],11,'URWGothic-Demi')
    for s in S:
        for k in range(3):box(s*(w/2-.53-k*.117),3.397,.368,.051,.319-k*.06,.036,brass,1)

def portico(title,col,v):
    # Enamel blade on a paired iron bracket, nested races and a separately glazed pilot.
    with at(-4.427,3.857,.212,pi/2):
        for z in S:
            pole((0,.527,z*.097),(-1.91,.527,z*.097),.043,ink)
            pole((0,.948,z*.097),(-1.119,.527,z*.097),.034,brass)
        for x in [-1.383,-.78]:pole((x,.285,0),(x,.527,0),.033,brass)
        pole((-1.082,-.31,-.122),(-1.082,-.31,.122),.698,col,1,32)
        for s in S:
            with at(-1.082,-.31,.139*s,0 if s==1 else pi):
                arc(0,0,0,.657,.063,.051,brass,1,0,pi*2,32)
                arc(0,0,.014,.572,.024,.042,mint if v%2 else gilt,11,0,pi*2,32)
                letters(0,.071,.031,.413,.541,title[0],cream,9,'C059-Bold')
                for i in range(3):box(0,-.293-i*.056,.05,.481-i*.1,.026,.031,brass,1)

def house_entry(col,v,width=10.5):
    # Townhouse variants replace commercial frontage with recessed fanlights and timber shutters.
    # Reserve the edge pier and downpipe before placing the shutter pair.
    centre=min(3.175,width*.5-1.84)
    panel(0,1.808,.167,2.299,3.516,.358,stone)
    panel(0,1.397,.356,1.834,2.624,.157,col)
    for s in S:
        for i in range(3):
            panel(.414*s,.533+.776*i,.439,.674,.681,.076,ink,5)
            panel(.414*s,.533+.776*i,.471,.573,.583,.065,col)
        pole((.13*s,.922,.586),(.13*s,1.29,.586),.029,brass)
        for y in [.922,1.29]:pole((.13*s,y,.488),(.13*s,y,.586),.026,brass)
        window(s*centre,1.943,.001,1.833,2.2,col,v+int(s))
        for a in S:
            x=s*centre+a*1.183
            box(x,1.943,.097,.377,2.231,.134,col)
            for j in range(14):
                with at(x,.979+j*.145,.169,0,-.38):
                    box(0,0,0,.331,.083,.073,ink)
            for j in [.947,2.957]:box(x,j,.208,.365,.056,.042,brass,1)
        for y in [.233,2.684]:panel(1.114*s,y,.249,.317,.21,.59,cream)
        cyl(s*1.114,1.467,.347,.119,2.344,teal,1)
        pole((1.472*s,1.939,.002),(1.472*s,1.939,.408),.047,brass)
        lantern(1.472*s,2.009,.419,.818)
    with at(0,2.701,.412):
        arc(0,0,0,.834,.151,.207,cream,0)
        for j in range(9):
            a=j*pi/8
            pole((0,0,.01),(.833*cos(a),.833*sin(a),.01),.019,brass)
        panel(0,.26,.068,.582,.296,.105,teal)
        letters(0,.265,.13,.354,.184,str(37+v),gilt,1)

def hotel_trim():
    for s in S:
        with at(s*8.51,0,-4.5,s*pi/2):
            for x in [-3,0,3]:
                for i in [0,1]:
                    window(x,1.668+i*3.272,0,1.753,1.946,teal,i+int(x))
                    if not i:
                        with at(x,0,0):canopy(2.333,teal,2.82,.168)
            for x in [-4.299,-1.515,1.515,4.299]:
                panel(x,3.21,.103,.328,6.39,.279,stone)
                for h in [.419,2.987,3.423,6.115]:panel(x,h,.124,.48,.135,.39,cream)
            panel(0,3.267,.168,9.221,.349,.269,teal)
            for h in [3.118,3.422]:panel(0,h,.279,9.239,.038,.107,brass,1)
            panel(0,5.793,.265,5.96,.596,.251,ink,1,.07)
            letters(0,5.793,.398,5.213,.306,'M E R I D I A N   /   S A L O N',gilt,11,'URWGothic-Demi')
        panel(s*4.943,1.646,.067,.379,3.132,.309,teal)
        panel(s*4.943,1.646,.226,.085,2.824,.064,brass,1)
        for x in [1.722,5.18]:
            pole((x*s,1.832,.177),(x*s,1.832,.482),.04,brass)
            lantern(x*s,1.973,.482,1.182)
    for x in [-7.41,-5.11,-2.81,-.51,1.79]:
        with at(x,3.36,2.429):
            lathe(0,0,0,[(0,.119),(.18,.151),(.29,.103),(2.593,.091),(2.821,.173),(3.009,.211)],teal,1)
            cyl(0,.338,0,.121,.091,brass,1)
            hit(0,1.482,0,.219,2.99,.219)
    panel(0,3.196,2.744,5.398,.617,.197,teal,1,.074)
    letters(0,3.224,2.846,4.98,.286,'H O T E L   /   E N T R Y',cream,11,'URWGothic-Demi')
    for j in range(11):lantern((j-5)*.501,2.842,2.63,.427)
    with at(0,0,-9.02,pi):
        for x in [-6,-3,0,3,6]:
            for j in [0,1]:window(x,1.666+j*3.297,0,1.57,2.041,teal,j-int(x))
        panel(0,3.28,.017,17,.24,.359,stone)

def reception():
    for x in [-2.844,2.844]:
        panel(x,1.753,-8.31,1.381,1.773,.29,oak,5)
        for i in range(6):
            for j in range(4):
                with at(x-.469+.312*j,1.11+i*.253,-8.135):
                    box(0,0,0,.268,.211,.093,walnut,5)
                    box(0,.054,.06,.115,.046,.037,brass,1)
                    if (j*3+i)%4!=1:
                        arc(0,-.008,.082,.031,.012,.017,brass,1,0,2*pi,10)
                        box(0,-.066,.079,.018,.062,.025,brass,1)
    panel(-.494,1.109,-5.928,.654,.039,.399,walnut,5)
    for s in S:
        with at(-.494+.146*s,1.149,-5.928,0,0,s*.092):
            panel(0,0,0,.284,.041,.36,cream,0,.008)
            for i in range(7):box(0,.023,.038*i-.121,.233,.005,.006,oak)
    for i in range(4):
        panel(1.139,1.141+.069*i,-6.061,.472,.066,.384,[teal,wine,walnut,ink][i],0,.017)
        box(1.139,1.146+.069*i,-5.862,.224,.031,.019,brass,1)
    for s in S:
        lathe(2.59*s,1.11,-6.16,[(0,.116),(.097,.165),(.244,.175),(.314,.083),(.406,.099)],teal,10)
        for j in range(9):
            with at(2.59*s,1.439,-6.16,j*2.399):
                h=.27+.15*cos(j)
                pole((0,0,0),(.171,h,0),.008,'506735',0,5)
                with at(.171,h,0,0,0,-.49):
                    for k in range(5):
                        with at(0,0,0,k*1.25664):
                            lathe(.037,0,0,[(0,.009),(.034,.031),(.052,.027)],'eea251' if j%2 else cream,0,5)

def villa(v,title,levels):
    wall,col,roof=palettes[v%8]
    w,d=10.5,9
    h=3.96+levels*3.23
    begin('villa'+str(v));batch('shell')
    box(0,h*.5-1,-d/2,w,h+2,d,wall,3,0,True)
    box(0,-.53,-d/2,w+.22,1.64,d+.21,'966951',4)
    if 8<=v<12:house_entry(col,v)
    else:
        shopfront(w,title,col,v)
        if v%3!=1:portico(title,col,v)
    for i in range(4):
        a,b=(w,d) if i%2==0 else (d,w)
        with at(0,0,-d/2,i*pi/2):
            with at(0,0,b/2):
                for j in range(-1 if i else 0,levels):
                    for k in [-1,0,1]:
                        window(k*a*.309,5.54+j*3.23,.004,1.43,1.976,col,v+j+k+i,i==0 and (k+j+v)%3==0)
                for s in S:
                    box(s*(a/2-.21),h*.5,.054,.31,h,.123,stone)
                    for y in np.arange(.76,h,.77):box(s*(a/2-.21),y,.075,.432,.25,.163,cream)
                if i==0:
                    for s in S:
                        cyl(s*(a/2-.472),h*.5,.175,.068,h,col,1,8)
                        for y in range(1,int(h),2):cyl(s*(a/2-.472),y,.175,.084,.102,brass,1,8)
    for y in [3.949,h-3.23]:box(0,y,-d/2,w+.352,.127,d+.353,cream)
    cornice(w,d,h,col)
    hip(w,d,h+.19,2.31+v%3*.46,roof,.31 if v%2 else .66)
    if v%3==0:
        with at(0,h+.18,.22):
            for k in range(4):
                panel(0,.393+.75*k,-.472,5.45-1.11*k,.76,.99,wall,3)
                panel(0,.741+.75*k,-.47,5.58-1.11*k,.126,1.13,cream)
            arc(0,1.34,.108,.61,.13,.174,cream,0,0,2*pi)
            pole((0,1.34,.07),(0,1.34,.16),.604,col,1,24)
            for s in S:
                with at(0,1.34,.17,0,0,s*pi/4):box(0,0,0,1.14,.05,.07,brass,1)
    save()

def finial(y,r):
    lathe(0,y,0,[(0,r),(.17*r,r*1.07),(.29*r,r*.98),(.37*r,r*.92),(.64*r,r*.89),
        (.92*r,r*.77),(1.2*r,r*.54),(1.37*r,r*.23),(1.54*r,r*.13)],'267171',1,32)
    for j in range(12):
        with at(0,y,0,j*pi/6):
            arc(0,.399*r,0,.91*r,.024*r,.036*r,brass,1,0,pi*.467,10)
    lathe(0,y+1.41*r,0,[(0,.17*r),(.25*r,.17*r),(.3*r,.09*r),(1.25*r,.016*r)],brass,1)
    for j in [.22,.52,.78]:
        cyl(0,y+(1.41+j)*r,0,.24*r*(1-j),.073*r,gilt,11)

def clock(y):
    with at(0,y,0):
        for h,w,c in [(0,5.64,teal),(.28,5.35,brass),(.56,5.03,ink),(5.45,5.27,brass),(5.72,5.61,teal),(6,5.44,cream)]:
            panel(0,h,0,w,.265,w,c,1,.058)
        panel(0,2.88,0,4.76,5.11,4.76,cream,0,.19)
        for i in range(4):
            with at(0,3,0,i*pi/2):
                for s in S:
                    panel(s*2.11,0,2.34,.41,4.58,.37,teal,1)
                    box(s*2.11,0,2.538,.079,4.198,.041,brass,1)
                pole((0,0,2.322),(0,0,2.49),1.943,ink,1,48)
                pole((0,0,2.482),(0,0,2.52),1.683,'ffda8d',9,48)
                for r,k,c in [(1.806,.066,brass),(1.65,.029,gilt),(1.247,.024,copper)]:
                    arc(0,0,2.535,r,k,.055,c,1,0,2*pi,48)
                for j in range(60):
                    with at(0,0,2.565,0,0,j*pi/30):
                        box(0,1.463,0,.088 if j%5==0 else .032,.312 if j%5==0 else .087,.054,ink)
                for j in [0,1]:
                    batch('hour' if j else 'minute')
                    with at(0,0,2.622+.071*j):
                        panel(0,.578-.164*j,0,.103+.064*j,1.69-.377*j,.062,ink,13+j)
                batch('shell')
                pole((0,0,2.693),(0,0,2.811),.171,brass)
        finial(6.1,2.53)

def lobby(j):
    for s in S:
        # Coffered walnut panelling and fluted columns along side aisles.
        for x in [3.88,7.52]:
            panel(x*s,1.54,-3.94,.35,3.17,.351,walnut,5,.07, )
            hit(x*s,1.54,-3.94,.35,3.17,.35)
            for y in [.17,2.98]:panel(x*s,y,-3.94,.494,.28,.494,brass,1)
            for a in [-.096,0,.096]:box(x*s+a,1.62,-3.762,.033,2.48,.043,brass,1)
        for z in [-2.16,-6.33]:
            panel(s*3.88,3.002,z,.23,.285,4.3,walnut,5)
            for x in [2.09,5.66]:
                pole((s*x,2.732,z),(s*x,3.1,z),.028,brass)
                lantern(s*x,2.319,z,.843)
            light(s*3.5,2.27,z,5.18,1.32)
        for i in range(5):
            x=s*(.831+1.64*i)
            panel(x,1.53,-8.656,1.604,2.975,.151,walnut,5)
            panel(x,1.91,-8.514,1.43,1.84,.172,teal)
            for k in S:
                box(x+k*.64,1.895,-8.419,.024,1.644,.025,brass,1)
                box(x,1.895+k*.817,-8.419,1.283,.024,.025,brass,1)
        for z in [-2,-4.3,-6.6]:
            with at(7.31*s,0,z,-s*pi/2):
                for a in S:box(a*.78,.146,0,.121,.27,.5,walnut)
                panel(0,.338,0,1.94,.307,.955,walnut,5,.095)
                panel(0,.738,-.389,1.94,.925,.275,wine if j else teal,0,.124)
                for x in [-.44,.44]:panel(x,.523,.102,.865,.223,.746,wine if j else teal,0,.101)
                for x in S:panel(x*.91,.65,0,.203,.415,.96,oak,5,.078)
                hit(0,.54,0,1.96,1.08,.968)
                lathe(0,0,1.38,[(0,.28),(.085,.28),(.173,.073),(.61,.065),(.66,.35)],brass,1)
                cyl(0,.676,1.38,.547,.103,walnut,5,24)
                cyl(0,.734,1.38,.483,.021,'efa35f',1,24)
                hit(0,.361,1.38,1,.745,1)
                for k in S:
                    lathe(.23*k,.751,1.38,[(0,.057),(.137,.067),(.144,.051),(.133,.048)],cream,10,10)
        for x in [2.66,2.77]:box(s*x,.022,-4.27,.038,.012,8.36,brass,1)
    panel(0,.012,-4.211,5.83,.015,8.471,'783544' if j else '21605e')
    if not j:
        reception()
        panel(0,.521,-6.16,5.72,1.02,.922,walnut,5,.098)
        panel(0,1.041,-6.16,5.852,.129,1.084,stone,4,.05)
        for i in range(-18,19):box(i*.144,.58,-5.686,.073,.828,.045,oak,5)
        for y in [.175,.92]:panel(0,y,-5.661,5.63,.042,.067,brass,1)
        hit(0,.54,-6.16,5.86,1.09,1.08)
        for i in range(2):
            with at(1.93*(-1)**i,1.11,-6.1):
                lathe(0,0,0,[(0,.214),(.044,.211),(.088,.058),(.342,.044),(.374,.118)],brass,1)
                lathe(0,.332,0,[(0,.284),(.164,.277),(.229,.196)],teal,1,16,.52)
        lathe(.38,1.11,-5.89,[(0,.111),(.048,.11),(.137,.066),(.151,.026),(.169,.048)],brass,1)
    letters(0,1.995,-8.364,4.43,.442,'S A L O N' if j else 'M E R I D I A N',gilt,9,'C059-Bold')

def gallery_trim():
    # Bronze spandrel on the street face of the stair. The upper edge follows
    # the pitch below the nosings, leaving the full ascent and landing clear.
    old=mesh.kind
    batch('shell')
    a,b=3.424,8.88
    def grade_at(x):return (9.1-x)*3.36/5.7
    quad((a,.025,2.686),(b,.025,2.686),(b,grade_at(b)-.073,2.686),
         (a,grade_at(a)-.073,2.686),'285457',1)
    batch('detail')
    for y,r,c in [(-.048,.074,teal),(-.128,.023,brass)]:
        pole((a,grade_at(a)+y,2.716),(b,grade_at(b)+y,2.716),r,c,1,10)
    panel(6.05,.104,2.729,5.251,.184,.123,ink,1)
    box(6.05,.213,2.739,5.193,.025,.079,brass,1)
    for i in range(3):
        x=4.178+1.344*i
        y=1.523-i*.608
        # Arched grilles with radial bars above the vertical pickets.
        with at(x,y,2.704):
            r=.472
            h=y-.244
            box(0,-h/2,.012,2*r,h,.032,ink,1)
            pts=[(0,0,.029)]+[(r*cos(t),r*sin(t),.029) for t in np.linspace(0,pi,17)]
            emit(pts,[(0,j,j+1) for j in range(1,17)],ink,1)
            arc(0,0,.049,r,.061,.083,brass,1,n=20)
            for j in range(1,8):
                t=j*pi/8
                pole((0,0,.047),(r*cos(t),r*sin(t),.047),.014,brass,1,5)
            for s in S:
                box(s*(r+.03),-h*.5,.045,.066,h,.087,brass,1)
            for u in range(-3,4):
                box(u*.119,-h*.5,.052,.021,h,.041,slate,1)
            box(0,0,.063,1.043,.043,.052,brass,1)
    # Return at the open west end of the upper gallery.
    with at(-8.469,3.36,1.336,pi/2):
        rail(0,0,0,2.46,.99)
        hit(0,.484,0,2.46,.974,.102)
    for z in [.929,2.631]:
        for j in range(21):
            x=9.1-(j+.5)*5.7/21
            top=grade_at(x)
            if j%3!=1:
                box(x,top+.514,z,.032,.858,.032,ink,1)
        for j in range(8):
            x=9.1-j*5.7/7
            lathe(x,j*.48+.948,z,[(0,.063),(.064,.076),(.089,.046),(.141,.027)],brass,1,8)
    for x in [-8.,-4.,2.98]:
        for s in S:
            if abs(x+s*.774+2.551)>5.91:continue
            with at(x,3.106,2.339):
                arc(.781*s,-.679,0,.586,.096,.14,teal,1,
                    pi/2 if s>0 else 0,pi if s>0 else pi/2,14)
                pole((s*.173,-.647,0),(s*.726,-.055,0),.027,brass,1,7)
    batch(old)


def hotel():
    begin('LakesideInn',(17,0,-78.7),-pi/2)
    for j in [0,1]:
        with at(0,.066+j*3.294,0):
            batch('shell')
            box(0,-.109,-4.5,17,.218,9,'d8ad86',4)
            hit(0,-.109,-4.5,17,.218,9,True)
            box(0,1.56,-8.89,17,3.22,.22,teal,0,0,True)
            for s in S:
                box(8.39*s,1.55,-4.5,.22,3.21,9,'ad533e',3,0,True)
                for x in (3.13,6.71):glazed_bay(x*s)
                panel(s*1.331,1.54,.061,.209,3.11,.24,teal)
                panel(s*1.338,1.54,.181,.052,2.81,.044,brass,1)
            panel(0,2.925,.006,2.65,.386,.248,teal)
            for x in range(-3,4):panel(x*.318,2.91,.141,.196,.134,.063,gilt,1)
            batch('room')
            lobby(j)
    batch('shell')
    hotel_trim()
    gallery_trim()
    # Gallery slab is cut away over the stair flight; front lobby path remains open.
    panel(-2.551,3.237,1.322,11.91,.245,2.72,cream,0,.047)
    hit(-2.551,3.235,1.322,11.91,.25,2.72,True)
    rail(-2.58,3.36,2.594,11.77,.99)
    hit(-2.58,3.844,2.594,11.77,.974,.109)
    for x in [-8,-4,2.98]:
        lathe(x,0,2.339,[(0,.292),(.44,.292),(.51,.181),(2.72,.166),(2.898,.269),(3.146,.291)],teal,1)
        for y in [.452,2.714,2.89]:cyl(x,y,2.339,.259,.079,brass,1)
        hit(x,1.54,2.339,.412,3.1,.417)
    for j in range(21):
        h=(j+1)*.16
        x=9.1-(j+.5)*5.7/21
        box(x,(h-.046)/2,1.78,5.7/21,h-.046,1.791,stone,7)
        panel(x,h-.025,1.78,.311,.054,1.852,cream,7,.011)
    for z in [.929,2.631]:
        for j in range(8):
            x=9.1-j*5.7/7
            cyl(x,j*.48+.495,z,.043,1,ink,1)
        for h in [.37,.944]:pole((9.1,h,z),(3.4,h+3.36,z),.055,brass)
        with at(6.25,2.159,z,0,0,-atan2(3.36,5.7)):hit(0,0,0,6.64,.894,.075)
    # Set back upper suites, layered copper mansard and public timepiece.
    box(0,6.54,-3.31,17.45,.287,11.741,teal,1)
    for y in [6.38,6.66]:panel(0,y,-3.31,17.624,.078,11.91,brass,1)
    box(0,9.977,-4.5,17,6.65,9,'bc5e41',3,0,True)
    for i in range(4):
        with at(0,0,-4.5,i*pi/2):
            w,d=(17,9) if i%2==0 else (9,17)
            with at(0,0,d/2):
                for j in range(2):
                    for k in range(-2+i%2,3-i%2):
                        window(k*3.032,8.238+j*3.239,0,1.633,2.11,teal,j+k,i==0 and abs(k)==2)
                for s in S:panel(s*(w/2-.276),10,.078,.37,6.6,.177,cream)
    cornice(17,9,13.29,teal)
    hip(17,9,13.47,2.96,'2a5961')
    with at(0,0,-3.27):clock(16.331)
    for x in [-6.35,6.35]:
        with at(x,0,1.629):
            lathe(0,6.61,0,[(0,.96),(.31,1.236),(.62,1.232),(1.31,.95),(1.37,.921)],teal,1,24)
            finial(7.993,1.07)
    panel(0,6.19,2.623,10.51,1.33,.431,ink,1,.184)
    for s in S:panel(0,6.19+s*.564,2.844,10.11,.046,.067,gilt,11)
    letters(0,6.19,2.852,8.89,.741,'M E R I D I A N',gilt,11,'C059-Bold')
    # Cantilever the blade sign from both floors. Keep the sockets on the
    # outside pier, clear of the lit hotel windows and their balconies.
    for y in [8.484,12.948]:
        panel(7.93,y,.192,.342,.61,.28,teal,1,.038)
        pole((7.93,y,.221),(7.93,y,.662),.081,brass)
        pole((7.93,y-.226,.223),(7.93,y,.588),.043,ink)
    with at(7.93,10.71,1.57,pi/2):
        panel(0,0,0,2.22,6.362,.442,teal,1,.182)
        for s in S:
            with at(0,0,0,0 if s==1 else pi):
                for i,c in enumerate('HOTEL'):letters(0,2.23-1.11*i,.232,.766,.85,c,coral,11,'URWGothic-Demi')
                for k in S:box(k*.925,0,.229,.04,5.848,.048,brass,1)
    save()

# One compact local edit of the game's own control samples. Never touch the master height raster.
def ease(a,b,t):
    t=min(max((t-a)/(b-a),0),1)
    return t*t*(3-2*t)
def route(t):
    return -66-28*ease(88,156,t)+21*ease(181,281,t)-7*ease(284,355,t)
heightmap=np.fromfile('data/map/nz_south_height.bin','<f4').reshape(1000,1600)
out=Path('assets/lido')
out.mkdir(exist_ok=True)
edits=[]
for j in range(265,300):
    for i in range(750,795):
        t=7950-i*16000/1599
        z=j*10000/999-2912.5
        weight=(1-ease(32,60,abs(z-route(t))))*(1-ease(384,406,t))
        if not weight or t<66:continue
        target=2.92*ease(72,139,t)-9.51*ease(176,328,t)
        old=heightmap[j,i]
        if abs(target-old)<.006:continue
        heightmap[j,i]=old+(target-old)*weight
        edits.append([j*1600+i,round(float(heightmap[j,i]),5)])
if __name__=='__main__':(out/'grade.json').write_text(json.dumps(edits,separators=(',',':')))
def grade(t,z=None):
    u=(7950-t)*1599/16000
    v=((route(t) if z is None else z)+2912.5)*999/10000
    i,j=int(u),int(v)
    return float(np.array([1-v+j,v-j])@heightmap[j:j+2,i:i+2]@[1-u+i,u-i])
mask=np.zeros((192,480),'u1')
def paved(x,z,w,d):
    i,j=round(x)+440,round(z)+160
    mask[max(j-d,0):j+d+1,max(i-w,0):i+w+1]=1
def asphalt(t):return grade(t)+.043+.125*ease(37,69,t)
def camber(t,s):
    # Lower the kerb at pedestrian crossings and both plazas.
    dist=min(abs(t-c) for c in [37,81,162,246,332,365])
    return asphalt(t)+(.017+.098*ease(1.6,3.15,dist))*ease(4.53,4.83,abs(s))
def streetlight():
    lathe(0,0,0,[(0,.251),(.17,.247),(.23,.188),(.8,.143),(.955,.098),(3.77,.075),(3.89,.142),(4,.112)],ink,1,12)
    for y,r in [(.2,.205),(.782,.163),(.941,.132),(3.45,.113),(3.819,.136)]:
        cyl(0,y,0,r,.062,brass,1)
    pole((0,3.372,0),(.564,3.92,0),.041,brass)
    pole((0,3.906,0),(.844,3.906,0),.07,teal)
    lantern(.764,4.073,0,1.38)
    hit(0,1.783,0,.31,3.566,.31)

def road():
    for start,end in [(37,90),(90,143),(143,196),(196,249),(249,302),(302,365)]:
        begin('boulevard'+str(start))
        for t in range(start,end):
            paved(-t,route(t),2,11)
            def strip(l,r,c,m,offset=0):
                def p(u,s):return (-u,camber(u,s)+offset,route(u)+s)
                quad(p(t,l),p(t+1,l),p(t+1,r),p(t,r),c,m)
            batch('walk')
            strip(-4.34,4.34,'545260',8)
            cross=any(t in (a-1,a) for a in [81,162,246,332])
            for s in S:
                for a,b,col,m in [(4.34,4.53,'79747a',7),(4.53,4.83,'e9d4b9',7),(4.83,5.16,'827572',7),(5.16,8.33,'cebca9',7),(8.33,8.52,'867472',7),(8.52,10.55,'bdab96',7)]:
                    strip(*sorted([s*a,s*b]),col,m)
                def edge(u):return (-u,camber(u,10.55),route(u)+s*10.55)
                a,b=edge(t),edge(t+1)
                batch('shell')
                pts=[a,b,np.subtract(b,[0,.69,0]),np.subtract(a,[0,.69,0])]
                quad(*(pts if s==1 else pts[::-1]),'917d72',3)
                if not cross:strip(*sorted([4.069*s,4.166*s]),milk,0,.009)
                if t%4==0 and not cross:
                    strip(*sorted([s*4.53,s*4.83]),'f7dcc1',0,.004)
            if cross:
                for i in range(-5,6):strip(i*.738-.189,i*.738+.189,cream,0,.012)
            elif t%6<3 and t<356:strip(-.059,.059,'ffc16a',0,.012)
        for t in range(start+7,end,18):
            if t==80:t=76
            for s in S:
                with at(-t,camber(t,5.59),route(t)+s*5.59,s*pi/2):
                    batch('detail')
                    streetlight()
                    if t%3==0:light(.714,3.936,0,6,.78)
                with at(-t,camber(t,4.43)+.013,route(t)+s*4.43,atan2(route(t+1)-route(t-1),2)):
                    box(0,0,0,.708,.022,.185,ink,1)
                    for k in range(-5,6):box(.064*k,.018,0,.026,.02,.17,slate,1)
        for t in range(start+14,end,18):
            if min(abs(t-i) for i in [65,81,142,162,198,246,277,315,332,361])<4:continue
            for s in S:
                mesh.info.setdefault("trees",[]).append([-t,camber(t,5.82),route(t)+s*5.82,5.14+.9*cos(t*s*.17),int(t+s)%4])
        save()
    # Relieved limestone curb courses and twin brass tactile lines at old crossings.
    for s in S:
        begin('coursing'+str(s))
        for a,b in [(-92,-70.5),(-61.5,-26.5),(-17.5,17.5),(26.5,48)]:
            batch('shell')
            for side in S:
                x=s*(17+side*11.85)
                n=round(b-a-5.16)
                for k in range(n):
                    panel(x,.069,a+2.58+(k+.5)*(b-a-5.16)/n,.293,.113,(b-a-5.16)/n-.015,'dcccb8',7,.024)
            for z,sg in [(a,1),(b,-1)]:
                for k in range(19):
                    panel(s*(8+k),.073,z+sg*.149,.978,.094,.285,'e6cfb6',7)
                for x,dx in [(7.53,-1),(26.47,1)]:
                    for k in range(7):
                        q=(k+.5)*pi/14
                        with at(s*(x+2.382*cos(q)*dx),.067,z+sg*(2.53-2.382*sin(q)),atan2(s*dx*cos(q),-sg*sin(q))):
                            panel(0,0,0,.524,.083,.28,'e7d4be',7,.021)
                batch('detail')
                for k in range(6):
                    panel(s*(7.06+.353*k),.069,z+sg*.68,.337,.035,.436,'e4ad53',10,.009)
                    for j in range(4):
                        for l in range(4):cyl(s*(6.944+.353*k+.076*j),.091,z+sg*(.534+l*.095),.019,.017,gilt,1,6)
                batch('shell')
        save()

def rows():
    # Repeated references share mesh buffers; place each on a level stone plinth.
    for v,(name,levels) in enumerate(zip(['P A N E','LUMEN','R O S A','BELLINI','RADIO','S U D','ATELIER','MOKA'],[2,3,1,2,3,2,1,2])):
        villa(v,name,levels)
    for v,(name,levels) in enumerate([('',2),('',1),('',2),('',3),('MARINA',1),('VELA',2),('FARO',1),('LIDO',2)],8):
        villa(v,name,levels)
    placed=set()
    n=0
    for side,places in [(-1,[45,57,69,104,119,143,155,168,186,224,239,254,269,308,323,339,352,374,387]),
                        (1,[46,59,72,99,116,132,149,176,192,208,235,251,267,302,319,335,348,375,388])]:
        for j,t in enumerate(places):
            v=(j*5+(2 if side==1 else 0)+j//8)%8
            if t>=370:v=12+(2 if side==1 else 0)+int(t==388 or t==387)
            elif (j+int(side==1))%3==1:v=8+(j+(2 if side==1 else 0))%4
            k=0 if t>=370 else (route(t+4)-route(t-4))/8
            yaw=atan2(k,1)+(pi if side==1 else 0)
            z=route(t)+side*((20.25 if t>=370 else 10.41)+(j%3)*.49)
            y=max(camber(t-5,9),camber(t+5,9))+.046
            if t>=370:y=-6.18
            place=(-t,y,z)
            if v not in placed:
                placed.add(v)
                manifest['villa'+str(v)].update(at=place,yaw=yaw)
            else:
                manifest['residence'+str(n)]=dict(prototype='villa'+str(v),at=place,yaw=yaw)
            n+=1
            paved(-t+sin(yaw)*-4,z-cos(yaw)*4,8,8)
            begin('terrace'+str(n),place,yaw);batch('shell')
            box(0,-.68,-4,11.1,1.34,10.99,'9a7060',3)
            panel(0,-.085,-4,11.21,.172,11.35,stone,7)
            hit(0,-.105,-4,11.21,.212,11.35,True)
            for a in range(3):
                panel(0,-.13-a*.146,1.819+a*.31,2.81-a*.133,.215,.411,'dac6ae',7)
            for s in S:
                panel(s*4.136,.102,1.278,2.384,.264,.559,slate,1)
                panel(s*4.136,.276,1.278,2.46,.119,.642,cream)
                mesh.info.setdefault('gardens',[]).append([s*4.136,.311,1.278])
            save()
    assert placed==set(range(16)),placed
    # Additional elevations of existing blocks.
    for i,(x,z,s,w,d,h) in enumerate([(-9.8,-6.2,1,15,12,7.6),(-10.7,9.4,1,14,12,7.6),
        (-9.9,-38.7,1,17,14,11.05),(-10.8,-54.8,1,14,12,7.6),(10.3,-38.6,-1,16,13,7.6),
        (9.6,-54.7,-1,14.6,12,7.6),(-14.5,-80,1,16,13,7.6),(-51,-22,1,16,13,7.6),(11.6,37,-1,15.5,13,7.6)]):
        begin('attic'+str(i),(x,h+.065,z),s*pi/2);batch('shell')
        a,b=w-1.31,d-1.22
        wall,col,roof=palettes[i%8]
        with at(0,0,-.62):
            height=[3.55,.86,.92,6.64,3.64,.93,3.59,1.15,3.59][i]
            box(0,height/2,-b/2,a,height,b,wall,3)
            if height>2:
                for side in range(4):
                    with at(0,0,-b/2,side*pi/2):
                        for y in np.arange(1.96,height,3.1):
                            for xx in [-.33,0,.33]:
                                window(xx*(a if side%2==0 else b),y,(b if side%2==0 else a)/2,1.74,1.95,col,i+side,side==0 and xx==0)
            cornice(a,b,height,col)
            hip(a,b,height+.17,2.54,roof,.51 if i%2 else .749)
        save()

def compass_paving():
    # A single tessellated surface. Cut the field back wherever an inlay
    # passes, including the hub, tick marks and four long points.
    from shapely import Point, Polygon, box as rectangle
    def fill(g,col,m):
        for tri in shapely.constrained_delaunay_triangles(g).geoms:
            if tri.area<1.e-8:continue
            v=list(tri.exterior.coords)[:3]
            if shapely.is_ccw(tri.exterior):v.reverse()
            emit([(x,0,z) for x,z in v],[[0,1,2]],col,m)
    field=shapely.set_precision(rectangle(-16,-16,16,16),.00001)
    def inlay(g,col,m=1):
        nonlocal field
        g=shapely.set_precision(g,.00001)
        fill(field & g,col,m)
        field=field-g
    def disc(r):return Point(0,0).buffer(r,quad_segs=32)
    def ray(a,r):return (r*sin(a),-r*cos(a))
    inlay(disc(.394),teal)
    inlay(disc(.487),brass)
    for j in range(16):
        a=j*pi/8
        base=ray(a,.24)
        tip=ray(a,6.837 if j%4==0 else 4.345 if j%2==0 else 2.767)
        for s in S:
            shoulder=ray(a+s*pi/16,1.622)
            inlay(Polygon([base,shoulder,tip]),(cream if j%2==0 else gilt) if s>0 else ('bd8048' if j%2==0 else teal))
    for r,w,col in [(7.79,.08,brass),(7.29,.193,cream),(4.79,.058,brass),(4.53,.112,stone),(2.066,.052,brass)]:
        inlay(disc(r+w)-disc(r),col)
    for j in range(64):
        a=j*pi/32
        r=6.884 if j%4==0 else 7.029
        w=.011 if j%4==0 else .005
        inlay(Polygon([ray(a-w,r),ray(a+w,r),ray(a+w,7.252),ray(a-w,7.252)]),cream if j%4==0 else brass)
    inlay(disc(7.85),'45535b',7)
    fill(field,'716a70',7)
    assert abs(field.area+disc(7.87).area-1024)<.001

def harbour(district=False):
    # Turning court with a sheltered lakeside colonnade and radial signal lantern.
    begin('Pontile',(-381,-6.413,-80))
    batch('shell')
    paved(-383,-80,20,21)
    panel(0,-.291,0,32,.318,32,'716a70',7)
    compass_paving()
    hit(0,-.225,0,32,.45,32,True)
    for s in S:
        panel(0,-.204,s*17.252,32,.72,5.534,'d1b6a1',7)
        hit(0,-.19,s*17.252,32,.69,5.53,True)
        for j in range(-13,14):
            panel(j,.092,s*14.491,.986,.18,.24,stone)
        for x in range(-12,13,6):
            with at(x,.155,s*15.36,s*pi/2):streetlight()
    # Boardwalk doors open straight through the shelter toward the existing jetty.
    panel(-18.9,-.285,0,6.416,.721,38.97,oak,5)
    hit(-18.9,-.285,0,6.416,.721,38.97,True)
    for i in range(-49,50):box(-18.9,.078,i*.39,6.363,.009,.016,walnut)
    if district:
        for j in range(-49,50):
            for x in [-21.74,-16.12]:
                cyl(x,.086,j*.39+.149,.022,.009,iron,1,8)
    for z in [-18,-14,-10,-6,-2,2,6,10,14,18]:
        lathe(-22,-1,z,[(0,.166),(1.37,.152),(1.45,.186),(1.52,.164)],walnut,5,10)
        cyl(-22,.41,z,.18,.127,brass,1)
    for j in range(-4,5):
        if j==-2:continue
        pole((-22,.381,j*4-2),(-22,.29,j*4),.031,cream)
        pole((-22,.29,j*4),(-22,.381,j*4+2),.031,cream)
    for z in [-10.586,-5.414,-.242]:
        for x in [-16.77,-21.398]:
            lathe(x,.067,z,[(0,.374),(.752,.353),(.932,.229),(3.3,.191),(3.65,.346),(3.891,.37)],teal,1)
            hit(x,1.877,z,.588,3.75,.588)
            for h in [.83,3.531]:cyl(x,h,z,.32,.1,brass,1)
    with at(-19.084,0,-5.414,pi*.5):
        for s in S:
            for x in [-2.586,2.586]:
                arc(x,2.281,s*2.32,2.251,.255,.385,teal,1,.58,pi-.58)
                arc(x,2.281,s*2.54,2.371,.056,.061,gilt,1,.58,pi-.58)
            panel(0,4.123,s*2.681,11.54,.425,.341,teal,1)
            panel(0,4.836,s*2.66,11.225,.727,.573,teal)
        panel(0,5.206,0,11.911,.176,6.862,brass,1)
        for a in range(-14,15):
            for side in S:
                with at(a*.382,6.26,side*1.7,0,side*.522):
                    box(0,0,0,.374,.104,4.035,'77b4c1',6)
                    box(.182,0,0,.041,.166,4.035,teal,1)
        panel(0,7.245,0,11.621,.203,.314,teal,1)
        for side in S:
            with at(0,4.721,0,0 if side>0 else pi):
                panel(0,0,3.033,7.65,1.121,.238,ink,1,.091)
                letters(0,0,3.163,6.94,.537,'W A K A   /   0 1',mint,11,'URWGothic-Demi')
        for x in [-2.57,2.57]:
            cyl(x,4.46,0,.032,1.481,brass)
            lantern(x,3.145,0,1.219)
            light(x,3.2,0,5,1.2)
    # Ribbed breakwater beacon, glazed Fresnel housing, rotating shutter band.
    with at(-18.84,.068,10):
        lathe(0,0,0,[(0,3),(.51,3),(.76,2.61),(1.38,2.58),(1.66,2.245),(8.87,1.62),(9.124,2.16),(9.683,2.32)],cream,21,48)
        # Cut-stone foot, patinated straps and mitred flashing. Each course
        # follows the circumference even on the splayed shoulder.
        for i in range(32):
            with at(0,0,0,i*pi/16):
                pole((0,.137,3.025),(0,.137,2.972),.049,brass,1,8)
                pole((0,.963,2.622),(0,.963,2.566),.038,brass,1,8)
        for y,r in [(.287,3.019),(.733,2.681),(1.053,2.626),(1.664,2.268),(8.615,1.701)]:
            lathe(0,y,0,[(-.048,r-.04),(-.027,r+.039),(.028,r+.043),(.054,r-.031)],brass,1,48)
        for i in range(4):
            with at(0,0,0,i*pi/2):
                with at(0,2.734,2.16,0,-.085):
                    panel(0,0,0,.951,1.19,.154,teal,1,.064)
                    panel(0,0,.082,.83,1.062,.05,brass,1,.025)
                    panel(0,0,.115,.754,.997,.039,ink,1,.021)
                    for k in range(8):
                        with at(0,(k-3.5)*.111,.153,0,.38):panel(0,0,0,.64,.059,.098,teal,1,.012)
        hit(0,4.66,0,4.13,9.32,4.13)
        # Follow the conical wall. A cylindrical stripe intersects the wider
        # bottom course, exposing alternating teeth of masonry.
        lathe(0,4.829,0,[(-.701,2.068),(.701,1.946)],wine,1,48)
        for y,r in [(4.128,2.068),(5.53,1.946)]:
            lathe(0,y,0,[(-.049,r-.024),(-.031,r+.031),(.031,r+.031),(.051,r-.026)],brass,1,48)
        for y,r,h,c in [(.49,3.05,.159,teal),(1.273,2.65,.293,teal),(8.904,2.185,.276,teal),(9.46,2.359,.147,brass),(9.75,2.58,.197,teal)]:
            cyl(0,y,0,r,h,c,1,32)
        for i in range(16):
            with at(0,0,0,i*pi/8):
                cyl(2.364,10.284,0,.033,.99,ink,1)
                if i%4==0:
                    with at(0,6.661,1.824):window(0,0,0,.702,1.36,teal,i)
                if i%2==0:cyl(1.404,11.346,0,.09,3.28,ink,1)
        with at(0,10.742,0,0,pi/2):arc(0,0,0,2.31,.103,.091,brass,1,0,2*pi,48)
        batch('lampglass')
        cyl(0,11.389,0,1.403,3.181,'d1eeed',0,24)
        batch('wick')
        for i in range(-6,7):
            cyl(0,11.397+i*.179,0,.98-.012*i*i,.159,'ffcf89',0,24)
        batch('shell')
        cyl(0,13.021,0,1.9,.21,teal,1,24)
        finial(13.103,1.74)
    save()

def glazed_bay(x):
    with at(x,0,0):
        for y,h in [(.236,.472),(2.939,.552)]:
            box(0,y,-.1,3.58,h,.22,stone)
        for s in S:
            box(1.538*s,1.562,-.091,.504,2.211,.24,stone)
            panel(1.317*s,1.562,.028,.114,2.263,.19,teal)
        hit(0,1.562,-.091,3.58,3.124,.229)
        box(0,1.566,0,2.577,2.201,.029,'83becf',6)
        for a in [-.63,0,.63]:box(a,1.562,.047,.065,2.21,.089,teal,1)
        for y in [.447,2.133,2.641]:box(0,y,.048,2.656,.086,.118,teal,1)

def promenade():
    # Raised cast-metal portal gives the lake turn its own silhouette.
    begin('ViaWaka',(-40.45,camber(40,6),-66),pi/2)
    batch('shell')
    for side in S:
        with at(side*5.897,0,0):
            lathe(0,0,0,[(0,.544),(.2,.523),(.242,.451),(1.12,.369),(1.36,.241),(6.67,.176),(7.044,.35),(7.22,.224)],teal,1,12)
            hit(0,3.56,0,.826,7.09,.826)
            for y,r in [(.194,.502),(1.181,.371),(1.455,.26),(5.11,.241),(6.655,.261)]:cyl(0,y,0,r,.088,brass,1)
            lantern(0,7.37,0,1.414)
            for z in S:
                pole((0,4.38,.112*z),(-side*1.933,5.854,.112*z),.066,brass)
                pole((0,4.87,.112*z),(-side*1.331,5.809,.112*z),.036,brass)
    for h,r,c in [(5.89,.126,ink),(6.59,.088,teal)]:
        pole((-5.94,h,0),(5.94,h,0),r,c)
    panel(0,6.217,0,6.856,1.3,.423,teal,1,.18)
    panel(0,6.217,0,6.588,1.089,.47,ink,1,.139)
    for s in S:
        with at(0,6.211,0,0 if s==1 else pi):
            letters(0,0,.243,5.528,.556,'V I A   W A K A' if s==1 else 'O L D   T O W N',gilt,11,'URWGothic-Demi')
            for j in S:
                for k in range(3):
                    panel(j*(3.51+.29*k),0,.031,.135,.85-.16*k,.181,brass,1)
            for j in range(3):
                arc(0,.637,.014,1.01+.173*j,.046,.059,brass,1,0,pi,32)
            for j in range(11):
                a=j*pi/10
                pole((0,.621,0),(.998*cos(a),.621+.998*sin(a),0),.027,brass)
    save()
    # Bench ends and lettered enamel ferry stops are in the outer furnishing strip.
    for t,s in [(65,1),(142,-1),(198,1),(277,-1),(315,1),(361,-1)]:
        yaw=atan2(route(t+1)-route(t-1),2)+(pi if s==1 else 0.)
        begin('stop'+str(t),(-t,camber(t,5.708),route(t)+s*5.708),yaw)
        batch('detail')
        for j in range(5):
            panel(0,.547,-.27+j*.126,2.12,.087,.115,oak,5)
            with at(0,.661+j*.117,.285+j*.021,0,.171):panel(0,0,0,2.12,.106,.067,'aa6542',5)
        for a in S:
            with at(.895*a,0,0,pi/2):
                arc(0,.491,0,.237,.056,.073,teal,1,0,pi,14)
                for b in S:
                    lathe(b*.226,-.15,0,[(0,.081),(.227,.074),(.262,.048),(.628,.053)],ink,1,8)
                    cyl(b*.226,.396,0,.074,.062,brass,1)
                pole((-.239,.491,0),(-.368,1.186,0),.037,teal)
        hit(0,.492,0,2.141,.979,.657)
        with at(1.691,0,0,pi/2):
            lathe(0,-.148,0,[(0,.176),(.293,.176),(.399,.086),(3.376,.057)],teal,1)
            hit(0,1.559,0,.163,3.13,.163)
            for b in S:
                with at(0,0,0,(1-b)*pi/2):
                    pole((0,2.85,0),(0,2.85,.152),.433,teal,1,28)
                    arc(0,2.85,.141,.391,.031,.058,brass,1,0,pi*2)
                    letters(0,2.861,.159,.471,.378,'01',cream,9)
                    panel(0,2.069,.086,.982,.427,.094,cream)
                    letters(0,2.061,.137,.781,.173,'FERRY',teal,1)
        save()

if __name__=='__main__':
    hotel()
    rows()
    road()
    promenade()
    harbour()
    mask.tofile(out/'paved.bin')
