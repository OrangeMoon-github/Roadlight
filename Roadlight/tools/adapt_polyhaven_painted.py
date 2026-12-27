#!/usr/bin/env python3
"""Convert selected Poly Haven CC0 1K textures into our clean, simple hand-painted ground set.
Workflow: take structure (luminance pattern / joints / normal / roughness) from the CC0 base,
re-map into a limited water-gouache palette, flatten photo detail, then add restrained hand-painted
brush fields / dabs / fine grain. Outputs 1024² RGBA albedo/normal/roughness.
Sources: assets/third_party/polyhaven/1k/<id>/<id>_{diff,nor_gl,rough,ao,disp}_1k.jpg"""
import os, math, numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import gaussian_filter, median_filter
PH='assets/third_party/polyhaven/1k'; OUT='assets/textures/ground'
os.makedirs(OUT,exist_ok=True)
S=1024
rng=np.random.default_rng(20261229)

def load(asset,mp):
    return Image.open(os.path.join(PH,asset,'%s_%s_1k.jpg'%(asset,mp))).convert('RGB').resize((S,S),Image.LANCZOS)
def lum(img):
    a=np.asarray(img,dtype=np.float32)/255.0
    return a[...,0]*0.299+a[...,1]*0.587+a[...,2]*0.114
def col(h): return np.array([int(h[i:i+2],16) for i in (0,2,4)],dtype=np.float32)
def stretch(x,lo=2,hi=98):
    a=np.percentile(x,lo); b=np.percentile(x,hi)
    return np.clip((x-a)/max(1e-5,b-a),0,1)
def grad_map(t,stops):
    t=np.clip(t,0,1)
    out=np.zeros(t.shape+(3,),dtype=np.float32)
    for i in range(len(stops)-1):
        p0,c0=stops[i]; p1,c1=stops[i+1]
        m=(t>=p0)&(t<=p1)
        f=np.clip((t-p0)/max(1e-5,p1-p0),0,1)
        out[m]=c0[None,:]*(1-f[m,None])+c1[None,:]*f[m,None]
    return out
def noise(sigma,seed):
    r=np.random.default_rng(seed).standard_normal((S,S)).astype(np.float32)
    a=gaussian_filter(r,sigma,mode='wrap'); a=(a-a.mean())/max(a.std(),1e-6)
    return np.clip(a*0.5+0.5,0,1)
def quant_blend(rgb,colors=8,blend=0.45):
    im=Image.fromarray(np.clip(rgb,0,255).astype(np.uint8),'RGB')
    q=im.quantize(colors=colors,method=Image.Quantize.MEDIANCUT,dither=Image.Dither.NONE).convert('RGB')
    qa=np.asarray(q,dtype=np.float32)
    return rgb*(1-blend)+qa*blend
def save_set(name,albedo,normal,rough,ao=None,height=None):
    # albedo RGB (0..255 float)
    Image.fromarray(np.clip(albedo,0,255).astype(np.uint8),'RGB').convert('RGBA').save(os.path.join(OUT,name+'_albedo.png'))
    Image.fromarray(np.clip(normal,0,255).astype(np.uint8),'RGB').convert('RGBA').save(os.path.join(OUT,name+'_normal.png'))
    r=np.repeat(np.clip(rough,0,1)[...,None]*255.0,3,axis=2).astype(np.uint8)
    Image.fromarray(r,'RGB').convert('RGBA').save(os.path.join(OUT,name+'_rough.png'))
    if ao is not None:
        a=np.repeat(np.clip(ao,0,1)[...,None]*255.0,3,axis=2).astype(np.uint8)
        Image.fromarray(a,'RGB').convert('RGBA').save(os.path.join(OUT,name+'_ao.png'))
    if height is not None:
        h=np.repeat(np.clip(height,0,1)[...,None]*255.0,3,axis=2).astype(np.uint8)
        Image.fromarray(h,'RGB').convert('RGBA').save(os.path.join(OUT,name+'_height.png'))
    print('saved',name)

