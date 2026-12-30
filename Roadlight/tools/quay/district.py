"""Lake Waka, Southern Electric district. Run from project root then bake.gd."""
from mesh import *
import mesh

ink='233048'; slate='41495d'; dark='192339'; band='523744'; oak='9c5338'
gold='e5a852'; copper='ae673e'; ivory='ffe4af'; stone='ebc79d'; red='b53f3b'
jade='156369'; mint='60f5db'; ice='caeff2'; warm='ffb24d'; white='fff1cc'
coral='ff5445'; navy='243851'; steel='688599'; glass='77c1cf'
serif='C059-Bold'; deco='URWGothic-Demi'; script='Z003-MediumItalic'
S=(-1,1)
def rail(x,y,z,w):
    for a in (-.48,.48):
        box(x+w*a,y+.48,z,.07,.98,.08,ink,1,.01)
        cyl(x+w*a,y+.99,z,.06,.05,gold,1)
    for h in [.12,.83,.95]:box(x,y+h,z,w,.052,.06,gold if h==.95 else ink,1,.009)
    n=int(w/.18)
    for i in range(1,n):box(x+w*(i/n-.5),y+.46,z,.028,.68,.038,ink,1)
    for s in S:
        with at(x+s*.15,y+.48,z+.035,roll=s*.42):
            box(0,0,0,.04,.7,.037,gold,1)
    hit(x,y+.49,z,w,.98,.07)

def fan(x,y,z,r,c):
    arc(x,y,z,r,.035,.045,c)
    for i in range(9):
        a=i*pi/8
        pole((x,y,z),(x+r*cos(a),y+r*sin(a),z),.018,c)
    arc(x,y,z,r*.39,.038,.055,c)

def bulb(x,y,z,r,h):
    old=mesh.kind
    batch('lampglass')
    lathe(x,y,z,[(-.5*h,.28*r),(-.38*h,.8*r),(-.14*h,r),(.27*h,.97*r),(.5*h,.56*r)],ivory,0,10)
    batch('wick')
    lathe(x,y,z,[(-.32*h,.18*r),(-.17*h,.43*r),(.13*h,.37*r),(.4*h,.19*r)],warm,0,8)
    batch(old)
    cyl(x,y+.51*h,z,r*.68,h*.16,copper,1,10)

def sconce(x,y,z):
    box(x,y,z,.32,1.04,.14,ink,1,.045)
    for h,r in [(-.39,.1),(-.29,.15),(.29,.15),(.38,.1)]:
        cyl(x,y+h,z+.12,r,.08,gold,1)
    bulb(x,y,z+.12,.129,.54)
    for s in S:box(x+s*.094,y,z+.22,.019,.64,.02,copper,1)

def medallion(x,y,z,r,word,color):
    with at(x,y,z,0,pi/2):
        cyl(0,0,0,r,.14,ink,1,40)
    arc(x,y,z+.08,r-.05,.035,.03,gold,1,0,2*pi,40)
    letters(x,y,z+.105,r*1.41,r*.88,word,color,2,deco)

def crown(y,w,d,c):
    for dy,p,h,co in [(0,.09,.38,c),(.23,.16,.12,gold),(.4,.28,.26,ink),(.57,.36,.095,stone)]:
        box(0,y+dy,-d/2,w+p*2,h,d+p*2,co,1 if co==gold else 0,.038)
    for z in [-d-.19,.19]:
        for i in range(int(w/.52)):
            box((i+.5)*w/int(w/.52)-w/2,y+.05,z,.16,.26,.19,stone,0,.018)

def wallpane(x,y,z,w,h,trim,upper=False):
    box(x,y,z,w,h,.024,glass,6)
    hit(x,y,z,w,h,.07)
    for a in S:
        box(x+a*(w/2-.046),y,z,.11,h,.25,trim,1,.022)
        box(x,y+a*(h/2-.05),z,w,.12,.25,trim,1,.02)
    for i in range(1,3 if w>2 else 2):
        box(x-w/2+i*w/(3 if w>2 else 2),y,z,.055,h,.095,trim,1)
    box(x,y+h*.22,z,w,.085,.17,trim,1)
    if upper:
        box(x,y-h/2,z+.07,w+.37,.16,.5,stone,0,.036)
        box(x,y+h/2+.05,z+.05,w+.29,.18,.38,stone,0,.025)
        box(x,y+h/2+.035,z+.23,.21,.27,.14,ivory,0,.024)
    else:
        for a in S:
            pole((x+a*w*.5,y+h*.22,z+.082),(x+a*(w*.5-.55),y+h*.5,z+.082),.024,gold)
        box(x,y+h*.215,z+.091,w,.024,.02,gold,1)

def elevation(w,y,h,wall,accent,front,back,style):
    # Openings are voids in both the rendermesh and the wall colliders.
    upper=y>1
    base,top=(.72,h-.68) if upper else (.56,2.92)
    count=5 if w>=13 else 3
    bay=w/count
    for i in range(count):
        x=bay*(i-(count-1)/2)
        entrance=not upper and i==count//2 and (front or back)
        a=bay*(.91 if entrance else .59 if upper else .83)
        left=(bay-a)/2
        for s in S:box(x+s*(a+left)/2,y+h/2,0,left,h,.26,wall,3,0,True)
        box(x,y+(top+h)/2,0,a,h-top,.26,wall,3,0,True)
        if entrance:
            for s in S:
                box(x+s*a/2,y+1.47,0,.15,2.94,.46,accent,1,.024)
                box(x+s*a/2,y+1.54,.232,.06,2.62,.055,gold,1)
                # Narrow folding glazed leaves parked inside each jamb
                with at(x+s*(a/2-.08),y,-.13,s*.2):
                    box(0,1.33,-.45,.036,2.45,.86,glass,6)
                    for q in [0,-.9]:box(0,1.33,q,.095,2.62,.095,accent,1,.01)
                    for q in [.1,.77,2.59]:box(0,q,-.45,.095,.12,.86,accent,1,.01)
                    pole((-s*.09,1,-.8),(-s*.09,1.52,-.8),.024,gold)
                    hit(0,1.3,-.45,.09,2.6,.9)
            box(x,y+2.81,0,a,.24,.46,accent,1,.02,True)
            box(x,y+2.69,0,a-.15,.027,.065,ivory,2)
            continue
        box(x,y+base/2,0,a,base,.26,wall,3,0,True)
        wallpane(x,y+(top+base)/2,0,a,top-base,band if upper else accent,upper)
        if not upper:
            box(x,y+.29,.14,bay,.58,.15,accent,0,.02)
            box(x,y+.3,.231,a-.09,.33,.046,dark,1,.02)
            box(x,y+.29,.261,a-.18,.24,.028,accent,0,.012)
            box(x,y+.55,.23,bay,.056,.17,gold,1,.012)
            box(x-bay/2,y+1.56,.17,.23,3.12,.26,accent,1,.03)
        elif front and i%2==0 and style in ('coffee','record','supply','market'):
            box(x,y+.62,.42,bay-.28,.15,1.04,slate,1,.035)
            rail(x,y+.71,.9,bay-.37)
            for s in S:
                pole((x+s*.7,y+.06,.13),(x+s*.7,y+.6,.79),.045,ink)
    for s in S:
        x=s*(w/2-.14)
        box(x,y+h*.5,.064,.47,h,.39,stone,0,.03)
        for j in range(5):
            box(x,y+.32+j*.69,.16,.5,.55,.23,stone,0,.026)
    if not upper:
        box(0,3.53,.08,w,.96,.32,accent,0,.024)
        for hh,cc in [(3.07,gold),(3.95,stone),(4.06,ink)]:
            box(0,hh,.14,w+.23,.105,.46,cc,1,.021)
        if front:
            for s in S:sconce(s*bay*.5,1.86,.32)

