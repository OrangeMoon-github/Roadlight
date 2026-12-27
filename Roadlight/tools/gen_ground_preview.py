#!/usr/bin/env python3
"""Build the hand-painted ground material review sheet (grass + asphalt swatches, 2x2 tiling,
palette chips and a painted road-through-meadow composition)."""
import os, math, numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from scipy.ndimage import gaussian_filter
TEX='assets/textures/ground'; OUT='docs/previews/ground'
os.makedirs(OUT,exist_ok=True)
grass=Image.open(os.path.join(TEX,'grass_handpainted_albedo.png')).convert('RGB')
road=Image.open(os.path.join(TEX,'asphalt_handpainted_albedo.png')).convert('RGB')

F_CN_B='/System/Library/Fonts/Hiragino Sans GB.ttc'
F_EN='/System/Library/Fonts/Avenir Next Condensed.ttc'
def font(path,idx,size):
    try:return ImageFont.truetype(path,size,index=idx)
    except Exception:return ImageFont.truetype(path,size)
def cn_b(s):return font(F_CN_B,2,s)
def cn_r(s):return font(F_CN_B,0,s)
def en_h(s):return font(F_EN,8,s)
def en_b(s):return font(F_EN,0,s)
def en_m(s):return font(F_EN,2,s)

def smoothstep(a,b,x):
    t=np.clip((x-a)/(b-a+1e-9),0,1);return t*t*(3-2*t)
def rounded_mask(w,h,r):
    m=Image.new('L',(w,h),0); d=ImageDraw.Draw(m); d.rounded_rectangle((0,0,w-1,h-1),r,fill=255); return m