def normal_from_height(h,strength=10.0):
    dhx=(np.roll(h,-1,1)-np.roll(h,1,1))*0.5; dhy=(np.roll(h,-1,0)-np.roll(h,1,0))*0.5
    nx=-dhx*strength; ny=-dhy*strength; nz=np.ones_like(nx)
    ln=np.sqrt(nx*nx+ny*ny+nz*nz)
    return np.stack([nx/ln*0.5+0.5,ny/ln*0.5+0.5,nz/ln*0.5+0.5],axis=-1)*255.0
def simplify_normal(asset,strength=0.6,blur=0.6):
    n=np.asarray(load(asset,'nor_gl'),dtype=np.float32)/127.5-1.0
    for c in range(2):
        n[...,c]=gaussian_filter(n[...,c],blur,mode='wrap')
    n[...,0]*=strength; n[...,1]*=strength
    n[...,2]=np.sqrt(np.clip(1.0-n[...,0]**2-n[...,1]**2,0.05,1.0))
    ln=np.sqrt((n*n).sum(axis=2,keepdims=True)); n=n/np.maximum(ln,1e-5)
    return (n*0.5+0.5)*255.0
def simplify_rough(asset,lo,hi,blur=2.0):
    r=lum(load(asset,'rough'))
    r=gaussian_filter(r,blur,mode='wrap')
    return lo+(hi-lo)*np.clip(r,0,1)

# ---------- 1) Terracotta plaza tiles (Poly Haven patio_tiles) ----------
def painted_terracotta():
    src='patio_tiles'
    d=load(src,'diff'); L=lum(d)
    # keep tile/joint pattern but flatten photographic tonal noise
    Ls=gaussian_filter(L,0.7,mode='wrap')
    t=stretch(Ls,1,99)
    # slight hand-tile variation using broad wrapped noise
    n_big=noise(55,501); n_fine=noise(1.2,502)
    t=np.clip(t+(n_big-0.5)*0.05,0,1)
    stops=[(0.0,col('7d4a36')),(0.13,col('a25e44')),(0.28,col('bd7452')),(0.45,col('cf855e')),
           (0.64,col('dc986e')),(0.82,col('e8ad84')),(0.93,col('f0bf9b')),(1.0,col('f6d0b2'))]
    rgb=grad_map(t,stops)
    rgb=quant_blend(rgb,9,0.42)
    # soft painterly brush mottle
    mott=(noise(35,503)-0.5)*10.0+(noise(9,504)-0.5)*5.0
    rgb+=mott[...,None]
    # delicate hand-painted edge light from source displacement gradient
    H=lum(load(src,'disp')); Hs=gaussian_filter(H,1.2,mode='wrap')
    gy,gx=np.gradient(Hs)
    hl=np.clip((gx+gy)*1.8,0,1)
    rgb+=hl[...,None]*np.array([16,11,8])[None,None,:]
    # fine, restrained gouache grain
    rgb+=((noise(0.7,505)-0.5)*4.0)[...,None]
    # PBR: real tile height from Poly Haven displacement -> stronger bevel normals + cavity AO + matte rough variation
    Hd=lum(load(src,'disp')); Hn=stretch(gaussian_filter(Hd,1.1,mode='wrap'),2,98)
    n_med=noise(11,506); n_fine2=noise(1.4,507)
    h=np.clip(0.08+0.86*Hn+0.03*(n_med-0.5)+0.025*(n_fine2-0.5),0,1)
    nrm=normal_from_height(h,12.8)
    ao_src=lum(load(src,'ao')); ao_n=stretch(gaussian_filter(ao_src,1.4,mode='wrap'),3,97)
    ao=np.clip(0.36+0.64*np.clip(0.62*Hn+0.38*ao_n,0,1),0.30,1.0)
    rough=np.clip(0.80+0.13*(1.0-Hn)+0.05*n_med+0.028*n_fine2,0.76,0.97)
    save_set('painted_terracotta_tiles',rgb,nrm,rough,ao,h)