def canopy(x,y,z,w,d,c,lit=False):
    # Quarter-round metal marquee end caps, repeated reveals and brass edging
    for dy,h,co in [(0,.19,ink),(.115,.057,gold),(.28,.28,c),(.44,.05,ivory),(.49,.047,ink)]:
        box(x,y+dy,z+d/2,w,h,d,co,1,.017)
        for s in S:cyl(x+s*w*.5,y+dy,z+d/2,d*.5,h,co,1,28)
    for i in range(int(w/.32)):
        bulb(x-w*.5+.18+i*.32,y-.118,z+d-.23,.065,.106)
    for s in S:
        pole((x+s*w*.43,y+.45,z+d-.15),(x+s*w*.43,y+1.16,z),.033,ink)

def awning(x,y,w,c):
    for i in range(11):
        dx=x+(i-5)*w/11
        co=c if i%2==0 else 'ffe3bb'
        with at(dx,y,.23,pitch=.32):
            box(0,0,.58,w/11,.07,1.18,co)
        box(dx,y-.48,1.34,w/11,.24,.075,co)
        with at(dx,y-.586,1.34,pitch=pi/2):cyl(0,0,0,w/22,.074,co,0,16)
    for s in S:
        pole((x+s*w*.46,y-.9,.22),(x+s*w*.46,y-.39,1.31),.032,ink)

def blade(x,y,title,c,lit):
    for h in [-1.3,1.3]:
        box(x,y+h,.79,.09,.105,1.37,gold,1,.02)
    with at(x,y,1.49):
        for s in S:
            with at(0,0,0,s*pi/2):
                for w,h,z,co,m in [(1.22,4.8,0,ink,1),(1.11,4.67,.13,gold,1),(.99,4.55,.17,c,0)]:
                    box(0,0,z,w,h,.22 if not z else .055,co,m,.09)
                for i,ch in enumerate(title):
                    letters(0,(len(title)/2-.5-i)*3.96/len(title),.21,.45 if ch!='I' else .105,3.18/len(title),ch,lit,2,deco)
                for sign in S:box(.445*sign,0,.22,.021,4.36,.028,warm,2)
                box(0,-2.28,.22,.26,.27,.08,gold,1,.03)

def clock(y):
    for h,w,d,co in [(0,3.6,4.6,red),(2.27,3.95,.24,stone),(2.56,3.6,.38,navy),(2.82,3.3,.14,gold),(3.13,2.76,.55,jade),(3.54,2.1,.28,ink)]:
        box(0,y+h,-1.65,w,d,w,co,3 if h==0 else 1,.07)
    for i in range(4):
        with at(0,y,-1.65,i*pi/2):
            for s in S:box(1.52*s,0,1.84,.25,4.41,.28,stone,0,.04)
            with at(0,.31,1.83,pitch=pi/2):
                cyl(0,0,0,1.34,.18,ink,1,48)
                cyl(0,.1,0,1.22,.08,ivory,9,48)
            arc(0,.31,1.99,1.19,.065,.06,gold,1,0,2*pi,48)
            for j in range(12):
                with at(0,.31,2.01,roll=j*pi/6):box(0,1,0,.073,.19,.045,ink)
            for a,h in [(1.02,.62),(-1.05,.89)]:
                with at(0,.31,2.04,roll=a):box(0,h/2,0,.088,h,.06,ink)
    lathe(0,y+3.67,-1.65,[(0,1.23),(.4,.61),(1.5,.13),(2.8,.045)],gold,1,8)