def tile2x2(tex,size):
    # 2x2 tiling shown at half scale -> demonstrates seamless edges
    t=tex.resize((size//2,size//2),Image.LANCZOS)
    im=Image.new('RGB',(size,size))
    for y in (0,size//2):
        for x in (0,size//2): im.paste(t,(x,y))
    return im
def paste_round(dst,im,xy,r):
    w,h=im.size; x,y=xy
    m=rounded_mask(w,h,r)
    dst.paste(im,(x,y),m)
def hexc(h):return tuple(int(h[i:i+2],16) for i in (0,2,4))

W,H=2000,1520
sheet=Image.new('RGB',(W,H),(22,31,37)); dr=ImageDraw.Draw(sheet)
# subtle backdrop gradient
top=np.array([26,37,44],dtype=np.float32); bot=np.array([14,21,26],dtype=np.float32)
yg=np.linspace(0,1,H)[:,None]
bg=(top[None,None,:]*(1-yg[...,None])+bot[None,None,:]*yg[...,None])
bg=np.broadcast_to(bg,(H,W,3)).astype(np.uint8)
sheet=Image.fromarray(bg,'RGB'); dr=ImageDraw.Draw(sheet)

# header
dr.text((64,44),'余晖公路 · 地面材质',font=cn_b(54),fill=hexc('f1ead9'))
dr.text((66,114),'GROUND MATERIALS  ·  简约手绘风  /  HAND-PAINTED',font=cn_r(24),fill=hexc('8fa6ab'))
dr.text((W-64,66),'ROADLIGHT  /  GROUND 01',font=en_h(24),fill=hexc('6f8a90'),anchor='ra')
dr.line((64,152,W-64,152),fill=hexc('32434a'),width=2)

def card(x,y,w,h,fill='233139',outline='32454d'):
    dr.rounded_rectangle((x,y,x+w,y+h),26,fill=hexc(fill),outline=hexc(outline),width=2)

def swatch_info(idx_cn,name_cn,name_en,num,desc_lines,tags,palette,x,y,tex,accent):
    card(x,y,910,600)
    sw=tile2x2(tex,536)
    paste_round(sheet,sw,(x+30,y+32),22)
    # thin inner border
    dr.rounded_rectangle((x+30,y+32,x+30+535,y+32+535),22,outline=hexc('3b4d55'),width=2)
    # caption under swatch
    dr.text((x+34,y+574),'2 × 2 平铺预览  ·  无缝 SEAMLESS · 1024 × 1024',font=cn_r(17),fill=hexc('799297'))
    tx=x+610; ty=y+44
    dr.text((tx,ty),num,font=en_h(88),fill=hexc(accent))
    dr.text((tx+112,ty+16),name_cn,font=cn_b(42),fill=hexc('f3eddc'))
    dr.text((tx+114,ty+74),name_en,font=en_b(22),fill=hexc('88a0a5'))
    dr.line((tx,ty+116,tx+260,ty+116),fill=hexc(accent),width=4)
    yy=ty+140
    for line in desc_lines:
        dr.text((tx,yy),line,font=cn_r(21),fill=hexc('cdd9d7')); yy+=36
    yy+=22
    dr.text((tx,yy),'调色 / PALETTE',font=cn_r(17),fill=hexc('7e979c')); yy+=30
    for i,hx in enumerate(palette):
        cx=tx+i*54
        dr.rounded_rectangle((cx,yy,cx+44,yy+44),10,fill=hexc(hx),outline=hexc('42565e'),width=2)
    yy+=68
    for tg in tags:
        dr.text((tx,yy),tg,font=cn_r(18),fill=hexc('90a8ac')); yy+=29

# card 01 grass
swatch_info('01','草地','MEADOW GRASS','01',
    ['柔和色块 + 干净手绘草叶笔触','少量野花点缀，整体哑光不抢眼','有细微起伏的法线 / 粗糙度'],
    ['1024 × 1024  ·  无缝平铺','albedo / normal / rough 三张贴图'],
    ['4f8a43','77ad4b','97c45a','b0cf67','c3d474','f4efd8'],
    62,176,grass,'9ecb62')
# card 02 road
swatch_info('02','沥青道路','ASPHALT ROAD','02',
    ['沿路方向的宽笔触色带，保留手绘感','克制的灰白骨料笔触，干净不杂乱','低反差不抢车道线，哑光粗糙'],
    ['1024 × 1024  ·  无缝平铺','albedo / normal / rough 三张贴图'],
    ['3f4650','49515c','565f6a','646c75','8b8f93','e9e2cf'],
    1028,176,road,'8fa3b5')

# ---------------- composition: road through meadow ----------------
cy0=806
card(62,cy0,1876,650)
dr.text((96,cy0+26),'组合预览',font=cn_b(30),fill=hexc('f1ead9'))
dr.text((246,cy0+34),'·  ROAD THROUGH MEADOW  /  手绘道路穿过草地',font=cn_r(21),fill=hexc('8ba3a8'))
CW,CH=1808,516
cx0,cyy=96,cy0+88
# background grass tiled (tile ~340px -> 3m-ish)
tile=338
g=grass.resize((tile,tile),Image.LANCZOS)
comp=Image.new('RGB',(CW,CH))
for ty in range(0,CH,tile):
    for tx in range(0,CW,tile): comp.paste(g,(tx,ty))
arr=np.asarray(comp,dtype=np.float32).copy()
X,Y=np.meshgrid(np.arange(CW,dtype=np.float32),np.arange(CH,dtype=np.float32))
# road centre gentle S-curve
center=CW*0.50 + 26.0*np.sin(Y*0.0085+0.4) + 9.0*np.sin(Y*0.023+1.2)
halfw=166.0 + 9.0*np.sin(Y*0.017+0.8) + 4.0*np.sin(Y*0.041)
edge_n=gaussian_filter(np.random.default_rng(91).normal(0,1,(CH,CW)),2.0)
edge_n=edge_n/max(edge_n.std(),1e-5)
d=np.abs(X-center)
# soft grass/road verge: dusty transition band then asphalt
verge=smoothstep(halfw+26+edge_n*2.2,halfw+4+edge_n*1.4,d)
asph=smoothstep(halfw+5+edge_n*1.8,halfw-4+edge_n*1.2,d)
# sample road texture following road direction & curved lateral coordinate
road_arr=np.asarray(road,dtype=np.float32)
lat=np.clip((X-center)/halfw*0.5+0.5,0,1) # 0..1 across road
US=np.clip((lat*1024*0.92+120).astype(np.int32),0,1023)
VS=(Y*1.55).astype(np.int32)%1024
road_pix=road_arr[VS,US]
# warm dusty verge colour mixed from grass + muted sand
verge_col=np.array([124,118,96],dtype=np.float32)
arr=arr*(1-verge[...,None]*0.55)+verge_col[None,None,:]*verge[...,None]*0.55
# subtle soft contact darkening at road edge
shadow=np.exp(-((d-(halfw+4))/9.0)**2)*0.20
arr*= (1-shadow[...,None])
arr=arr*(1-asph[...,None])+road_pix*asph[...,None]
# --- painted lane markings (worn cream, hand-painted soft edges) ---
mark=np.zeros((CH,CW),dtype=np.float32)
# edge lines
for off in (-(halfw-27), (halfw-27)):
    line=np.exp(-((center+off-X)/5.2)**2)
    mark=np.maximum(mark,line)
# dashed centre line
dash=((Y+10)%132)<58
cl=np.exp(-(((center-X))/5.8)**2)*dash
mark=np.maximum(mark,cl)
# worn / rough hand-painted paint coverage
n1=gaussian_filter(np.random.default_rng(95).normal(0,1,(CH,CW)),1.3); n1/=max(n1.std(),1e-5)
wear=np.clip(0.80+0.22*n1,0.25,1.0)
mark=np.clip(mark*1.35,0,1)*wear*asph*0.88
paint_col=np.array([233,226,207],dtype=np.float32)
arr=arr*(1-mark[...,None])+paint_col[None,None,:]*mark[...,None]
comp=Image.fromarray(np.clip(arr,0,255).astype(np.uint8),'RGB').convert('RGBA')
# a few painted grass tufts overlapping the road edge
ov=Image.new('RGBA',(CW,CH),(0,0,0,0)); dd=ImageDraw.Draw(ov)
rng=np.random.default_rng(77)
def blade(pts,w0,w1,c,a):
    n=len(pts); L=[];R=[]
    pts=[(float(px),float(py)) for px,py in pts]
    for i,(x,y) in enumerate(pts):
        t=i/max(1,n-1); w=(w0*(1-t)+w1*t)*0.5
        if i==0:tx=pts[1][0]-x;ty=pts[1][1]-y
        elif i==n-1:tx=x-pts[i-1][0];ty=y-pts[i-1][1]
        else:tx=pts[i+1][0]-pts[i-1][0];ty=pts[i+1][1]-pts[i-1][1]
        l=math.hypot(tx,ty) or 1;nx=-ty/l;ny=tx/l
        L.append((x+nx*w,y+ny*w));R.append((x-nx*w,y-ny*w))
    dd.polygon(L+R[::-1],fill=(int(c[0]),int(c[1]),int(c[2]),int(a)))
def bez(p0,p1,p2,n=7):
    return [(float((1-t)**2*p0[0]+2*(1-t)*t*p1[0]+t*t*p2[0]),float((1-t)**2*p0[1]+2*(1-t)*t*p1[1]+t*t*p2[1])) for t in np.linspace(0,1,n)]
bcols=[(169,207,99),(143,190,85),(110,168,75),(79,140,71)]
for side in (-1,1):
    for k in range(30):
        y=float(rng.uniform(20,CH-20)); cc=CW*0.5+26.0*math.sin(y*0.0085+0.4)+9.0*math.sin(y*0.023+1.2); hw=166.0+9.0*math.sin(y*0.017+0.8)+4.0*math.sin(y*0.041); x=cc + side*(hw + rng.uniform(-8,10))
        for b in range(int(rng.integers(3,6))):
            ang=rng.uniform(-1.1,1.1)*side*(-1) # fan roughly outward/up
            ln=rng.uniform(22,50); ang=-math.pi/2+rng.uniform(-0.9,0.9)
            p0=(x+rng.uniform(-6,6),y+rng.uniform(-4,4)); p1=(p0[0]+math.cos(ang)*ln*0.55,p0[1]+math.sin(ang)*ln*0.55)
            p2=(p0[0]+math.cos(ang)*ln+rng.uniform(-6,6),p0[1]+math.sin(ang)*ln)
            c=bcols[rng.integers(0,len(bcols))]
            blade(bez(p0,p1,p2),3.6,0.9,c,int(rng.uniform(135,200)))
comp=Image.alpha_composite(comp,ov).convert('RGB')
paste_round(sheet,comp,(cx0,cyy),20)
dr.rounded_rectangle((cx0,cyy,cx0+CW-1,cyy+CH-1),20,outline=hexc('3b4d55'),width=2)
# bottom notes
dr.text((96,cy0+616),'注：以上为材质板预览，尚未替换游戏内现有地形 / 道路着色器；确认风格后再统一接入。',font=cn_r(18),fill=hexc('7f989d'))
dr.text((W-96,cy0+616),'ROADLIGHT  /  GROUND MATERIALS 01',font=en_b(18),fill=hexc('607a80'),anchor='ra')
sheet.save(os.path.join(OUT,'ground_grass_road_sheet.png'))
print('preview sheet saved',sheet.size)