# ---------- 2) Cream stone pavers (Poly Haven precast_stone_paving layout -> clean painted tiles) ----------
def painted_stone():
    src='precast_stone_paving'
    # Poly Haven source provides the 4×4 square-paver layout and per-tile tonal character;
    # we repaint it as clean gouache tiles (no photographic stains/cracks) with the same grid.
    src_diff=load(src,'diff'); src_H=lum(load(src,'disp'))
    S4=4; cell=float(S)/float(S4)
    yy,xx=np.mgrid[0:S,0:S].astype(np.float32)+0.5
    fu=(xx/cell)%1.0; fv=(yy/cell)%1.0
    iu=np.floor(xx/cell).astype(int)%S4; iv=np.floor(yy/cell).astype(int)%S4
    du=np.minimum(fu,1.0-fu)*cell; dv=np.minimum(fv,1.0-fv)*cell
    jh=8.5   # half width of the clean grout seam
    dx=du-jh; dy=dv-jh
    inside=(dx>0)&(dy>0)
    n_edge=noise(0.02,611); n_big=noise(44,612); n_med=noise(10,613); n_fine=noise(1.2,614)
    e=np.minimum(dx,dy)+(n_edge-0.5)*2.6
    e=np.clip(e,0.0,1.0)
    bevel=e*e*(3.0-2.0*e)   # rounded chamfer
    # clean warm cream stone palette
    pal=np.array([col('d9c4a2'),col('e3d0ae'),col('ecdab9'),col('f0e0c1'),col('e6d3b2'),
                  col('d5bf9c'),col('f3e6cb'),col('e9d7b7')],dtype=np.float32)
    hsh=(np.sin(iu*127.1+iv*311.7+4.3)*43758.5453); hsh=hsh-np.floor(hsh)
    base=pal[(np.floor(hsh*len(pal)).astype(int))%len(pal)]
    # mild per-tile tonal hint from Poly Haven source (blurred, so stains disappear)
    src_l=np.asarray(src_diff.convert('L').resize((S,S),Image.LANCZOS),dtype=np.float32)/255.0
    tile_l=np.zeros((S4,S4),dtype=np.float32)
    for r in range(S4):
        for c in range(S4):
            ys=slice(r*int(cell)+30,(r+1)*int(cell)-30); xs=slice(c*int(cell)+30,(c+1)*int(cell)-30)
            tile_l[r,c]=float(np.clip(src_l[ys,xs].mean(),0.0,1.0))
    tl=tile_l[iv,iu]
    base=base*(0.95+0.10*((tl-tile_l.mean())/max(tile_l.std(),1e-4)*0.5+0.5))[...,None]
    # hand-painted broad mottling and soft brush warmth (clean, low contrast)
    rgb=base.copy()
    rgb+=((n_big-0.5)*11.0+(n_med-0.5)*6.0)[...,None]
    rgb[...,0]+=(noise(30,615)-0.5)*7.0
    rgb[...,2]+=(noise(30,616)-0.5)*7.0
    # soft grout + painted chamfer edge treatment
    grout=np.array([164,150,128],dtype=np.float32)[None,None,:]+((n_med-0.5)*10.0+(n_fine-0.5)*5.0)[...,None]
    bevel3=bevel[...,None]
    rgb=grout*(1-bevel3)+rgb*bevel3
    # subtle bevel highlight on the upper-left chamfer, contact shade at the base
    hl=np.clip(1.0-np.abs(e-0.32)/0.24,0,1)*(0.45+0.55*n_med)
    rgb+=hl[...,None]*np.array([15,13,10])[None,None,:]
    rgb*= (1.0-0.07*np.clip(1.0-e*4.0,0,1))[...,None]
    # tiny gouache grain, no stains
    rgb+=((n_fine-0.5)*3.2)[...,None]
    # PBR: clean bevel height -> strong readable normal, cavity AO & varied matte roughness
    h=np.where(inside,0.08*(1-bevel)+(0.86+0.035*n_med+0.02*(n_fine-0.5))*bevel,0.075+0.02*(n_med-0.5))
    nrm=normal_from_height(np.clip(h,0,1),11.4)
    ao=np.where(inside,(0.62+0.36*bevel)*(0.97+0.03*n_med),0.40+0.03*n_fine)
    ao=np.clip(gaussian_filter(ao,0.8,mode='wrap'),0.32,1.0)
    rough=np.where(inside,0.80+0.045*n_med+0.03*n_fine+0.12*(1-bevel),0.94+0.025*n_fine)
    save_set('painted_stone_pavers',rgb,nrm,rough,ao,h)