def facade(key,w,d,h,wall,accent,title,short,lit):
    for i in range(4):
        width=[w,d,w,d][i]
        with at(0,0,-d/2,i*pi/2):
            with at(0,0,[d,w,d,w][i]*.5):
                elevation(width,0,4.15,wall,accent,i==0,i==2 and key!='cinema',key)
                for j in range(round((h-4.15)/3.45)):
                    elevation(width,4.15+3.45*j,3.45,wall,accent,i==0,False,key)
    crown(h,w,d,accent)
    # Corners, cast rainwater stacks and collar rings
    for s in S:
        for z in [-d*.28,-d*.72]:
            cyl(s*(w/2+.24),h/2,z,.087,h,ink,1)
            for j in range(int(h/1.6)):cyl(s*(w/2+.24),.42+j*1.6,z,.113,.11,copper,1)
    box(0,3.55,.285,w-.43,.84,.21,ink,1,.048)
    for s in S:
        box(0,3.55+s*.35,.407,w-.61,.029,.036,gold,1)
        for i in range(3):
            box(s*w*.36,3.55+(i-1)*.092,.41,w*.155-i*.31,.032,.057,gold,1)
    letters(0,3.54,.421,w*.46,.55,title,lit,2,script if key=='coffee' else serif if key in ['book','post'] else deco)
    if key in ('coffee','market','supply','book'):
        for s in S:awning(w*.296*s,3.02,w*.356,accent if key!='coffee' else 'd84a36')
    if key in ('cinema','post','record','clinic'):
        canopy(0,2.91,.21,w*.47,1.88,accent,True)
        letters(0,3.19,2.1,4.2,.208,'LAKE   WAKA',ivory,2,deco)
    if key!='post':
        offset=1.8 if key=='cinema' else .52
        sign_side=-1 if key in ('record','cinema','coffee','market') else 1
        blade((w/2-offset)*sign_side,6.56 if key=='cinema' else 5.54,short,accent,lit)
    else:clock(h+1.6)
    if key in ('cinema','clinic','post','boat'):
        # Recessed fanlight, stepped fins and a sunburst crown
        box(0,5.92,.26,3.46,3.55,.34,accent,1,.073)
        with at(0,5.39,.46,pitch=pi/2):cyl(0,0,0,1.43,.09,'efa960',9,40)
        box(0,4.68,.526,3.1,1.43,.07,accent)
        for r,th,c in [(1.37,.11,ink),(1.48,.18,stone),(1.67,.05,gold)]:arc(0,5.39,.54,r,th,.18,c)
        fan(0,5.39,.58,1.37,gold)
        box(0,5.37,.63,3.56,.13,.27,stone,0,.023)
        for s in S:
            for i in range(3):
                box(s*(1.84+.157*i),6.3-.15*i,.4,.132,4.7-.3*i,.47-i*.08,stone if i!=1 else gold,1,.039)
        if key=='clinic':
            for a,b in [(.41,1.58),(1.58,.41)]:box(0,7.74,.55,a,b,.27,coral,2,.05)
        if key=='cinema':
            for i in range(-3,4):
                box(.29*i,9.5,.3,.26,5.6-abs(i)*.66,.51,gold if i%2 else accent,1,.06)
                box(.29*i,9.5,.576,.043,5.12-abs(i)*.66,.053,warm,2)
            medallion(0,8.29,.64,.78,'R',coral)
    # Rooftop plant and split parapet
    for s in S:
        box(w*.31*s,h+.49,-d*.62,1.65,.93,2.51,slate,1,.06)
        for j in range(7):box(w*.31*s,h+.18+j*.093,-d*.62+1.26,1.42,.041,.05,ink,1)
    if key in ('market','supply','record'):
        with at(w*.24,h+.05,-d*.28):
            for a in S:
                for b in S:box(a*.85,1.2,b*.85,.15,2.4,.15,ink,1)
                for j in S:pole((-1,.18,a),(1,2.21,a) if j==1 else (-1,2.21,-a),.048,ink)
            lathe(0,2,0,[(0,1.46),(.18,1.49),(2.66,1.49),(2.7,1.78),(3.64,.28)],oak,5,24)
            for i in range(4):cyl(0,2.17+i*.78,0,1.54,.12,ink,1,24)

def lamp(x,y,z):
    cyl(x,y-.33,z,.023,.66,ink,1)
    lathe(x,y-.69,z,[(0,.38),(.06,.38),(.18,.21),(.21,.103),(.29,.085)],gold,1,20)
    bulb(x,y-.778,z,.28,.232)
    light(x,y-.99,z,5.75,1.47)

def table(x,y,z):
    with at(x,y,z):
        lathe(0,0,0,[(0,.33),(.059,.32),(.12,.09),(.65,.062),(.72,.26)],gold,1)
        cyl(0,.743,0,.54,.085,oak,5,28)
        cyl(0,.745,0,.546,.027,gold,1,28)
        for s in S:
            cyl(s*.27,.8,0,.144,.024,ivory)
            lathe(s*.27,.81,0,[(0,.07),(.092,.092),(.11,.096)],white,10)
            cyl(s*.27,.922,0,.076,.002,band)
            arc(s*.27+s*.087,.87,0,.037,.014,.022,ivory,10,0,2*pi,10)
            with at(.02,0,s*.85,0 if s>0 else pi):
                for a in S:
                    for b in S:pole((a*.235,.01,b*.232),(a*.19,.48,b*.18),.031,gold)
                box(0,.45,0,.55,.13,.52,jade,0,.054)
                box(0,.762,.23,.5,.51,.11,jade,0,.043)
                box(0,1.008,.23,.53,.044,.13,gold,1,.015)
                hit(0,.51,0,.51,1,.49)
        hit(0,.4,0,.9,.8,.88)
        lathe(0,.78,0,[(0,.058),(.14,.08),(.19,.043),(.24,.05)],red,10)
        for i in [0,1,2]:pole((0,.95,0),(.087*(i-1),1.13+i*.047,0),.012,jade)

def booth(x,z,co):
    with at(x,0,z):
        for a in S:
            with at(0,0,a*.99,0 if a>0 else pi):
                box(0,.27,0,2.04,.54,.65,band,5,.04,True)
                box(0,.84,.29,2.02,1.04,.16,oak,5,.067,True)
                box(0,.547,-.05,2.03,.22,.62,co,0,.092)
                box(0,1.36,.29,2.08,.063,.22,gold,1,.03)
                for i in range(8):box((i-3.5)*.243,.966,.136,.242,.67,.21,co,0,.066)
        box(0,.798,0,1.7,.085,.83,stone,10,.035,True)
        box(0,.73,0,1.72,.046,.85,gold,1,.017)
        for a in S:
            cyl(a*.58,.36,0,.075,.72,ink,1)
            for b in S:
                box(a*.433,.846,b*.217,.58,.012,.34,red,0,.005)
                cyl(a*.433,.865,b*.217,.135,.026,white,10,20)
                lathe(a*.69,.854,b*.27,[(0,.046),(.03,.014),(.11,.014),(.14,.056),(.211,.055)],ice,1)
        lathe(0,.84,0,[(0,.105),(.05,.091),(.26,.02),(.29,.14)],gold,1)
        bulb(0,1.205,0,.143,.225)

def shelf(x,y,z,key,w=2.36):
    with at(x,y,z):
        box(0,1.16,0,w,2.32,.4,band,5,.035,True)
        box(0,1.22,.2,w-.16,2.14,.042,dark)
        for s in S:box(s*(w/2-.053),1.19,.16,.106,2.22,.49,oak,5,.022)
        for j in range(5):
            h=.23+j*.519
            box(0,h,.19,w,.067,.56,oak,5,.021)
            box(0,h,.48,w,.022,.026,gold,1)
            if j==4:break
            n=10 if key in ['book','record','post'] else 7
            for i in range(n):
                xi=(i-(n-1)*.5)*(w-.24)/n
                hue=random.choice([jade,red,steel,'d5a457','718657','e3ceb4','8f5235'])
                if n==10:
                    H=random.uniform(.28,.45)
                    box(xi,h+.03+H/2,.31,.189,H,.218,hue,0,.01)
                    box(xi,h+.135,.425,.148,.021,.012,gold)
                elif key=='coffee':
                    lathe(xi,h+.04,.316,[(0,.082),(.12,.123),(.18,.096),(.21,.022)],'da9247',0,8,.84)
                else:
                    lathe(xi,h+.04,.32,[(0,.086),(.213,.09),(.24,.046),(.32,.04)],hue,10,8)
                    cyl(xi,h+.17,.32,.093,.116,ivory,0,8)
                    cyl(xi,h+.357,.32,.05,.047,gold,1,8)

