#!/usr/bin/env python3
"""Seamless lush meadow grass clump card (RGBA alpha cutout), anime/painterly BotW-style.
Many slender overlapping blades of uniform lush yellow-green with a smooth continuous gradient
(deep green root -> green-gold body -> lime-gold upper -> pale cream sunlit tip). No dark outline,
no per-blade colour tiers: blades differ only subtly in brightness so the field reads as one mass
and separation comes from sunlight glints / translucency in the shaders."""
import os, math, numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage
OUT='assets/textures/ground'; PREV='docs/previews/grass'
os.makedirs(OUT,exist_ok=True); os.makedirs(PREV,exist_ok=True)
S=1024; FINAL=512
rng=np.random.default_rng(20261228)
def col(h): return np.array([int(h[i:i+2],16) for i in (0,2,4)],dtype=np.float32)
def bez(p0,p1,p2,n=18):
    return [((1-t)**2*p0[0]+2*(1-t)*t*p1[0]+t*t*p2[0],(1-t)**2*p0[1]+2*(1-t)*t*p1[1]+t*t*p2[1]) for t in np.linspace(0,1,n)]
def stroke_poly(pts,w0,w1):
    n=len(pts); L=[];R=[]
    for i,(x,y) in enumerate(pts):
        t=i/max(1,n-1); w=(w0*(1-t*0.92)+w1*t)*0.5
        if i==0:tx=pts[1][0]-x;ty=pts[1][1]-y
        elif i==n-1:tx=x-pts[i-1][0];ty=y-pts[i-1][1]
        else:tx=pts[i+1][0]-pts[i-1][0];ty=pts[i+1][1]-pts[i-1][1]
        l=math.hypot(tx,ty) or 1.0; nx=-ty/l; ny=tx/l
        L.append((x+nx*w,y+ny*w)); R.append((x-nx*w,y-ny*w))
    return L+R[::-1]
def fill_blade(dr,pts,w0,w1,c,a=255):
    dr.polygon(stroke_poly(pts,w0,w1),fill=(int(c[0]),int(c[1]),int(c[2]),a))
    r=w0*0.5; x,y=pts[0]; dr.ellipse((x-r,y-r,x+r,y+r),fill=(int(c[0]),int(c[1]),int(c[2]),a))

# uniform lush meadow gradient stops along a blade (same hue family for all blades)
STOPS=[(0.00,col('4c5f2a')),(0.30,col('627733')),(0.55,col('7b8f3d')),(0.76,col('92a348')),(0.90,col('aeb45f')),(1.00,col('d0cc88'))]
def grad(t):
    t=min(1.0,max(0.0,t))
    for k in range(len(STOPS)-1):
        a0,c0=STOPS[k]; a1,c1=STOPS[k+1]
        if t<=a1:
            u=(t-a0)/max(1e-5,a1-a0); return c0*(1-u)+c1*u
    return STOPS[-1][1]

img=Image.new('RGBA',(S,S),(0,0,0,0)); dr=ImageDraw.Draw(img)
basex=S*0.5; basey=S*0.985

def blade(bx, ang, h, lean, w0, shade=1.0, back=False):
    p0=(bx,basey+rng.uniform(-3,3))
    p1=(bx+lean*0.32+rng.uniform(-20,20), basey-h*0.60)
    p2=(bx+lean+rng.uniform(-18,18), basey-h)
    pts=bez(p0,p1,p2,20); n=len(pts)
    # smooth gradient built from overlapping upper strips (12 steps -> visually continuous)
    for k in range(13):
        t=k/12.0
        i=max(0,min(n-3,int(round(t*(n-1)))))
        t2=max(t, 0.0001)
        wseg=w0*(1.0-t*0.92)+max(1.5,w0*0.05)*t
        cc=grad(t2)*shade*(0.94 if back else 1.0)
        fill_blade(dr,pts[i:],max(1.8,wseg),max(1.0,w0*0.045),cc,255)
    # clean pale sunlit edge on a minority of blades (light reflection, not colour blocking)
    if not back and rng.random()<0.30:
        hp=[]
        for i,(x,y) in enumerate(pts):
            tt=i/(n-1)
            if tt<0.42: continue
            w=(w0*(1-tt*0.92)+max(1.5,w0*0.05)*tt)*0.5
            hp.append((x+w*0.30,y))
        if len(hp)>=3:
            fill_blade(dr,hp,w0*0.14,max(1.0,w0*0.015),col('e2dca0'),190)

# slim dark-green thatch base to keep cards solid at ground level
for k in range(14):
    bx=basex+rng.uniform(-225,225); h=rng.uniform(90,210); ang=rng.uniform(-0.9,0.9)
    pts=bez((bx,basey+rng.uniform(-3,3)),(bx+math.sin(ang)*h*0.42,basey-h*0.7),(bx+math.sin(ang)*h,basey-h),7)
    fill_blade(dr,pts,rng.uniform(40,68),8,col('52642e')*rng.uniform(0.94,1.03),255)

# dense overlapping uniform slender blades (back -> front)
layers=[(26, 700, 950, 34, 54, -0.62, 0.62, True),
        (34, 600, 860, 30, 48, -0.58, 0.58, False),
        (22, 500, 760, 32, 54, -0.56, 0.56, False)]
for count, h0,h1,w0,w1, amin,amax, back in layers:
    for k in range(count):
        bx=basex+rng.uniform(-235,235)
        ang=rng.uniform(amin,amax)
        h=rng.uniform(h0,h1)
        lean=math.sin(ang)*h*rng.uniform(0.34,0.62)
        blade(bx,ang,h,lean,rng.uniform(w0,w1),shade=rng.uniform(0.955,1.045),back=back)

img=img.filter(ImageFilter.GaussianBlur(0.35))
out=img.resize((FINAL,FINAL),Image.LANCZOS)
# RGB alpha bleed: squeeze leaf colour outward into every transparent / semi-transparent fringe
# pixel (alpha untouched). Without this, transparent texels are black and linear filtering +
# mipmaps blend black into distant blade silhouettes, creating ugly dark outlines around far grass.
_a=np.asarray(out).astype(np.uint8).copy()
_alpha=_a[...,3]
_solid=_alpha>=150
_idx=ndimage.distance_transform_edt(~_solid,return_distances=False,return_indices=True)
_bleed=_a[_idx[0],_idx[1]].copy()
_bleed[...,3]=_alpha
out=Image.fromarray(_bleed,'RGBA')
out.save(os.path.join(OUT,'grass_card_tuft.png'))
prev=Image.new('RGBA',(1100,560),(30,40,36,255))
bg=Image.new('RGBA',(520,520),(137,146,82,255)); prev.paste(bg,(20,20)); prev.alpha_composite(out,(24,24))
prev.paste(Image.new('RGBA',(520,520),(22,26,28,255)),(580,20)); prev.alpha_composite(out,(580,24))
prev.save(os.path.join(PREV,'grass_card_tuft_preview.png'))
arr=np.asarray(out); print('unified grass card saved',out.size,'coverage',round(float((arr[...,3]>32).mean()),3))