def smoothstep_np(a,b,x):
    t=np.clip((x-a)/(b-a+1e-9),0,1); return t*t*(3-2*t)

# ---------- shared painterly strokes / dabs ----------
def bez(p0,p1,p2,n=8):
    return [((1-t)**2*p0[0]+2*(1-t)*t*p1[0]+t*t*p2[0],(1-t)**2*p0[1]+2*(1-t)*t*p1[1]+t*t*p2[1]) for t in np.linspace(0,1,n)]
def stroke_poly(pts,w0,w1):
    n=len(pts); L=[];R=[]
    for i,(x,y) in enumerate(pts):
        t=i/max(1,n-1); w=(w0*(1-t)+w1*t)*0.5
        if i==0: tx=pts[1][0]-x;ty=pts[1][1]-y
        elif i==n-1: tx=x-pts[i-1][0];ty=y-pts[i-1][1]
        else: tx=pts[i+1][0]-pts[i-1][0];ty=pts[i+1][1]-pts[i-1][1]
        l=math.hypot(tx,ty) or 1.0; nx=-ty/l; ny=tx/l
        L.append((x+nx*w,y+ny*w)); R.append((x-nx*w,y-ny*w))
    return L+R[::-1]
def composite_layer(rgb, layer_rgba):
    base=Image.fromarray(np.clip(rgb,0,255).astype(np.uint8),'RGB').convert('RGBA')
    out=Image.alpha_composite(base,layer_rgba).convert('RGB')
    return np.asarray(out,dtype=np.float32)