def counter(x,z,c,key):
    with at(x,0,z):
        box(0,.49,0,3.6,.98,.86,c,0,.045,True)
        for i in range(22):
            box((i-10.5)*.157,.53,.441,.124,.815,.04,c,0,.016)
        for y in [.09,.92]:box(0,y,0,3.66,.081,.93,gold,1,.023)
        box(0,1,0,3.8,.094,1.02,stone,10,.036)
        # Cash register, keys, receipt roll
        box(1.15,1.15,0,.6,.21,.57,navy,1,.046)
        box(1.15,1.351,.127,.56,.33,.26,jade,1,.055)
        box(1.15,1.404,.269,.48,.133,.037,ink,1)
        letters(1.15,1.406,.293,.31,.071,'08.50',mint,2)
        for i in range(6):
            for j in range(3):cyl(.952+.08*i,1.27,-.08*j-.064,.03,.041,ivory,0,8)
        if key=='coffee':
            for a in S:
                x=-.8+.49*a
                cyl(x,1.096,0,.38,.07,white,10,20)
                for j in range(7):
                    with at(x+.244*cos(j*.898),1.18,.24*sin(j*.898),-j*.898):
                        lathe(0,0,0,[(-.065,.091),(.01,.136),(.076,.119),(.104,.048)],'e69c46',0,8,.66)
                lathe(x,1.05,0,[(0,.4),(.31,.4),(.45,.29),(.52,.07)],glass,6,24)
                cyl(x,1.6,0,.064,.071,gold,1)
        elif key=='clinic':
            for j in range(3):
                box(-1.16+.51*j,1.23,0,.41,.35,.26,white,10,.037)
                for u,v in [(.067,.21),(.21,.067)]:box(-1.16+.51*j,1.24,.139,u,v,.017,red)
        else:
            box(-.86,1.146,0,1.1,.2,.61,oak,5,.022)
            for j in range(4):
                for k in range(2):
                    lathe(-1.23+j*.245,1.32,k*.22-.11,[(-.105,.06),(.0,.127),(.095,.064)],random.choice([red,'ed8026','8fa349']),0,9)

def stairs(side,y,w):
    # 1.7 m walkable stair. Separate smooth ramp so the capsule does not hit risers.
    x=side*(w/2-1.18)
    length=6.6
    start=-2.18
    n=23
    with at(x,y,start):
        for i in range(n):
            box(0,(i+.5)*4.15/n,-(i+.5)*length/n,1.71,4.15/n,length/n+.006,oak,5,.012)
            box(0,(i+1)*4.15/n,-i*length/n,1.73,.026,.052,gold,1)
        with at(0,2.075,-length/2,pitch=atan2(4.15,length)):
            hit(0,.016,0,1.77,.106,hypot(length,4.15)+.17,True)
            box(0,-.164,0,1.76,.216,hypot(length,4.15),band,5)
            hit(0,-.164,0,1.76,.216,hypot(length,4.15))
            hit(-side*.866,.437,-.272,.068,.89,hypot(length,4.15))
        for s in S:
            for i in range(12):
                cyl(s*.842,4.15*i/11+.48,-length*i/11,.028,.98,ink,1)
            for dy in [.29,.96]:pole((s*.84,dy,0),(s*.84,4.15+dy,-length),.046,gold)
    rail(x,y+4.15,-2.06,1.76)
    with at(x-side*.941,y+4.15,-5.43,pi/2):rail(0,0,0,6.66)

