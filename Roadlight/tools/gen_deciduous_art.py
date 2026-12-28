#!/usr/bin/env python3
"""Hand-painted deciduous street-tree art for Lakeside:
- deciduous_leaf_atlas.png (2x3): birch, aspen, linden, rowan sprays + rowan berry cluster + fresh tip
- tiling bark tiles: bark_birch/aspen/linden/rowan.png
RGB channels are bled into transparent pixels for clean alpha cutout mipmaps.
"""
import os, math, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import distance_transform_edt

OUT='assets/textures/vegetation'; PREV='docs/previews/environment/vegetation'
os.makedirs(OUT,exist_ok=True); os.makedirs(PREV,exist_ok=True)
def hx(h): return tuple(int(h[i:i+2],16) for i in (0,2,4))
def mix(a,b,t): return tuple(int(a[i]+(b[i]-a[i])*t) for i in range(3))
def bleed(img):
    a=np.asarray(img.convert('RGBA')).astype(np.float32); al=a[...,3]/255.0; rgb=a[...,:3]
    m=al<0.02
    if m.any() and (~m).any():
        idx=distance_transform_edt(m,return_distances=False,return_indices=True); rgb=rgb[idx[0],idx[1]]
    return Image.fromarray(np.dstack([rgb,a[...,3]]).clip(0,255).astype(np.uint8),'RGBA')

def leaf_shape(dr,cx,cy,ang,ln,wd,base,light,dark,serrated=False,heart=False,vein=True):
    ca,sa=math.cos(ang),math.sin(ang)
    def pt(u,v): return (cx+ca*u-sa*v, cy+sa*u+ca*v)
    def width_at(t):
        w=math.sin(t*math.pi)**0.72
        if heart and t<0.36: w*=1.0+0.50*(0.36-t)/0.36
        if serrated: w*=1.0+0.045*math.sin(t*math.pi*9.0)
        return w
    # Flat painted leaf silhouette: ONE solid colour, no painted light/shadow/highlight tiers.
    n=18
    pts=[]
    for i in range(n+1):
        t=i/n; u=(t-0.5)*ln; w=width_at(t)
        pts.append(pt(u,w*wd*0.5))
    for i in range(n,-1,-1):
        t=i/n; u=(t-0.5)*ln; w=width_at(t)
        pts.append(pt(u,-w*wd*0.5))
    dr.polygon(pts,fill=(*base,255))
    # extremely subtle same-hue midrib/veins only as leaf structure, not shading
    if vein:
        rib=mix(base,light,0.20)
        dr.line((*pt(-ln*0.42,0),*pt(ln*0.44,0)),fill=(*rib,150),width=max(1,int(ln*0.020)))
        for k in range(4):
            t=0.20+0.16*k
            u=(t-0.5)*ln
            wL=width_at(t)*wd*0.28
            for sg in (-1,1):
                dr.line((*pt(u,0),*pt(u+ln*0.09,sg*wL)),fill=(*rib,70),width=max(1,int(ln*0.012)))

def twig(dr,pts,w,col):
    dr.line(pts,fill=(*col,255),width=w,joint='curve')

def curve_pts(x0,y0,x1,y1,bend=(0,0),steps=12):
    out=[]
    for i in range(steps+1):
        t=i/steps
        out.append((x0+(x1-x0)*t+math.sin(t*math.pi)*bend[0], y0+(y1-y0)*t+math.sin(t*math.pi)*bend[1]))
    return out