def painted_gravel():
    src='gravel_floor_02'
    d=load(src,'diff'); L=lum(d)
    # low-frequency tonal field from Poly Haven + deliberately painted pebble dabs
    Lb=gaussian_filter(L,13.0,mode='wrap'); t=stretch(Lb,3,97)
    n_big=noise(52,701); t=np.clip(t*0.62+n_big*0.38,0,1)
    stops=[(0.0,col('746c59')),(0.25,col('8a8068')),(0.50,col('a09479')),(0.75,col('b7a98b')),(1.0,col('d2c4a4'))]
    rgb=grad_map(t,stops)
    rgb+=((noise(26,702)-0.5)*8.0)[...,None]
    # paint at 2x supersample: soft broad strokes + restrained hand-painted pebbles
    T=2048; rng2=np.random.default_rng(703)
    layer=Image.new('RGBA',(T,T),(0,0,0,0)); dr=ImageDraw.Draw(layer)
    pal=[col('6b6555'),col('817862'),col('958a71'),col('ab9d80'),col('c0b191'),col('d4c6a4')]
    # broad soft strokes
    for i in range(85):
        x,y=rng2.uniform(0,T),rng2.uniform(0,T); ln=rng2.uniform(150,390); ang=rng2.normal(0.3,0.7)
        pts=bez((x,y),(x+math.cos(ang)*ln*0.5+rng2.uniform(-30,30),y+math.sin(ang)*ln*0.5+rng2.uniform(-30,30)),(x+math.cos(ang)*ln,y+math.sin(ang)*ln),9)
        c=pal[rng2.integers(0,len(pal))]; a=int(rng2.uniform(18,38)); w=rng2.uniform(14,32)
        poly=[(px,py) for px,py in stroke_poly(pts,w,w*0.5)]
        for oy in (-T,0,T):
            for ox in (-T,0,T):
                bb=(min(p[0] for p in poly)+ox,min(p[1] for p in poly)+oy,max(p[0] for p in poly)+ox,max(p[1] for p in poly)+oy)
                if bb[2]<0 or bb[0]>T or bb[3]<0 or bb[1]>T:continue
                dr.polygon([(px+ox,py+oy) for px,py in poly],fill=(int(c[0]),int(c[1]),int(c[2]),a))
    layer=layer.filter(ImageFilter.GaussianBlur(14)).resize((S,S),Image.LANCZOS)
    rgb=composite_layer(rgb,layer)
    # pebbles: jittered grid, small irregular dabs, restrained contrast
    layer=Image.new('RGBA',(T,T),(0,0,0,0)); dr=ImageDraw.Draw(layer)
    agg=[col('6f6959'),col('827a66'),col('988c74'),col('b0a184'),col('c7b999'),col('d9ccb0'),col('8d8470')]
    grid=20
    for gy in range(grid):
        for gx in range(grid):
            if rng2.random()<0.22:continue
            cx=(gx+rng2.uniform(0.08,0.92))*T/grid; cy=(gy+rng2.uniform(0.08,0.92))*T/grid
            for k in range(int(rng2.integers(1,3))):
                x=cx+rng2.uniform(-22,22); y=cy+rng2.uniform(-22,22)
                w=rng2.uniform(8.0,17.0); h=rng2.uniform(5.0,11.0); ang=rng2.uniform(0,math.pi)
                c=agg[rng2.integers(0,len(agg))]; a=int(rng2.uniform(58,120))
                pts=[(x+math.cos(ang+j*2*math.pi/5)*w*(0.72+0.45*rng2.random()),y+math.sin(ang+j*2*math.pi/5)*h*(0.72+0.45*rng2.random())) for j in range(5)]
                for oy in (-T,0,T):
                    for ox in (-T,0,T):
                        if max(p[0] for p in pts)+ox<0 or min(p[0] for p in pts)+ox>T or max(p[1] for p in pts)+oy<0 or min(p[1] for p in pts)+oy>T:continue
                        dr.polygon([(px+ox,py+oy) for px,py in pts],fill=(int(c[0]),int(c[1]),int(c[2]),a))
    layer=layer.resize((S,S),Image.LANCZOS)
    rgb=composite_layer(rgb,layer)
    # fine grain + PBR: pebble height from source displacement -> normal/AO/roughness variation
    rgb+=((noise(0.8,704)-0.5)*3.0)[...,None]
    Hd=stretch(gaussian_filter(lum(load(src,'disp')),1.0,mode='wrap'),2,98)
    n_mid=noise(8,705); n_fin=noise(1.1,706)
    h=np.clip(0.08+0.84*Hd+0.05*(n_mid-0.5)+0.03*(n_fin-0.5),0,1)
    nrm=normal_from_height(h,3.0)
    ao_src=stretch(gaussian_filter(lum(load(src,'ao')),1.6,mode='wrap'),2,98)
    ao=np.clip(0.48+0.52*np.clip(0.65*Hd+0.35*ao_src,0,1),0.40,1.0)
    rough=np.clip(0.85+0.09*(1.0-Hd)+0.035*n_mid+0.022*n_fin,0.80,0.97)
    save_set('painted_gravel',rgb,nrm,rough,ao,h)