def inside(key,w,d,h,c,title):
    batch('room')
    box(0,-.05,-d/2,w,.1,d,'daae87',4)
    hit(0,-.053,-d/2,w,.106,d,True)
    box(0,h-.074,-d/2,w,.19,d,stone,0,0,True)
    for x in ([] if key=='cinema' else [-w*.25,0,w*.25]):
        box(x,3.91,-d/2,.25,.22,d,band,5,.035)
        box(x,3.786,-d/2,.083,.042,d-.16,ivory,9)
    for z in [-.35,-d+.35]:
        box(0,3.93,z,w-.33,.28,.34,band,5,.03)
        box(0,3.77,z,w-.35,.049,.24,warm,2)
    if key!='cinema':
        stairs(1,0,w)
        # Landing, upper level & balustrade
        for x,z,ww,dd in [(-1.02,-d/2,w-2.04,d),(w/2-1.02,-1,2.04,2),(w/2-1.02,-(d+8.86)*.5,2.04,d-8.86)]:
            box(x,4.045,z,ww,.21,dd,'ac7351',5,0,True)
        for x in [-w*.29,0]:
            for z in [-3,-d+3]:table(x,4.15,z)
            lamp(x,h,-d/2)
        for j in range(2):shelf(-w*.235-j*2.45+1,4.15,-d+.39,'book')
        for x in [-w*.28,w*.17]:
            for z in [-2.95,-d+3.05]:lamp(x,3.94,z)
    else:
        # Box office and an open screening hall with a stepped art-deco proscenium.
        for sign in S:
            for i in range(3):
                box(sign*(w/2-.41-.25*i),4,-d+.5,.17,7-.47*i,.62,gold if i==1 else c,1,.05)
            for z in [-3,-6,-9,-12]:
                lamp(sign*5.7,6.24,z)
                cyl(sign*5.7,6.82,z,.025,1.16,ink)
        for z in [-2.25,-6,-9.75,-13.5]:
            box(0,7.32,z,w-.23,.34,.42,band,5,.035)
            box(0,7.143,z,w-.33,.028,.119,ivory,9)
            for sign in S:
                pole((sign*5.7,7.16,z),(sign*(w/2-.16),5.32,z),.124,gold)
        for z in [-3,-6,-9,-12]:
            box(0,7.46,z,12,.17,.17,ink,1)
        box(0,.68,-d+.49,11.2,1.36,.84,band,5,.026,True)
        for i in range(28):box((i-13.5)*.39,.69,-d+.94,.091,1.28,.062,c,1,.024)
        box(0,1.41,-d+.56,11.21,.17,.91,gold,1,.036)
        box(0,4.28,-d+.43,10.6,5.14,.26,ink,1,.073,True)
        box(0,4.28,-d+.58,10.28,4.86,.06,'183650',9)
        for i in range(5):
            arc(0,4.12,-d+.67,1.31+.22*i,.035,.04,gold,2)
        letters(0,3.96,-d+.69,7,.64,'SOUTHERN LIGHTS',ivory,2,serif)
        letters(0,3,-d+.69,4.2,.24,'A  W A K A  P I C T U R E',warm,2)
        for z in [-4.1,-5.86,-7.62,-9.38]:
            for s in S:
                for i in range(5):
                    x=s*(1.48+i*.91)
                    box(x,.47,z,.82,.38,.77,red,0,.12)
                    box(x,.87,z+.31,.84,1.04,.3,red,0,.14)
                    box(x-.42,.6,z,.084,.44,.82,band,0,.037)
                    cyl(x,.192,z,.184,.385,ink,1)
                hit(s*3.29,.7,z,4.51,1.4,.86)
        light(0,4.15,-d+1.6,8,2.4,'ffaf5c')
        return
    for s in S:
        with at(s*(w/2-.26),0,-d*.5,-s*pi/2):
            box(0,.46,0,d-.36,.92,.2,band,5,.03)
            box(0,.94,0,d-.35,.086,.24,gold,1)
            for z in [-3.3,0,3.3]:sconce(z,2.41,.125)
    # Inlaid aisle, paneled timber dado and fluted pilasters.
    for side in S:
        for x,ww,col in [(1.01,.14,band),(.914,.026,gold),(1.14,.045,band)]:
            box(side*x,.004,-d/2,ww,.006,d-.38,col,1)
        for z in [-1.6,-d/2,-d+1.6]:
            with at(side*(w/2-.25),0,z,-side*pi/2):
                box(0,1.93,0,.31,3.84,.32,band,5,.035)
                for x in [-.093,0,.093]:box(x,2.26,.166,.023,2.72,.021,gold,1)
                for y,ww in [(.17,.43),(.92,.39),(3.52,.41),(3.72,.56)]:
                    box(0,y,0,ww,.116,ww-.018,gold,1,.018)
    # Each business has a different circulation plan; keep the centre aisle free.
    if key=='coffee':
        for z in [-2.08,-5.63,-9.19]:booth(-w/2+1.67,z,jade)
        for z in [-3,-6.25]:table(2.62,0,z)
        counter(3,-d+2.67,jade,key)
    elif key=='boat':
        for i in range(3):
            with at(-w*.27,1.04,-d*.51,i*.19-.19):
                for j in range(10):
                    z=(j-4.5)*.55
                    a=1-(z/2.89)**2
                    box(0,-.3*a+i*.49,z,a*1.24,.29,.56,[red,jade,gold][i],0,.119)
        hit(-w*.27,1,-d*.51,2.2,2,5.9)
        counter(w*.18,-d+2.48,c,key)
    elif key=='clinic':
        for z in [-2.7,-6.6]:
            box(-w*.308,.59,z,2.69,.81,1.44,ice,0,.12,True)
            box(-w*.37,1.08,z,.67,.28,1.16,white,0,.102)
            box(-w*.308,1,z,1.19,.1,1.45,jade,0,.034)
            pole((-w*.43,.02,z-.94),(-w*.43,2.4,z-.94),.045,steel)
        counter(3.06,-d+2.78,jade,key)
    elif key=='record':
        for i in range(3):
            shelf(-3.8,0,-3-i*2.7,'record')
            for j in range(4):
                with at(-4.67+j*.582,1.66,-2.46-i*2.7,pitch=pi/2):
                    cyl(0,0,0,.243,.046,ink,1,20)
                    cyl(0,.029,0,.093,.025,[red,gold,ice,jade][j])
        counter(2.94,-d+2.86,c,key)
    else:
        for z in [-3.25,-6.15,-9.05]:
            shelf(-w*.251,0,z,key)
            if key in ('book','post'):table(w*.19,0,z)
        if key in ('book','post'):
            counter(-3,-1.53,c,key)
        else:
            counter(2.87,-d+2.85,c,key)
    for s in S:
        shelf(3.17*s,0,-d+.38,key)
        box(s*3.17,2.78,-d+.31,3.46,.72,.24,c,1,.047)
        letters(s*3.17,2.8,-d+.446,2.95,.32,title,ivory,9,deco)

# Ground datum is 65 mm above the existing terrain pad.
shops=[
 ('coffee',-9.8,-6.2,1,15,12,'bf6444','18656b','Juniper Cafe','CAFE',ivory),
 ('clinic',-10.7,9.4,1,14,12,'e1a573','395163','FIRST AID','MED',coral),
 ('cinema',-9.9,-38.7,1,17,14,'a44936','893348','RIVOLI','FILM',warm),
 ('record',-10.8,-54.8,1,14,12,'cf8850','0d6467','VINYL CLUB','HIFI',mint),
 ('market',10.3,-38.6,-1,16,13,'a6543f','336558','WAKA MARKET','DELI',ivory),
 ('book',9.6,-54.7,-1,14.6,12,'ce8768','703743','PAPER & INK','BOOKS',warm),
 ('post',-14.5,-80,1,16,13,'b25339','455363','LAKESIDE POST','POST',ivory),
 ('boat',-51,-22,1,16,13,'ae7056','1d5963','WAKA MARINE','BOATS',mint),
 ('supply',11.6,37,-1,15.5,13,'b76842','8f3b31','TRAIL SUPPLY','STORE',ivory),
]
random.seed(145)
for key,x,z,side,w,d,wall,accent,title,short,lit in shops:
    begin(key,(x,.065,z),side*pi/2)
    batch('shell')
    h=11.05 if key=='cinema' else 7.6
    facade(key,w,d,h,wall,accent,title,short,lit)
    inside(key,w,d,h,accent,title)
    save()

# Drive-through municipal motor hall with two deep inspection lanes.
begin("motor",(15,.065,-109),-pi/2)
batch('shell')
box(0,-.055,-9,20,.11,18,'868687',4)
hit(0,-.055,-9,20,.11,18,True)
box(0,7.68,-9,20,.19,18,ink,1,.04,True)
for side in S:
    with at(10*side,0,-9,side*pi/2):
        elevation(18,0,4.15,'a4503e',red,False,False,'motor')
        elevation(18,4.15,3.45,'a4503e',red,False,False,'motor')
    with at(0,0,-9+side*9,0 if side==1 else pi):
        for x,w in [(-8.8,2.4),(0,2.8),(8.8,2.4)]:
            box(x,3.8,0,w,7.6,.5,'ac523e',3,0,True)
            box(x,1.06,.26,w+.045,2.12,.23,slate,7,.033)
            for s in S:box(x+.88*s,3.7,.31,.19,7.4,.33,stone,0,.03)
            sconce(x,2.75,.41)
        for x in [-4.5,4.5]:
            box(x,6.31,0,6.2,2.58,.5,'b05540',3,0,True)
            for s in S:
                box(x+s*3.08,2.48,.16,.25,5.04,.54,ink,1,.062,True)
                for i in range(5):box(x+s*3.08,.18+.32*i,.45,.24,.166,.056,warm,1,.024)
            box(x,4.91,0,6.15,.47,.63,red,1,.04,True)
            arc(x,4.94,.3,2.28,.23,.42,stone,0,0,pi,40)
            transom=[(x+2.28*cos(i*pi/32),4.94+2.28*sin(i*pi/32),.32) for i in range(33)]
            emit(transom,[range(33)],ivory,9)
            fan(x,4.94,.397,2.26,ink)
            box(x,4.95,.47,6.43,.39,.24,red,1,.03)
            letters(x,4.95,.607,3.7,.25,'SERVICE   01' if x<0 else 'RECOVERY   02',white,2)
        medallion(0,5.61,.68,1.02,'01',warm)