def make_leaf_cell(kind,seed):
    S=512; rng=random.Random(seed)
    img=Image.new('RGBA',(S,S),(0,0,0,0)); dr=ImageDraw.Draw(img,'RGBA')
    stem=hx('4b3c2d'); stem_l=hx('7b6a50')
    base=(S*0.5,S*0.96)
    if kind=='birch':
        # airy birch branchlet with small triangular/diamond serrated leaves
        dk,md,lt,hi=[hx(c) for c in ('335a3d','5a8649','8ab263','c7d99a')]
        flat=mix(md,lt,0.55)
        main=curve_pts(base[0],base[1],S*0.53,S*0.07,(S*0.055,0),14)
        # small side twigs
        for k in range(6):
            t=0.18+0.14*k
            px,py=main[min(int(t*14),14)]
            side=1 if k%2==0 else -1
            ex=px+side*S*0.20; ey=py-S*0.14
            tw=curve_pts(px,py,ex,ey,(side*S*0.04,0),8)
            twig(dr,tw,4,stem)
            for j in range(5):
                tt=0.14+0.76*j/4.0
                bx,by=tw[min(int(tt*8),8)]
                side2=1 if j%2==0 else -1
                ang=-math.pi*0.5+side2*rng.uniform(0.75,1.15)
                ll=S*rng.uniform(0.11,0.145); wd=ll*rng.uniform(0.62,0.78)
                leaf_shape(dr,bx+math.cos(ang)*ll*0.45,by+math.sin(ang)*ll*0.45,ang,ll,wd,
                           flat,lt,dk,serrated=True)
        # alternating leaves along main stem
        for i in range(21):
            t=0.04+0.93*i/20.0
            bx,by=main[min(int(t*14),14)]
            side=1 if i%2==0 else -1
            ang=-math.pi*0.5+side*rng.uniform(0.72,1.12)
            ll=S*rng.uniform(0.125,0.165)*(1.0-0.15*t); wd=ll*rng.uniform(0.68,0.84)
            cx=bx+math.cos(ang)*ll*0.46; cy=by+math.sin(ang)*ll*0.46
            leaf_shape(dr,cx,cy,ang,ll,wd,flat,lt,dk,serrated=True)
        twig(dr,main,6,stem); twig(dr,main,2,stem_l)
    elif kind=='aspen':
        # rounded aspen leaves, denser and cool fresh green
        dk,md,lt,hi=[hx(c) for c in ('2e5238','4d7a45','7fa65f','c2d492')]
        flat=mix(md,lt,0.55)
        main=curve_pts(base[0],base[1],S*0.50,S*0.07,(S*0.03,0),14)
        for k in range(6):
            t=0.18+0.14*k
            px,py=main[min(int(t*14),14)]
            side=1 if k%2==0 else -1
            ex=px+side*S*0.22; ey=py-S*0.11
            tw=curve_pts(px,py,ex,ey,(side*S*0.04,0),8)
            twig(dr,tw,4,stem)
            for j in range(6):
                tt=0.12+0.82*j/5.0
                bx,by=tw[min(int(tt*8),8)]
                side2=1 if j%2==0 else -1
                ang=-math.pi*0.5+side2*rng.uniform(0.55,1.35)
                ll=S*rng.uniform(0.105,0.14); wd=ll*rng.uniform(0.86,1.05)
                leaf_shape(dr,bx+math.cos(ang)*ll*0.45,by+math.sin(ang)*ll*0.45,ang,ll,wd,
                           flat,lt,dk,serrated=False)
        for i in range(24):
            t=0.04+0.93*i/23.0
            bx,by=main[min(int(t*14),14)]
            side=1 if i%2==0 else -1
            ang=-math.pi*0.5+side*rng.uniform(0.55,1.28)
            ll=S*rng.uniform(0.115,0.155)*(1.0-0.18*t); wd=ll*rng.uniform(0.90,1.08)
            leaf_shape(dr,bx+math.cos(ang)*ll*0.46,by+math.sin(ang)*ll*0.46,ang,ll,wd,
                       flat,lt,dk)
        twig(dr,main,6,stem); twig(dr,main,2,stem_l)
    elif kind=='linden':
        # heart-shaped linden leaves, full lush spray
        dk,md,lt,hi=[hx(c) for c in ('284c35','416f40','6c9755','b4ce7d')]
        flat=mix(md,lt,0.55)
        main=curve_pts(base[0],base[1],S*0.50,S*0.065,(S*0.025,0),14)
        for k in range(4):
            t=0.25+0.18*k
            px,py=main[min(int(t*14),14)]
            side=1 if k%2==0 else -1
            ex=px+side*S*0.25; ey=py-S*0.12
            tw=curve_pts(px,py,ex,ey,(side*S*0.04,0),8)
            twig(dr,tw,5,stem)
            for j in range(5):
                tt=0.14+0.76*j/4.0
                bx,by=tw[min(int(tt*8),8)]
                side2=1 if j%2==0 else -1
                ang=-math.pi*0.5+side2*rng.uniform(0.65,1.15)
                ll=S*rng.uniform(0.16,0.20); wd=ll*rng.uniform(0.92,1.10)
                leaf_shape(dr,bx+math.cos(ang)*ll*0.45,by+math.sin(ang)*ll*0.45,ang,ll,wd,
                           flat,lt,dk,serrated=True,heart=True)
        for i in range(18):
            t=0.04+0.93*i/17.0
            bx,by=main[min(int(t*14),14)]
            side=1 if i%2==0 else -1
            ang=-math.pi*0.5+side*rng.uniform(0.65,1.12)
            ll=S*rng.uniform(0.165,0.205)*(1.0-0.18*t); wd=ll*rng.uniform(0.95,1.12)
            leaf_shape(dr,bx+math.cos(ang)*ll*0.46,by+math.sin(ang)*ll*0.46,ang,ll,wd,
                       flat,lt,dk,serrated=True,heart=True)
        twig(dr,main,7,stem); twig(dr,main,2,stem_l)
    elif kind=='rowan':
        # pinnate rowan leaves: several side stems of paired small leaflets
        dk,md,lt,hi=[hx(c) for c in ('31553c','507f49','7ea55e','bed283')]
        flat=mix(md,lt,0.55)
        main=curve_pts(base[0],base[1],S*0.50,S*0.06,(S*0.02,0),14)
        for k in range(5):
            t=0.12+0.17*k
            px,py=main[min(int(t*14),14)]
            side=1 if k%2==0 else -1
            ex=px+side*S*0.25; ey=py-S*(0.22-0.02*k)
            tw=curve_pts(px,py,ex,ey,(side*S*0.03,0),8)
            twig(dr,tw,4,stem)
            for j in range(9):
                tt=0.10+0.86*j/8.0
                bx,by=tw[min(int(tt*8),8)]
                for sgn in (-1,1):
                    ang=-math.pi*0.5+sgn*rng.uniform(0.8,1.25)
                    ll=S*rng.uniform(0.085,0.115)
                    leaf_shape(dr,bx+math.cos(ang)*ll*0.42,by+math.sin(ang)*ll*0.42,ang,ll,ll*0.55,
                               flat,lt,dk,serrated=True,vein=False)
        for i in range(15):
            tt=0.06+0.89*i/14.0
            bx,by=main[min(int(tt*14),14)]
            for sgn in (-1,1):
                ang=-math.pi*0.5+sgn*rng.uniform(0.85,1.18)
                ll=S*rng.uniform(0.095,0.125)
                leaf_shape(dr,bx+math.cos(ang)*ll*0.42,by+math.sin(ang)*ll*0.42,ang,ll,ll*0.58,
                           flat,lt,dk,serrated=True,vein=False)
        twig(dr,main,5,stem)
    elif kind=='berry':
        # rowan berry cluster: orange-red berries on small branching stems + a few leaves
        dk,md,lt,hi=[hx(c) for c in ('33553a','527e4b','7ea45d','c4d588')]
        flat=mix(md,lt,0.55)
        b_dk,b_md,b_lt,b_hi=[hx(c) for c in ('9a341e','cf4f24','f07a35','ffc06b')]
        cx,cy=S*0.5,S*0.56
        for br in range(5):
            ang=-math.pi*0.5+(br-2)*0.45+rng.uniform(-0.12,0.12)
            L=S*rng.uniform(0.22,0.34)
            ex=cx+math.cos(ang)*L; ey=cy+math.sin(ang)*L
            twig(dr,[(cx,cy),(ex,ey)],4,stem)
            # berries at ends & along
            for k in range(3):
                t=0.55+0.22*k
                bx=cx+(ex-cx)*t+rng.uniform(-12,12); by=cy+(ey-cy)*t+rng.uniform(-10,10)
                r=S*rng.uniform(0.036,0.050)
                # flat painted berry: one solid colour, no painted shadow / highlight tiers
                b_flat=mix(b_md,b_lt,0.42)
                dr.ellipse((bx-r,by-r*0.94,bx+r,by+r*0.94),fill=(*b_flat,255))
        # leaves around cluster
        for k in range(5):
            ang=-math.pi*0.5+(k-2)*0.62+rng.uniform(-0.15,0.15)
            ll=S*rng.uniform(0.17,0.23)
            lx=cx+math.cos(ang)*S*0.24; ly=cy+math.sin(ang)*S*0.24
            leaf_shape(dr,lx,ly,ang,ll,ll*0.42,flat,lt,dk,serrated=True,vein=False)
    else:
        # fresh light-green young tip spray
        dk,md,lt,hi=[hx(c) for c in ('456a3c','6e9448','9ebf68','d8e6a2')]
        flat=mix(md,lt,0.55)
        main=curve_pts(base[0],base[1],S*0.48,S*0.06,(S*0.035,0),14)
        for i in range(18):
            t=0.06+0.89*i/17.0
            bx,by=main[min(int(t*14),14)]
            side=1 if i%2==0 else -1
            ang=-math.pi*0.5+side*rng.uniform(0.72,1.15)
            ll=S*rng.uniform(0.10,0.135)*(1.0-0.15*t); wd=ll*rng.uniform(0.72,0.9)
            leaf_shape(dr,bx+math.cos(ang)*ll*0.45,by+math.sin(ang)*ll*0.45,ang,ll,wd,
                       flat,lt,dk,serrated=True)
        twig(dr,main,5,stem)
    cell=img.filter(ImageFilter.GaussianBlur(0.5)).resize((256,256),Image.LANCZOS).filter(ImageFilter.GaussianBlur(0.28))
    return cell