def painted_dirt():
    src='dirt'
    d=load(src,'diff'); L=lum(d)
    Lb=gaussian_filter(L,4.6,mode='wrap'); t=stretch(Lb,3,97)
    n_big=noise(58,801); t=np.clip(t*0.78+n_big*0.22,0,1)
    stops=[(0.0,col('695740')),(0.25,col('7d684a')),(0.50,col('927955')),(0.75,col('a88c64')),(1.0,col('bfa57a'))]
    rgb=grad_map(t,stops)
    rgb+=((noise(28,802)-0.5)*7.0)[...,None]
    # few soft painterly strokes + tiny pebbles/straw flecks
    T=2048; rng2=np.random.default_rng(803)
    layer=Image.new('RGBA',(T,T),(0,0,0,0)); dr=ImageDraw.Draw(layer)
    pal=[col('66543d'),col('7b6648'),col('917954'),col('a88e65'),col('bda378'),col('cdb58a')]
    for i in range(60):
        x,y=rng2.uniform(0,T),rng2.uniform(0,T); ln=rng2.uniform(140,360); ang=rng2.normal(0.2,0.6)
        pts=bez((x,y),(x+math.cos(ang)*ln*0.5+rng2.uniform(-30,30),y+math.sin(ang)*ln*0.5+rng2.uniform(-30,30)),(x+math.cos(ang)*ln,y+math.sin(ang)*ln),9)
        c=pal[rng2.integers(0,len(pal))]; a=int(rng2.uniform(18,40)); w=rng2.uniform(18,42)
        poly=[(px,py) for px,py in stroke_poly(pts,w,w*0.5)]
        for oy in (-T,0,T):
            for ox in (-T,0,T):
                if max(p[0] for p in poly)+ox<0 or min(p[0] for p in poly)+ox>T or max(p[1] for p in poly)+oy<0 or min(p[1] for p in poly)+oy>T:continue
                dr.polygon([(px+ox,py+oy) for px,py in poly],fill=(int(c[0]),int(c[1]),int(c[2]),a))
    layer=layer.filter(ImageFilter.GaussianBlur(16)).resize((S,S),Image.LANCZOS)
    rgb=composite_layer(rgb,layer)
    layer=Image.new('RGBA',(T,T),(0,0,0,0)); dr=ImageDraw.Draw(layer)
    grid=26
    for gy in range(grid):
        for gx in range(grid):
            if rng2.random()<0.55:continue
            cx=(gx+rng2.uniform(0.1,0.9))*T/grid; cy=(gy+rng2.uniform(0.1,0.9))*T/grid
            x=cx; y=cy; w=rng2.uniform(3.5,8.0); h=rng2.uniform(2.6,5.8); ang=rng2.uniform(0,math.pi)
            c=pal[rng2.integers(0,len(pal))]; a=int(rng2.uniform(55,120))
            pts=[(x+math.cos(ang+j*2*math.pi/5)*w*(0.72+0.45*rng2.random()),y+math.sin(ang+j*2*math.pi/5)*h*(0.72+0.45*rng2.random())) for j in range(5)]
            for oy in (-T,0,T):
                for ox in (-T,0,T):
                    if max(p[0] for p in pts)+ox<0 or min(p[0] for p in pts)+ox>T or max(p[1] for p in pts)+oy<0 or min(p[1] for p in pts)+oy>T:continue
                    dr.polygon([(px+ox,py+oy) for px,py in pts],fill=(int(c[0]),int(c[1]),int(c[2]),a))
    layer=layer.resize((S,S),Image.LANCZOS)
    rgb=composite_layer(rgb,layer)
    rgb+=((noise(0.9,804)-0.5)*5.0)[...,None]
    Hd=stretch(gaussian_filter(lum(load(src,'disp')),1.5,mode='wrap'),2,98)
    n_mid=noise(9,805); n_fin=noise(1.2,806)
    h=np.clip(0.08+0.82*Hd+0.055*(n_mid-0.5)+0.03*(n_fin-0.5),0,1)
    nrm=normal_from_height(h,5.2)
    ao_src=stretch(gaussian_filter(lum(load(src,'ao')),1.8,mode='wrap'),2,98)
    ao=np.clip(0.46+0.54*np.clip(0.6*Hd+0.4*ao_src,0,1),0.38,1.0)
    rough=np.clip(0.85+0.095*(1.0-Hd)+0.03*n_mid+0.02*n_fin,0.80,0.97)
    save_set('painted_dirt',rgb,nrm,rough,ao,h)

if __name__=='__main__':
    for fn in [painted_terracotta,painted_stone,painted_gravel,painted_dirt]:
        fn()