crown(7.6,20,18,red)
box(0,8.99,-1.05,14,2,.78,navy,1,.14)
letters(0,9,-.64,12,1.2,'MOTOR  WORKS',ivory,2,deco)
for j in range(3):box(0,8.23+j*.17,-.608,14.8-j*.38,.05,.064,gold,1)
for s in S:
    box(8*s,8.4,-1.05,.64,2.98,1.15,red,1,.065)
batch('room')
for s in S:
    for z in [-3,-8.9,-15]:
        if s==1:box(0,7.05,z,19.94,.51,.33,red,1,.06)
        box(s*4.5,6.71,z,3.9,.132,.41,white,2,.036)
        light(s*4.5,6.36,z,8,2,'ffe9bc')
        # Roller cabinets and tyres
        with at(s*8.96,0,z,-s*pi/2):
            box(0,.75,0,2.37,1.37,.78,red,1,.07,True)
            for j in range(5):
                box(0,.32+j*.216,.409,2.15,.186,.06,band,1,.015)
                box(0,.361+j*.216,.454,1.68,.033,.066,steel,1)
            box(0,1.48,0,2.49,.12,.86,slate,1,.03)
            for i in range(3):
                yy=i*.31+.02
                lathe(2.13,yy,0,[(0,.48),(.047,.534),(.24,.534),(.3,.48)],dark,0,24)
                cyl(2.13,yy+.27,0,.32,.072,steel,1)
            hit(2.13,.46,0,1,.92,1)
    for x in [2.65,6.35]:box(x*s,.006,-9,.085,.009,17.86,'ffd275')
save()

# Cast street furniture. Batch by street section to cull at walking distance.
def standard(x,z,s):
    with at(x,.06,z,pi if s>0 else 0):
        lathe(0,0,0,[(0,.32),(.13,.32),(.19,.257),(.42,.238),(1.12,.196),(1.26,.12),(4.6,.082),(4.94,.128),(5.11,.053)],ink,1)
        for y,r in [(.135,.29),(1.118,.209),(1.32,.144),(3.01,.135),(4.52,.136),(4.97,.124)]:cyl(0,y,0,r,.084,gold,1)
        for a in S:
            pole((0,4.59,0),(.91*a,4.59,0),.07,ink)
            pole((0,4.21,0),(.61*a,4.59,0),.041,gold)
            lathe(a*.9,4.41,0,[(-.61,.15),(-.5,.195),(-.12,.26),(-.08,.23)],ivory,2)
            lathe(a*.9,4.41,0,[(-.11,.287),(-.047,.28),(.12,.10),(.19,.072)],ink,1)
            cyl(.9*a,3.8,0,.19,.086,gold,1)
            for b in S:pole((.9*a+b*.123,3.8,.132),(.9*a+b*.174,4.36,.153),.016,ink)
        hit(0,2.28,0,.37,4.56,.37)
        if z in [-14,-31,-61,14,-91]:
            box(.6,3.54,0,1.46,.058,.08,gold,1)
            box(.72,2.61,0,.98,1.79,.038,red if s<0 else jade)
            for a in [0,pi]:
                with at(.72,2.61,0,a):
                    letters(0,.18,.032,.69,.61,'W',ivory,9,serif)
                    letters(0,-.39,.032,.71,.106,'L A K E',white,9)
                    for k in [-.81,-.69,.76]:box(0,k,.032,.93,.038,.026,gold)
            light(0,3.69,.05,5.8,.64)

def hydrant(x,z):
    with at(x,.062,z):
        lathe(0,0,0,[(0,.236),(.09,.236),(.113,.172),(.74,.172),(.77,.22),(.84,.215),(.926,.155),(.96,.069)],red,1)
        for h in [.178,.776,.942]:cyl(0,h,0,.19 if h<.9 else .092,.055,gold,1)
        for a in [0,pi/2,-pi/2]:
            with at(0,.54,0,a,pi/2):
                cyl(0,.19,0,.114,.203,red,1)
                cyl(0,.285,0,.127,.047,ink,1)
                cyl(0,.33,0,.061,.065,gold,1,6)
        hit(0,.47,0,.43,.94,.41)

def corner(x,z,w,d,r,y,c,m):
    p=[]
    for k in range(4):
        for i in range(9):
            a=(k+i/8)*pi/2
            p.append((x+((w*.5-r) if k in [0,3] else -(w*.5-r))+cos(a)*r,y,z+((d*.5-r) if k<2 else -(d*.5-r))+sin(a)*r))
    emit(p,[list(range(len(p)))[::-1]],c,m)

def block(x0,x1,z0,z1):
    w=x1-x0;d=z1-z0
    x=(x0+x1)/2;z=(z0+z1)/2
    for inset,y,c,m in [(0,.05,'736968',0),(.075,.056,'e8d8bf',7),(.34,.057,'837770',7),(.408,.06,'cebaa5',7)]:
        corner(x,z,w-2*inset,d-2*inset,2.53-inset,y,c,m)
    hit(x,-.04,z,w,.20,d,True)

def marking(x,z,w,d,c='f4e6c9'):
    box(x,.046,z,w,.003,d,c)
def zebra(x,z,a=0):
    with at(x,0,z,a):
        for i in range(-5,6):marking(i*.756,0,.406,2.13)
        marking(0,-1.51,8.47,.117)

begin('avenue')
batch('shell')
# Six pavement islands surrounded by two linked service lanes.
box(0,.022,-38,10,.036,189,'55505b',8)
for s in S:
    box(s*33,.024,-22,8,.021,96,'5d5861',8)
    for z in [-44,0]:
        block(5 if s>0 else -29,29 if s>0 else -5,z-17.5,z+17.5)
    block(5 if s>0 else -29,29 if s>0 else -5,-92,-70.5)
    block(5 if s>0 else -29,29 if s>0 else -5,26.5,48)
    for a,b in [(-91,-71),(-61,-27),(-17,17),(27,47)]:
        marking(4.53*s,(a+b)*.5,.105,b-a-4)
        for z in range(a+3,b-3,7):
            marking(4.78*s,z,.097,3.26,'e9ae61')
    for z in [-83,-48,-9,9,39]:
        box(4.42*s,.048,z,.79,.013,.42,ink,1)
        for i in range(8):box(4.42*s+(i-3.5)*.092,.06,z,.036,.017,.38,steel,1)