atlas=Image.new('RGBA',(512,768),(0,0,0,0))
kinds=['birch','aspen','linden','rowan','berry','tip']
for i,kind in enumerate(kinds):
    c=make_leaf_cell(kind,810+i*23)
    atlas.paste(c,((i%2)*256,(i//2)*256))
atlas=bleed(atlas)
atlas.save(os.path.join(OUT,'deciduous_leaf_atlas.png'))
pv=Image.new('RGBA',(512,768),(201,194,180,255));pv.alpha_composite(atlas)
pv.convert('RGB').save(os.path.join(PREV,'deciduous_leaf_atlas_preview.png'))
print('deciduous_leaf_atlas saved')

# ---------------- tiling bark textures ----------------
def tile_noise(size,seed,scale=8,octaves=3):
    rng=np.random.default_rng(seed)
    out=np.zeros((size,size),dtype=np.float32)
    amp=1.0;tot=0.0
    for o in range(octaves):
        n=max(2,int(scale*(2**o)))
        base=rng.random((n,n)).astype(np.float32)
        # tileable bilinear upsample
        yy,xx=np.mgrid[0:size,0:size].astype(np.float32)
        fx=xx/size*n; fy=yy/size*n
        x0=np.floor(fx).astype(int)%n; y0=np.floor(fy).astype(int)%n
        x1=(x0+1)%n; y1=(y0+1)%n
        tx=fx-np.floor(fx); ty=fy-np.floor(fy)
        tx=tx*tx*(3-2*tx); ty=ty*ty*(3-2*ty)
        v=(base[y0,x0]*(1-tx)+base[y0,x1]*tx)*(1-ty)+(base[y1,x0]*(1-tx)+base[y1,x1]*tx)*ty
        out+=v*amp; tot+=amp; amp*=0.55
    return out/tot

def _wrap_line(dr,pts,col,width,ox,oy):
    dr.line([(px+ox,py+oy) for px,py in pts],fill=col,width=int(width),joint='curve')

def make_bark(name,seed,base_hex,dark_hex,light_hex,kind):
    S=512; rng=random.Random(seed)
    base=np.array(hx(base_hex),dtype=np.float32)
    dark=np.array(hx(dark_hex),dtype=np.float32)
    light=np.array(hx(light_hex),dtype=np.float32)
    n1=tile_noise(S,seed,5,4)
    n2=tile_noise(S,seed+7,14,3)
    n3=tile_noise(S,seed+19,32,2)
    img=Image.new('RGBA',(S,S),tuple(int(c) for c in base)+(255,))
    arr=np.zeros((S,S,3),dtype=np.float32)
    arr[:]=base[None,None,:]
    arr=arr*(0.86+0.26*n1[...,None]) + (light-base)[None,None,:]*(n2[...,None]-0.5)*0.42 + (dark-base)[None,None,:]*(n3[...,None]-0.5)*0.16
    img=Image.fromarray(np.clip(arr,0,255).astype(np.uint8),'RGB').convert('RGBA')
    dr=ImageDraw.Draw(img,'RGBA')
    def wrap(fn):
        for ox in (-S,0,S):
            for oy in (-S,0,S):
                fn(ox,oy)
    if kind=='birch':
        # soft grey/pink papery smears
        for i in range(46):
            x=rng.uniform(0,S); y=rng.uniform(0,S); w=rng.uniform(24,110); h=rng.uniform(6,16)
            c=(*[int(v*.5+base[k]*.5) for k,v in enumerate(dark)],rng.randint(26,58))
            wrap(lambda ox,oy,x=x,y=y,w=w,h=h,c=c: dr.ellipse((x+ox-w/2,y+oy-h/2,x+ox+w/2,y+oy+h/2),fill=c))
        # fine dark horizontal lenticels
        for i in range(120):
            x=rng.uniform(0,S); y=rng.uniform(0,S); w=rng.uniform(8,58); h=rng.uniform(1.6,4.2)
            col=(*[int(v) for v in dark],rng.randint(70,170))
            wrap(lambda ox,oy,x=x,y=y,w=w,h=h,col=col: dr.rounded_rectangle((x+ox-w/2,y+oy-h/2,x+ox+w/2,y+oy+h/2),radius=max(1,h/2),fill=col))
        # peel curls: pale horizontal strips with a darker upper edge
        for i in range(26):
            x=rng.uniform(0,S); y=rng.uniform(0,S); w=rng.uniform(28,105); h=rng.uniform(4,9)
            wrap(lambda ox,oy,x=x,y=y,w=w,h=h: dr.rounded_rectangle((x+ox-w/2,y+oy-h/2,x+ox+w/2,y+oy+h/2),radius=4,fill=(*[int(v) for v in light],rng.randint(120,190))))
            wrap(lambda ox,oy,x=x,y=y,w=w,h=h: dr.line((x+ox-w*.35,y+oy-h*.45,x+ox+w*.35,y+oy-h*.45),fill=(*[int(v) for v in dark],90),width=2))
        # irregular dark peeling scars (curved blobs, not blocks)
        for i in range(17):
            cx=rng.uniform(0,S); cy=rng.uniform(0,S)
            w=rng.uniform(16,42); h=rng.uniform(9,24)
            pts=[]
            n=10
            for k in range(n):
                a=math.tau*k/n
                rr=1.0+0.25*math.sin(a*3+i)+rng.uniform(-0.15,0.15)
                pts.append((cx+math.cos(a)*w*rr, cy+math.sin(a)*h*rr*0.85))
            wrap(lambda ox,oy,pts=pts: dr.polygon([(px+ox,py+oy) for px,py in pts],fill=(*[int(v) for v in dark],rng.randint(190,235))))
            # pale curled paper lip under the scar
            lip=[(cx-w*0.75,cy+h*0.65),(cx+w*0.55,cy+h*0.55),(cx+w*0.68,cy+h*0.95),(cx-w*0.45,cy+h*1.05)]
            wrap(lambda ox,oy,lip=lip: dr.polygon([(px+ox,py+oy) for px,py in lip],fill=(*[int(v) for v in light],150)))
        # classic eyes / knots
        for i in range(14):
            x=rng.uniform(0,S); y=rng.uniform(0,S); w=rng.uniform(6,13); h=w*rng.uniform(1.2,2.2)
            wrap(lambda ox,oy,x=x,y=y,w=w,h=h: dr.ellipse((x+ox-w/2,y+oy-h/2,x+ox+w/2,y+oy+h/2),fill=(*[int(v) for v in dark],220)))
            wrap(lambda ox,oy,x=x,y=y,w=w,h=h: dr.ellipse((x+ox-w*.28,y+oy-h*.28,x+ox+w*.28,y+oy+h*.28),fill=(*[int(v) for v in light],120)))
    elif kind=='aspen':
        # pale smooth sage-grey bark with soft mottling, horizontal lenticels and eye knots
        for i in range(40):
            x=rng.uniform(0,S); y=rng.uniform(0,S); w=rng.uniform(26,100); h=rng.uniform(6,18)
            col=(*[int(v) for v in light],rng.randint(28,65)) if i%2==0 else (*[int(v) for v in dark],rng.randint(20,45))
            wrap(lambda ox,oy,x=x,y=y,w=w,h=h,col=col: dr.ellipse((x+ox-w/2,y+oy-h/2,x+ox+w/2,y+oy+h/2),fill=col))
        for i in range(70):
            x=rng.uniform(0,S); y=rng.uniform(0,S); w=rng.uniform(10,64); h=rng.uniform(1.5,3.6)
            col=(*[int(v) for v in dark],rng.randint(55,135))
            wrap(lambda ox,oy,x=x,y=y,w=w,h=h,col=col: dr.rounded_rectangle((x+ox-w/2,y+oy-h/2,x+ox+w/2,y+oy+h/2),radius=2,fill=col))
        for i in range(22):
            x=rng.uniform(0,S); y=rng.uniform(0,S); w=rng.uniform(8,18); h=w*rng.uniform(1.35,2.1)
            wrap(lambda ox,oy,x=x,y=y,w=w,h=h: dr.ellipse((x+ox-w*.72,y+oy-h*.72,x+ox+w*.72,y+oy+h*.72),fill=(*[int(v) for v in dark],130)))
            wrap(lambda ox,oy,x=x,y=y,w=w,h=h: dr.ellipse((x+ox-w/2,y+oy-h/2,x+ox+w/2,y+oy+h/2),fill=(*[int(v) for v in dark],215)))
            wrap(lambda ox,oy,x=x,y=y,w=w,h=h: dr.ellipse((x+ox-w*.26,y+oy-h*.28,x+ox+w*.2,y+oy+h*.16),fill=(*[int(v) for v in light],150)))
        for i in range(24):
            x=rng.uniform(0,S); y=rng.uniform(0,S); w=rng.uniform(18,82); h=rng.uniform(3,7)
            wrap(lambda ox,oy,x=x,y=y,w=w,h=h: dr.rounded_rectangle((x+ox-w/2,y+oy-h/2,x+ox+w/2,y+oy+h/2),radius=3,fill=(*[int(v) for v in light],rng.randint(70,135))))
    elif kind=='linden':
        # mature warm grey-brown bark: braided vertical ridges with jagged dark fissures
        def fissure(cx,cy,ln,wid,alpha,col,extra_bend):
            pts=[]
            for k in range(12):
                t=k/11.0
                px=cx+math.sin(t*4.4+extra_bend)*9*0.65+math.sin(t*11.0+extra_bend)*3.0
                py=cy+ln*t
                pts.append((px,py))
            wrap(lambda ox,oy: _wrap_line(dr,pts,(*[int(v) for v in col],alpha),wid,ox,oy))
        for i in range(24):
            x=rng.uniform(0,S); y=rng.uniform(0,S); ln=rng.uniform(120,380); w=rng.uniform(5,12)
            fissure(x,y,ln,w,rng.randint(150,220),dark,i*1.7)
        for i in range(18):
            x=rng.uniform(0,S); y=rng.uniform(0,S); ln=rng.uniform(100,320); w=rng.uniform(4,9)
            fissure(x,y,ln,w,rng.randint(90,160),light,i*2.1+0.7)
        # short connecting cracks & plates
        for i in range(44):
            x=rng.uniform(0,S); y=rng.uniform(0,S); ln=rng.uniform(18,70)
            ang=rng.uniform(-1.0,1.0)
            pts=[(x+math.cos(ang)*ln*t/4, y+math.sin(ang)*ln*t/4+math.sin(t*2+i)*3) for t in range(5)]
            wrap(lambda ox,oy,pts=pts: _wrap_line(dr,pts,(*[int(v) for v in dark],rng.randint(100,175)),rng.randint(2,5),ox,oy))
        for i in range(36):
            x=rng.uniform(0,S); y=rng.uniform(0,S); w=rng.uniform(12,55); h=rng.uniform(2,5)
            wrap(lambda ox,oy,x=x,y=y,w=w,h=h: dr.rounded_rectangle((x+ox-w/2,y+oy-h/2,x+ox+w/2,y+oy+h/2),radius=2,fill=(*[int(v) for v in light],rng.randint(35,80))))
    else:
        # rowan: smoother warm grey-brown bark, fine vertical grain + lenticels
        for i in range(28):
            x=rng.uniform(0,S); y0=rng.uniform(0,S); ln=rng.uniform(70,280); w=rng.uniform(2,5)
            pts=[(x+math.sin(k/8.0*4.0+i)*5.0, y0+ln*k/8.0) for k in range(9)]
            wrap(lambda ox,oy,pts=pts,w=w: _wrap_line(dr,pts,(*[int(v) for v in dark],rng.randint(70,145)),w,ox,oy))
        for i in range(17):
            x=rng.uniform(0,S); y0=rng.uniform(0,S); ln=rng.uniform(80,240); w=rng.uniform(4,8)
            pts=[(x+math.sin(k/7.0*4.2+i*1.3)*6+math.sin(k*1.7+i)*2.5, y0+ln*k/7.0) for k in range(8)]
            wrap(lambda ox,oy,pts=pts,w=w: _wrap_line(dr,pts,(*[int(v) for v in light],rng.randint(70,135)),w,ox,oy))
        for i in range(50):
            x=rng.uniform(0,S); y=rng.uniform(0,S); w=rng.uniform(8,42); h=rng.uniform(1.6,4.0)
            drc=(*[int(v) for v in dark],rng.randint(55,120))
            wrap(lambda ox,oy,x=x,y=y,w=w,h=h,drc=drc: dr.rounded_rectangle((x+ox-w/2,y+oy-h/2,x+ox+w/2,y+oy+h/2),radius=2,fill=drc))
        for i in range(22):
            x=rng.uniform(0,S); y=rng.uniform(0,S); w=rng.uniform(14,54); h=rng.uniform(2,5)
            wrap(lambda ox,oy,x=x,y=y,w=w,h=h: dr.rounded_rectangle((x+ox-w/2,y+oy-h/2,x+ox+w/2,y+oy+h/2),radius=2,fill=(*[int(v) for v in light],rng.randint(40,85))))
    img=img.convert('RGB').filter(ImageFilter.GaussianBlur(0.35))
    img.save(os.path.join(OUT,name))
    # ---- tiling normal map from painted height (luminance + soft noise) ----
    from scipy.ndimage import gaussian_filter
    lum=np.asarray(img.convert('L')).astype(np.float32)/255.0
    hgt=lum*0.85+n3*0.15
    hgt=gaussian_filter(hgt,sigma=0.8,mode='wrap')
    strength=3.4 if kind in ('birch','aspen') else 3.0
    dx=(np.roll(hgt,-1,axis=1)-np.roll(hgt,1,axis=1))*strength
    dy=(np.roll(hgt,-1,axis=0)-np.roll(hgt,1,axis=0))*strength
    nx=-dx; ny=dy; nz=np.ones_like(hgt)
    ln=np.sqrt(nx*nx+ny*ny+nz*nz)
    nor=np.dstack([(nx/ln*0.5+0.5),(ny/ln*0.5+0.5),(nz/ln*0.5+0.5)])
    nimg=Image.fromarray(np.clip(nor*255,0,255).astype(np.uint8),'RGB')
    nimg.save(os.path.join(OUT,name.replace('.png','_nor.png')))

make_bark('bark_birch.png',31,'e2dbc8','3f3a32','f5eedf','birch')
make_bark('bark_aspen.png',37,'c3c8b2','54594b','e6e8d8','aspen')
make_bark('bark_linden.png',41,'786a59','3a3026','a3937c','linden')
make_bark('bark_rowan.png',43,'7c6d5b','44392d','a79780','rowan')
# bark preview sheet (albedo + tiled albedo + tiled normal)
bp=Image.new('RGB',(1024+20,800),(201,194,180))
for i,n in enumerate(['bark_birch.png','bark_aspen.png','bark_linden.png','bark_rowan.png']):
    im=Image.open(os.path.join(OUT,n)).resize((250,250))
    bp.paste(im,(10+(i%4)*255,10))
    tile=Image.open(os.path.join(OUT,n)).resize((125,125))
    for tx in range(2):
        for ty in range(2):
            bp.paste(tile,(10+(i%4)*255+tx*125,270+ty*125))
    nor=Image.open(os.path.join(OUT,n.replace('.png','_nor.png'))).resize((125,125))
    for tx in range(2):
        for ty in range(2):
            bp.paste(nor,(10+(i%4)*255+tx*125,535+ty*125))
bp.save(os.path.join(PREV,'deciduous_bark_preview.png'))
print('bark textures + normals saved')
