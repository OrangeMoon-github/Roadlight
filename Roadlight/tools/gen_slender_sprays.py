#!/usr/bin/env python3
"""Dense, graceful cold-climate conifer spray atlas for Lakeside's slender 3D trees.
2x2 cells: weeping spruce/hemlock frond, columnar cypress/juniper frond,
silver-fir comb spray, fresh slender leader tip. Painted with thick overlapping
needle strokes so alpha-cutout foliage stays lush at distance / in mipmaps.
RGB channels are bled into transparent pixels to prevent dark fringes.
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

def leaf_stroke(dr,x0,y0,x1,y1,w,base,light,dark):
    dx,dy=x1-x0,y1-y0; L=max(math.hypot(dx,dy),1e-3); nx,ny=-dy/L,dx/L
    dr.line((x0+nx*w*.28,y0+ny*w*.28,x1+nx*w*.28,y1+ny*w*.28),fill=(*dark,255),width=max(2,int(w*.74)))
    dr.line((x0,y0,x1,y1),fill=(*base,255),width=max(2,int(w*.66)))
    dr.line((x0-nx*w*.25,y0-ny*w*.25,x1-nx*w*.25,y1-ny*w*.25),fill=(*light,255),width=max(2,int(w*.28)))

def curve_pts(x0,y0,x1,y1,bend=(0,0),drop=0.0,steps=12):
    out=[]
    for i in range(steps+1):
        t=i/steps
        x=x0+(x1-x0)*t + math.sin(t*math.pi)*bend[0]
        y=y0+(y1-y0)*t + math.sin(t*math.pi)*bend[1] + drop*t*t
        out.append((x,y))
    return out

def draw_curve(dr,pts,w,col):
    dr.line(pts,fill=(*col,255),width=w,joint='curve')

def needle_tuft(dr,rng,cx,cy,ang,ln,w,pal,lt_tip=0.5):
    dk,md,lt,hi=pal
    for k in range(3):
        a=ang+rng.uniform(-0.22,0.22)
        l=ln*rng.uniform(0.82,1.15)
        ex=cx+math.cos(a)*l; ey=cy+math.sin(a)*l
        leaf_stroke(dr,cx,cy,ex,ey,w*rng.uniform(0.8,1.15),
                    mix(md,lt,lt_tip*rng.random()+0.25),hi,dk)

def make_cell(kind,seed):
    S=512; rng=random.Random(seed)
    img=Image.new('RGBA',(S,S),(0,0,0,0)); dr=ImageDraw.Draw(img,'RGBA')
    stem=hx('3f382e'); stem_l=hx('76674f')
    if kind=='weeping':
        # lush weeping hemlock/spruce frond: arching main stem + drooping thick needle twiglets
        dk,md,lt,hi=[hx(c) for c in ('1d3d37','2f5a50','4f8170','93b3a2')]
        pal=(dk,md,lt,hi)
        base=(S*0.50,S*0.97)
        main=curve_pts(base[0],base[1],S*0.52,S*0.07,(S*0.03,0),0,14)
        # many side twiglets, densely needled
        for k in range(9):
            t=0.08+0.84*k/8.0
            px,py=main[min(int(t*14),14)]
            side=1 if k%2==0 else -1
            outang=-math.pi*0.5+side*rng.uniform(0.58,0.88)
            L=S*rng.uniform(0.20,0.29)*(1.0-0.30*t)
            ex=px+math.cos(outang)*L; ey=py+math.sin(outang)*L
            tw=curve_pts(px,py,ex,ey,(side*S*0.025,0),L*0.40,10)
            draw_curve(dr,tw,5,stem)
            for j in range(11):
                tt=0.08+0.88*j/10.0
                bx,by=tw[min(int(tt*10),10)]
                nl=S*rng.uniform(0.070,0.105)*(1.0-0.15*tt)
                for sgn in (-1,1):
                    na=outang+sgn*rng.uniform(0.52,0.88)
                    ex2=bx+math.cos(na)*nl; ey2=by+math.sin(na)*nl+L*0.08
                    leaf_stroke(dr,bx,by,ex2,ey2,max(5.0,S*0.0135),
                                mix(md,lt,0.20+0.55*tt),hi,dk)
            # dense terminal tuft
            for j in range(7):
                na=outang+rng.uniform(-0.7,0.7)
                needle_tuft(dr,rng,ex,ey,na,S*0.10,S*0.014,pal,0.65)
        # heavy comb needles along main stem
        for i in range(56):
            t=0.03+0.94*i/55.0
            bx,by=main[min(int(t*14),14)]
            nl=S*(0.080+0.035*(1-t))*rng.uniform(0.8,1.12)
            for sgn in (-1,1):
                na=-math.pi*0.5+sgn*rng.uniform(0.62,0.95)*(1.0-0.12*t)
                leaf_stroke(dr,bx,by,bx+math.cos(na)*nl,by+math.sin(na)*nl+6,max(5.0,S*0.012),
                            mix(dk,md,0.30+0.50*t),mix(md,hi,0.45),dk)
        draw_curve(dr,main,6,stem); draw_curve(dr,main,2,stem_l)
    elif kind=='cypress':
        # columnar cypress / pencil cedar: broad dense flame frond of overlapping scale sprays
        dk,md,lt,hi=[hx(c) for c in ('153c35','285c50','487c68','8cb09b')]
        base=(S*0.50,S*0.98)
        for br in range(9):
            t=br/8.0; off=t-0.5
            x0=base[0]+off*S*0.07
            topx=S*0.5+off*S*0.24+rng.uniform(-6,6)
            topy=S*(0.06+0.10*abs(off))
            pts=curve_pts(x0,S*0.96,topx,topy,(off*S*0.06,0),0,12)
            draw_curve(dr,pts,5,stem)
            for i in range(28):
                tt=0.07+0.90*i/27.0
                px,py=pts[min(int(tt*12),12)]
                if tt<0.12 and abs(off)>0.34: continue
                side=1 if i%2==0 else -1
                fl=S*(0.14-0.055*tt)*rng.uniform(0.78,1.15)
                for j in range(5):
                    s=0.35+0.17*j
                    ang=-math.pi*0.5+side*rng.uniform(0.28,0.68)
                    ex=px+math.cos(ang)*fl*s; ey=py+math.sin(ang)*fl*s
                    leaf_stroke(dr,px+(ex-px)*0.15,py+(ey-py)*0.15,ex,ey,max(5.5,S*0.014),
                                mix(dk,md,0.22+0.55*tt),mix(md,hi,0.35+0.3*rng.random()),dk)
            for i in range(30):
                tt=0.05+0.93*i/29.0
                bx,by=pts[min(int(tt*12),12)]
                nl=S*0.075
                for sgn in (-1,1):
                    na=-math.pi*0.5+sgn*rng.uniform(0.35,0.72)
                    leaf_stroke(dr,bx,by,bx+math.cos(na)*nl,by+math.sin(na)*nl,max(5.0,S*0.012),
                                mix(dk,md,0.35+0.4*tt),hi,dk)
    elif kind=='silver':
        # silver fir: lush comb spray, broad cool blue-silver needles swept forward
        dk,md,lt,hi=[hx(c) for c in ('224649','3e6765','6f938c','c5d7cc')]
        base=(S*0.50,S*0.97)
        pts=curve_pts(base[0],base[1],S*0.505,S*0.06,(S*0.020,0),0,12)
        # slightly shorter side comb twiglets to fill width softly
        for k in range(6):
            t=0.16+0.68*k/5.0
            px,py=pts[min(int(t*12),12)]
            side=1 if k%2==0 else -1
            ang=-math.pi*0.5+side*rng.uniform(0.52,0.72)
            L=S*(0.15-0.045*t)
            ex=px+math.cos(ang)*L; ey=py+math.sin(ang)*L
            draw_curve(dr,[(px,py),(ex,ey)],4,stem)
            for j in range(8):
                tt=0.1+0.85*j/7.0
                bx=px+(ex-px)*tt; by=py+(ey-py)*tt
                nl=S*rng.uniform(0.060,0.090)
                for sgn in (-1,1):
                    na=ang+sgn*rng.uniform(0.55,0.88)
                    leaf_stroke(dr,bx,by,bx+math.cos(na)*nl,by+math.sin(na)*nl+t*nl*0.25,max(5.5,S*0.014),
                                mix(md,lt,0.25+0.45*tt),hi,dk)
        for i in range(64):
            t=0.03+0.94*i/63.0
            bx,by=pts[min(int(t*12),12)]
            nl=S*(0.135+0.040*(1-t))*rng.uniform(0.78,1.10)
            for sgn in (-1,1):
                na=-math.pi*0.5+sgn*rng.uniform(0.50,0.82)
                dx=math.cos(na)*nl; dy=math.sin(na)*nl+t*nl*0.30
                leaf_stroke(dr,bx,by,bx+dx,by+dy,max(6.0,S*0.015),
                            mix(dk,md,0.28+0.45*t),mix(md,hi,0.48),dk)
        # frosty tips
        for i in range(26):
            t=0.18+rng.random()*0.78
            bx,by=pts[min(int(t*12),12)]
            sgn=1 if rng.random()<.5 else -1
            na=-math.pi*0.5+sgn*rng.uniform(0.60,0.90)
            nl=S*0.13
            leaf_stroke(dr,bx,by,bx+math.cos(na)*nl,by+math.sin(na)*nl,max(5.0,S*0.012),mix(md,lt,0.55),hi,dk)
        draw_curve(dr,pts,6,stem); draw_curve(dr,pts,2,stem_l)
    else:
        # fresh slender leader tip: airy young spray, dense soft needles
        dk,md,lt,hi=[hx(c) for c in ('2b4c43','487365','79a089','c6dcc7')]
        base=(S*0.50,S*0.97)
        pts=curve_pts(base[0],base[1],S*0.47,S*0.06,(S*0.035,0),0,14)
        for br in range(3):
            t=0.18+0.19*br
            bx,by=pts[min(int(t*14),14)]
            side=1 if br%2==0 else -1
            ang=-math.pi*0.5+side*rng.uniform(0.50,0.76)
            L=S*(0.25-0.05*br)
            ex=bx+math.cos(ang)*L; ey=by+math.sin(ang)*L
            tw=curve_pts(bx,by,ex,ey,(side*S*0.025,0),0,8)
            draw_curve(dr,tw,4,stem)
            for j in range(11):
                tt=0.08+0.88*j/10.0
                tx,ty=tw[min(int(tt*8),8)]
                nl=S*rng.uniform(0.065,0.095)
                for sgn in (-1,1):
                    na=ang+sgn*rng.uniform(0.48,0.82)
                    leaf_stroke(dr,tx,ty,tx+math.cos(na)*nl,ty+math.sin(na)*nl,max(5.0,S*0.013),md,hi,dk)
        for i in range(52):
            t=0.04+0.93*i/51.0
            bx,by=pts[min(int(t*14),14)]
            nl=S*(0.105+0.030*(1-t))*rng.uniform(0.78,1.12)
            for sgn in (-1,1):
                na=-math.pi*0.5+sgn*rng.uniform(0.52,0.88)
                leaf_stroke(dr,bx,by,bx+math.cos(na)*nl,by+math.sin(na)*nl,max(5.5,S*0.0135),
                            mix(md,lt,0.20+0.55*t),hi,dk)
        draw_curve(dr,pts,5,stem)
    cell=img.resize((256,256),Image.LANCZOS).filter(ImageFilter.GaussianBlur(0.20))
    return cell

atlas=Image.new('RGBA',(512,512),(0,0,0,0))
cov=[]
for i,kind in enumerate(['weeping','cypress','silver','tip']):
    cell=make_cell(kind,710+i*19)
    atlas.paste(cell,((i%2)*256,(i//2)*256))
    a=np.asarray(cell)[...,3]
    cov.append(round(float((a>48).mean())*100,1))
atlas=bleed(atlas)
atlas.save(os.path.join(OUT,'slender_spray_atlas.png'))
# preview with actual-size + on-wall fade check
pv=Image.new('RGBA',(512,512),(201,194,180,255)); pv.alpha_composite(atlas)
pv.convert('RGB').save(os.path.join(PREV,'slender_sprays_preview.png'))
# mip preview (simulate far foliage)
small=atlas.resize((128,128),Image.LANCZOS).resize((512,512),Image.NEAREST)
pv2=Image.new('RGBA',(512,512),(201,194,180,255)); pv2.alpha_composite(small)
pv2.convert('RGB').save(os.path.join(PREV,'slender_sprays_mip_preview.png'))
print('slender_spray_atlas saved coverage%',cov)