for z in [-66,-22,22]:
    box(0,.0235,z,74,.028,9,'575361',8)
    for a in S:
        for b in S:marking(17*a,z+4*b,19,.108)
        zebra(a*8,z,pi/2)
    for x in range(-28,29,5):
        if abs(x)>10:marking(x,z,2.3,.109,'ffc584')
    zebra(0,z-6.18)
    zebra(0,z+6.18,pi)
for j in range(-128,55,6):
    if min(abs(j-z) for z in [-66,-22,22])>9:marking(0,j,.11,2.92,'f3c679')
# Boat ramp and service yard; avoid covering the highway intersections.
box(-44,.022,-22,14,.024,22,'958578',7)
box(25,.021,-109,40,.026,32,'766d69',8)
box(55,.02,22,36,.019,8.8,'897a6f',8)
for x in range(36,45,4):marking(x,-120,.11,8)
for x in range(-26,-6,5):box(x,.066,36,.11,.004,10,ivory)
for x in [-23,-18,-13]:
    with at(x,.068,37,0,-pi/2):letters(0,0,0,2.37,1.23,'RV',ivory,0)
save()
for k,(lo,hi) in enumerate([(-95,-26),(-26,49)]):
    begin('lamps'+str(k))
    batch('detail')
    for s in S:
        for z in [-91,-72,-61,-48,-31,-14,3,14,30,46]:
            if lo<z<hi:standard(s*5.9,z,s)
        for z in [-58,-29,-13,12,43]:
            if lo<z<hi:hydrant(s*5.73,z)
    save()

begin('square',(-8.7,.06,-85.6))
batch('shell')
# Raised copper compass fountain by the sorting office.
cyl(0,.065,0,3.18,.13,'ccac8d',7,48)
lathe(0,0,0,[(.11,2.47),(.21,2.47),(.34,2.16),(.64,2.21),(.73,2.36),(.83,2.36)],jade,10,48)
for y,r in [(.24,2.43),(.77,2.381)]:cyl(0,y,0,r,.074,gold,1,48)
cyl(0,.851,0,2.19,.045,'39b9bb',10,48)
lathe(0,.85,0,[(0,.86),(.17,.74),(.76,.34),(1.06,1.26),(1.15,1.26),(1.18,.32),(1.92,.122)],stone,10,24)
for a in range(8):
    with at(0,2.65,0,a*pi/4):
        p=[(0,1.76 if a%2==0 else 1.16,0),(-.19,.75,.13),(0,.08,0),(.19,.75,.13),(0,.82,.41)]
        emit(p,[(0,1,4),(1,2,4),(2,3,4),(3,0,4)],gold,1)
hit(0,.44,0,3.84,.88,3.84)
save()

# Retain the two existing GLBs and use their local axes and furniture anchors.
begin('taproom',(15.2,0,-1),-pi/2)
batch('shell')
with at(0,0,5.25):
    # TAP blade sign removed (floating sign beside the tavern)
    for s in S:
        box(-1.36+s*1.68,3.53,.45,.16,.16,1.48,gold,1,.04)
        pole((-1.36+s*1.68,3.95,0),(-1.36+s*1.68,3.53,1.11),.033,gold)
    box(-1.36,3.39,.7,3.93,.22,1.53,'224e48',1,.06)
    for y in [3.31,3.47]:box(-1.36,y,1.47,3.82,.032,.048,gold,1)
    for i in range(11):bulb(-3.06+i*.34,3.221,1.29,.062,.111)
batch('room')
kit=json.load(open('assets/models/lakeside/tavern/components/manifest.json'))
for item in kit['placements']:
    if not item['component'].startswith('dining_table'): continue
    x,y,z=item['pos']
    with at(x,y+.752,z):
        long=item['component'].endswith('long')
        for px in ([-1.09,0,1.09] if long else [-.54,.54]):
            for s in S:
                box(px,.007,s*.212,.534,.011,.333,'f9d8a6',0,.005)
                cyl(px,.017,s*.21,.139,.018,white,10,24)
                cyl(px,.03,s*.21,.107,.009,'e6c3a7',10,24)
                for a in S:box(px+a*.19,.022,s*.22,.019,.012,.214,gold,1)
                lathe(px+.313,.008,s*.13,[(0,.052),(.012,.052),(.017,.01),(.09,.009),(.12,.054),(.188,.059)],ice,6)
                cyl(px+.313,.151,s*.13,.052,.047,'982f42',10)
        for px in ([-.54,.54] if long else [0]):
            lathe(px,0,0,[(0,.111),(.024,.111),(.048,.05),(.21,.028),(.235,.058)],gold,1)
            bulb(px,.32,0,.12,.198)
            light(px,.48,0,1.94,.68,'ffbe72')
for x in [-6.4,-2.15,2.1,6.35]:
    for z in [-2.44,2.44]:
        for s in S:
            for b,m,c in [(0,5,band),(.11,1,gold),(.163,9,warm)]:
                box(x,3.496,z+s*(2.44-b),4.25-2*b,.145 if not b else .064,.152 if not b else .043,c,m)
                box(x+s*(2.125-b),3.496,z,.152 if not b else .043,.145 if not b else .064,4.88-2*b,c,m)
            for a in S:
                with at(x+s*1.61,3.47,z+a*1.93,s*a*pi/4):
                    box(0,0,0,.971,.061,.056,gold,1,.01)
save()

begin('lodge',(21,0,-80),-pi/2)
batch('shell')
# Freestanding, two-sided roadside inn sign with brass poles and a starburst.
with at(-5.62,0,11.24):
    for s in S:
        cyl(s*1.5,2,0,.091,4,ink,1,16)
        for y in [.34,2.28,4.12]:
            cyl(s*1.5,y,0,.154,.31,gold,1)
    box(0,3.19,0,3.53,1.69,.31,ink,1,.145)
    hit(0,3.19,0,3.53,1.69,.31)
    for s in S:
        hit(s*1.5,1.2,0,.25,2.4,.25)
        with at(0,0,0,0 if s==1 else pi):
            box(0,3.19,.16,3.38,1.53,.043,gold,1,.02)
            box(0,3.19,.19,3.29,1.44,.045,'255668',1,.02)
            letters(0,3.46,.225,2.86,.653,'Lakeside',ivory,2,script)
            letters(0,2.813,.23,2.13,.268,'I   N   N',mint,2,deco)
            fan(0,4.04,.094,.78,gold)
save()

# Suspension cables and a two-sided enamel arch frame the commercial block.
begin('arcade')
batch('detail')
for z in [-31,-48,-61]:
    with at(0,0,z):
        for s in S:
            cyl(s*5.9,5.84,0,.079,1.78,ink,1)
            cyl(s*5.9,6.67,0,.139,.14,gold,1)
        for i in range(-13,13):
            a=i*5.9/13;b=(i+1)*5.9/13
            pole((a,5.29+.038*a*a,0),(b,5.29+.038*b*b,0),.022,ink)
            if z==-31 and abs(a)<3:continue
            cyl(a,5.22+.038*a*a,0,.044,.157,ink,1,8)
            bulb(a,5.076+.038*a*a,0,.098,.185)
with at(0,5.92,-31):
    for s in S:
        pole((s*5.9,.57,0),(s*2.57,.57,0),.07,ink)
        pole((s*5.9,-.27,0),(s*3.16,.57,0),.051,gold)
        for j in [0,1,2]:
            box(s*3.01,.015-j*.145,0,2.8-j*.67,.077,.1,gold,1,.024)
    box(0,0,0,5.98,1.23,.22,navy,1,.109)
    for s in S:
        with at(0,0,0,0 if s>0 else pi):
            for a in S:box(0,.533*a,.135,5.8,.045,.036,gold,1)
            letters(0,.099,.15,4.83,.51,'L A K E S I D E',ivory,2,deco)
            letters(0,-.331,.15,2.46,.143,'S O U T H   Q U A Y',mint,2,deco)
            fan(0,.629,0,.79,gold)
save()

# The theatre turns the corner onto the wharf road. Wrap the awning and
# lightbox around the masonry, with a stepped, ribbed lantern above.
begin('rivoli',(-9.9,.065,-38.7),pi/2)
batch('shell')
with at(-8.5,0,0):
    for y,r,col in [(3.02,1.09,ink),(3.13,1.12,gold),(3.51,1.076,'782a49'),(3.91,1.11,gold),(4.04,1.04,ink)]:
        cyl(0,y,0,r,.735 if y==3.51 else .119,col,1,36)
    for i in range(7):
        a=pi*i/12
        bulb(-.86*sin(a),2.9,.86*cos(a),.067,.112)
    lathe(0,4.08,0,[(0,.84),(.46,.58),(6.96,.58),(7.22,.77),(7.53,.77),(8.51,.26),(8.7,.23)],'923444',1,24)
    for y,r in [(4.33,.76),(4.74,.615),(11.05,.74),(11.38,.81),(11.68,.76),(12.04,.57)]:
        cyl(0,y,0,r,.115,gold,1,24)
    for i in range(5):
        a=pi*.125*i
        cyl(-.597*sin(a),7.79,.597*cos(a),.056,5.93,ivory,9)
    with at(0,0,0,-pi/2):
        box(-6.78,3.53,.52,13.56,.91,1.03,ink,1,.071)
        for h in [3.13,3.94]:box(-6.73,h,1.046,13.46,.042,.036,gold,1)
        for i in range(30):bulb(-.98-i*.422,3.002,.88,.073,.137)
        letters(-6.76,3.51,1.06,9.6,.46,'R I V O L I    •    P I C T U R E S',coral,11,deco)
        for i in range(4):
            with at(-2.76-i*2.77,1.71,.26):
                box(0,0,0,1.82,2.3,.23,ink,1,.048)
                box(0,0,.122,1.69,2.17,.053,gold,1,.023)
                box(0,0,.155,1.624,2.098,.028,[jade,band,'934435',navy][i])
                with at(0,.22,.18,pitch=pi/2):
                    cyl(0,0,0,.619,.032,[warm,mint,ivory,coral][i],9,32)
                for k in range(3):
                    x=(k-1)*.4
                    emit([(x-.379,-.399,.21),(x+.379,-.399,.21),(x,.41-abs(x)*.6,.21)],[(0,1,2)],navy if k==1 else steel)
                letters(0,-.62,.224,1.38,.25,['SUMMIT','TIDAL','ECHO','DUSK'][i],ivory,9,serif)
                letters(0,-.87,.224,.96,.081,'SOUTHERN  LIGHTS',white,9)
    with at(0,0,0,-pi/4):
        medallion(0,8.55,.72,.84,'R',ivory)
save()

# Corner deli clock and a curbside produce stand, leaving the door free.
begin('fruit',(10.3,.065,-38.6),-pi/2)
batch('detail')
with at(7.74,0,.54):
    medallion(0,4.86,.48,.9,'M',mint)
    box(0,4.86,-.12,.13,.13,1.28,ink,1)
    for s in S:box(s*.52,4.71,-.09,.089,.13,1.52,gold,1)
for x in [-5.83,-3.58,3.58,5.83]:
    with at(x,0,.88):
        box(0,.345,0,2.06,.69,.91,jade,0,.037,True)
        for y in [.12,.371,.608]:
            for s in S:box(0,y,s*.464,2.094,.166,.07,oak,5,.01)
        with at(0,.77,0,pitch=.24):
            box(0,0,0,2.02,.094,.85,band,5)
            for i in range(3):
                for j in range(8):
                    px=(j-3.5)*.24
                    lathe(px,.147,(i-1)*.244,[(-.1,.063),(-.05,.12),(.035,.118),(.091,.074)],['d95b35','f09d28','aac64f','bc3843'][int(x+6)%4],0,8)
            for s in S:
                box(0,.078,s*.442,2.12,.155,.05,oak,5)
                box(s*1.014,.078,0,.058,.155,.89,oak,5)
        box(0,.574,.533,.713,.324,.047,ink,1,.023)
        letters(0,.579,.57,.58,.151,'$  2.50',ivory,0)
save()

begin('outskirts')
batch('shell')
# Camp drive, gravel courts, north access to the recycling yard.
box(99,.017,22,54,.022,8.8,'94826d',8)
box(106,.012,10,49,.024,41,'aa9671',8)
box(106,.019,15,8,.02,21,'897a6f',8)
for x in [94,118.5]:
    for z in [7.5,23.5]:
        corner(x,z,14,7.94,.81,.033,'908575',7)
        for s in S:box(x,.036,z+3.52*s,12,.004,.12,ivory)
box(53,.013,-109,17,.023,22,'98836c',7)
box(33,.018,-82,8,.021,25,'605b64',8)
box(-33,.018,-82,8,.021,25,'605b64',8)
box(0,.017,-96,74,.025,8,'655e61',8)
for x in [-33,33]:
    for z in range(-91,-74,5):marking(x,z,.108,2.6,'ffc584')
save()
