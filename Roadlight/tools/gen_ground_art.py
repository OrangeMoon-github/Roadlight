#!/usr/bin/env python3
"""Hand-painted ground material textures: meadow grass and asphalt road.
Simple painterly style (broad soft brush colour fields + clean grass tufts / sparse aggregate dabs),
no photo noise, no busy patterns. Seamless 1024² albedo + subtle normal + roughness maps.
Run: python3 tools/gen_ground_art.py"""
import os, math, numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from scipy.ndimage import gaussian_filter
OUT='assets/textures/ground'; PREV='docs/previews/ground'
os.makedirs(OUT,exist_ok=True); os.makedirs(PREV,exist_ok=True)
S=2048; OUT_S=1024
rng=np.random.default_rng(20261227)

def pnoise(sigma,seed):
    r=np.random.default_rng(seed).standard_normal((S,S)).astype(np.float32)
    a=gaussian_filter(r,sigma,mode='wrap')
    a=(a-a.mean())/max(a.std(),1e-6)
    return np.clip(a*0.5+0.5,0,1)
def col(hexs): return np.array([int(hexs[i:i+2],16) for i in (0,2,4)],dtype=np.float32)
def softstep(a,b,x):
    t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def rgba(colarr,a=255):
    return (int(colarr[0]),int(colarr[1]),int(colarr[2]),int(a))
def wrap_draw(draw,fn,bbox=None):
    # fn(dx,dy) draws shape; repeat around edges for seamless tiling
    if bbox:
        x0,y0,x1,y1=bbox
        if x0>=0 and y0>=0 and x1<S and y1<S:
            fn(0,0); return
    for dy in (-S,0,S):
        for dx in (-S,0,S):
            fn(dx,dy)
def bez(p0,p1,p2,n=10):
    pts=[]
    for i in range(n+1):
        t=i/n; u=1-t
        pts.append((u*u*p0[0]+2*u*t*p1[0]+t*t*p2[0], u*u*p0[1]+2*u*t*p1[1]+t*t*p2[1]))
    return pts
def stroke_poly(pts,w0,w1):
    # tapered painterly stroke polygon (wide at start -> tip width w1), plus round base
    n=len(pts); left=[]; right=[]
    for i,(x,y) in enumerate(pts):
        t=i/max(1,n-1)
        w=(w0*(1-t)+w1*t)*0.5
        if i==0: tx=pts[1][0]-x; ty=pts[1][1]-y
        elif i==n-1: tx=x-pts[i-1][0]; ty=y-pts[i-1][1]
        else: tx=pts[i+1][0]-pts[i-1][0]; ty=pts[i+1][1]-pts[i-1][1]
        l=math.hypot(tx,ty) or 1.0; nx=-ty/l; ny=tx/l
        left.append((x+nx*w,y+ny*w)); right.append((x-nx*w,y-ny*w))
    return left+right[::-1]
def draw_stroke(draw,pts,w0,w1,c,a,dx=0,dy=0,base_cap=True):
    poly=stroke_poly(pts,w0,w1)
    poly=[(x+dx,y+dy) for x,y in poly]
    draw.polygon(poly,fill=(int(c[0]),int(c[1]),int(c[2]),int(a)))
    if base_cap:
        r=w0*0.5; x,y=pts[0][0]+dx,pts[0][1]+dy
        draw.ellipse((x-r,y-r,x+r,y+r),fill=(int(c[0]),int(c[1]),int(c[2]),int(a)))
def finish(rgb_img,alpha_layer):
    # alpha_layer RGBA drawn on transparent; composite
    return Image.alpha_composite(rgb_img.convert('RGBA'),alpha_layer)
def to_albedo(img,name):
    im=img.convert('RGBA').resize((OUT_S,OUT_S),Image.LANCZOS)
    im.save(os.path.join(OUT,name))
    return im
def normal_rough(height,rough,fname_n,fname_r,strength=5.0):
    h=gaussian_filter(height.astype(np.float32),1.0,mode='wrap')
    dhx=(np.roll(h,-1,1)-np.roll(h,1,1))*0.5
    dhy=(np.roll(h,-1,0)-np.roll(h,1,0))*0.5
    nx=-dhx*strength; ny=-dhy*strength; nz=np.ones_like(nx)
    ln=np.sqrt(nx*nx+ny*ny+nz*nz)
    nrm=np.stack([nx/ln*0.5+0.5,ny/ln*0.5+0.5,nz/ln*0.5+0.5],axis=-1)
    # Terrain3D expects RGBA layers and stores height in normal-map alpha; a varying alpha also keeps Godot from stripping alpha.
    n_rgb=(np.clip(nrm,0,1)*255.0).astype(np.uint8)
    hn=(h-h.min())/max(1e-5,h.max()-h.min())
    ha=(185.0+60.0*hn).astype(np.uint8)
    Image.fromarray(np.dstack([n_rgb,ha]),'RGBA').resize((OUT_S,OUT_S),Image.LANCZOS).save(os.path.join(OUT,fname_n))
    r=np.repeat(np.clip(rough,0,1)[...,None]*255.0,3,axis=2).astype(np.uint8)
    ra=(np.clip(rough,0,1)*0.4+0.6)*255.0
    Image.fromarray(np.dstack([r,ra.astype(np.uint8)]),'RGBA').resize((OUT_S,OUT_S),Image.LANCZOS).save(os.path.join(OUT,fname_r))

def save_albedo_alpha(img,name,rough_name):
    im=img.convert('RGB').resize((OUT_S,OUT_S),Image.LANCZOS).convert('RGBA')
    a=Image.open(os.path.join(OUT,rough_name)).convert('L').resize((OUT_S,OUT_S),Image.LANCZOS)
    im.putalpha(a)
    im.save(os.path.join(OUT,name))
    return im

# =====================================================================
# 1) HAND-PAINTED MEADOW GRASS
# =====================================================================
ALB_NAME='grass_handpainted_albedo.png'
def paint_grass():
    n_big=pnoise(210,301); n_mid=pnoise(72,302); n_small=pnoise(22,303); n_fine=pnoise(5,304)
    deep=col('4d5f2c'); mid=col('6b7d3a'); light=col('889a47'); sun=col('b6ba6b'); warm=col('9daa52'); olive=col('788b3d')
    # soft large painterly colour fields
    t=softstep(0.28,0.74,n_big*0.6+n_mid*0.4)
    base=deep[None,None,:]*(1-t[...,None])+mid[None,None,:]*t[...,None]
    t2=softstep(0.45,0.82,n_mid*0.55+n_small*0.45)
    base=base*(1-(t2[...,None]*0.55))+light[None,None,:]*(t2[...,None]*0.55)
    t3=softstep(0.55,0.88,n_big*0.5+n_small*0.5)
    base=base*(1-t3[...,None]*0.28)+sun[None,None,:]*(t3[...,None]*0.28)
    base=base+(n_fine[...,None]-0.5)*9.0
    img=Image.fromarray(np.clip(base,0,255).astype(np.uint8),'RGB').convert('RGBA')
    # ---- broad soft brush colour strokes ----
    layer=Image.new('RGBA',(S,S),(0,0,0,0)); dr=ImageDraw.Draw(layer)
    palette=[deep,mid,light,sun,warm,olive,col('8fa04b')]
    for i in range(95):
        x,y=rng.uniform(0,S),rng.uniform(0,S); ln=rng.uniform(130,340); ang=rng.normal(-0.6,0.75)
        p1=(x+math.cos(ang)*ln*0.5+rng.uniform(-40,40), y+math.sin(ang)*ln*0.5+rng.uniform(-40,40))
        p2=(x+math.cos(ang)*ln, y+math.sin(ang)*ln)
        pts=bez((x,y),p1,p2,10); w=rng.uniform(18,42); c=palette[rng.integers(0,len(palette))]; a=int(rng.uniform(20,42))
        bb=(min(p[0] for p in pts)-w*2,max(0,min(p[1] for p in pts)-w*2),max(p[0] for p in pts)+w*2,min(S,max(p[1] for p in pts)+w*2))
        wrap_draw(dr,lambda dx,dy,pts=pts,w=w,c=c,a=a:draw_stroke(dr,pts,w,w*0.55,c,a,dx,dy),bb)
    layer=layer.filter(ImageFilter.GaussianBlur(3.5)); img=finish(img,layer)
    # ---- medium soft strokes ----
    layer=Image.new('RGBA',(S,S),(0,0,0,0)); dr=ImageDraw.Draw(layer)
    for i in range(250):
        x,y=rng.uniform(0,S),rng.uniform(0,S); ln=rng.uniform(50,140); ang=rng.normal(-0.8,0.85)
        p1=(x+math.cos(ang)*ln*0.5+rng.uniform(-18,18), y+math.sin(ang)*ln*0.5+rng.uniform(-18,18))
        p2=(x+math.cos(ang)*ln, y+math.sin(ang)*ln)
        pts=bez((x,y),p1,p2,8); w=rng.uniform(7,17); c=palette[rng.integers(0,len(palette))]; a=int(rng.uniform(26,58))
        bb=(min(p[0] for p in pts)-w*2,min(p[1] for p in pts)-w*2,max(p[0] for p in pts)+w*2,max(p[1] for p in pts)+w*2)
        wrap_draw(dr,lambda dx,dy,pts=pts,w=w,c=c,a=a:draw_stroke(dr,pts,w,w*0.35,c,a,dx,dy),bb)
    layer=layer.filter(ImageFilter.GaussianBlur(1.3)); img=finish(img,layer)
    # ---- grass tufts: clean tapered blades, mostly upright, hand-painted clusters ----
    layer=Image.new('RGBA',(S,S),(0,0,0,0)); dr=ImageDraw.Draw(layer)
    blade_cols=[col('c9cd83'),col('d9d795'),col('b5be69'),col('96a652'),col('e5dfa7'),col('7f9143')]
    shadow_col=col('3f5026')
    grid=15
    for gy in range(grid):
        for gx in range(grid):
            bx=(gx+rng.uniform(0.15,0.85))*S/grid; by=(gy+rng.uniform(0.15,0.85))*S/grid
            # soft base shadow
            r=rng.uniform(18,32)
            wrap_draw(dr,lambda dx,dy,bx=bx,by=by,r=r: dr.ellipse((bx-r+dx,by-r*0.45+dy,bx+r+dx,by+r*0.45+dy),fill=(int(shadow_col[0]),int(shadow_col[1]),int(shadow_col[2]),30)))
            nblade=int(rng.integers(4,7))
            for k in range(nblade):
                ang=rng.uniform(-1.25,1.25)
                ln=rng.uniform(46,108)*(0.8+0.25*math.sin(ang*ang))
                tipx=bx+math.sin(ang)*ln; tipy=by-math.cos(ang)*ln
                ctrlx=bx+math.sin(ang*0.55)*ln*0.55+rng.uniform(-10,10); ctrly=by-math.cos(ang*0.55)*ln*0.55
                pts=bez((bx+rng.uniform(-7,7),by+rng.uniform(-3,3)),(ctrlx,ctrly),(tipx,tipy),8)
                w=rng.uniform(5.5,11.0); c=blade_cols[rng.integers(0,len(blade_cols))]
                # delicate shadow blade behind
                if k%2==0:
                    wrap_draw(dr,lambda dx,dy,pts=pts,w=w:draw_stroke(dr,pts,w,w*0.15,shadow_col,60,dx+4,dy+5))
                a=int(rng.uniform(120,188))
                wrap_draw(dr,lambda dx,dy,pts=pts,w=w,c=c,a=a:draw_stroke(dr,pts,w,w*0.12,c,a,dx,dy))
    # ---- small fine blade accents ----
    grid=22
    for gy in range(grid):
        for gx in range(grid):
            if rng.random()<0.22: continue
            bx=(gx+rng.uniform(0.05,0.95))*S/grid; by=(gy+rng.uniform(0.05,0.95))*S/grid
            for k in range(int(rng.integers(1,4))):
                ang=rng.uniform(-1.3,1.3); ln=rng.uniform(20,46)
                tip=(bx+math.sin(ang)*ln+rng.uniform(-8,8),by-math.cos(ang)*ln)
                ctrl=(bx+math.sin(ang)*ln*0.5+rng.uniform(-6,6),by-math.cos(ang)*ln*0.5)
                pts=bez((bx,by),ctrl,tip,6)
                c=blade_cols[rng.integers(0,len(blade_cols))]; a=int(rng.uniform(56,104)); w=rng.uniform(2.8,5.0)
                bb=(min(p[0] for p in pts)-8,min(p[1] for p in pts)-8,max(p[0] for p in pts)+8,max(p[1] for p in pts)+8)
                wrap_draw(dr,lambda dx,dy,pts=pts,w=w,c=c,a=a:draw_stroke(dr,pts,w,w*0.15,c,a,dx,dy),bb)
    # ---- sparse hand-painted wildflowers (cream petals + warm centres), small & uncluttered ----
    fg=5
    for gy in range(fg):
        for gx in range(fg):
            if rng.random()>0.72: continue
            fx=(gx+rng.uniform(0.2,0.8))*S/fg; fy=(gy+rng.uniform(0.2,0.8))*S/fg
            # tiny stem + two leaf strokes
            for k in range(2):
                ang=rng.uniform(-0.8,0.8)
                pts=bez((fx,fy),(fx+math.sin(ang)*9,fy-14),(fx+math.sin(ang)*18,fy-28+rng.uniform(-4,4)),5)
                wrap_draw(dr,lambda dx,dy,pts=pts:draw_stroke(dr,pts,3.0,0.8,col('617335'),180,dx,dy))
            nf=2 if rng.random()<0.5 else 3
            for f in range(nf):
                cx=fx+rng.uniform(-16,16); cy=fy-30+rng.uniform(-12,10)
                pr=rng.uniform(4.0,5.6)
                petal=col('f4efd8') if rng.random()<0.72 else col('f3e29a')
                for k in range(4):
                    a=k*math.pi/2+rng.uniform(-0.15,0.15)
                    px=cx+math.cos(a)*pr*0.95; py=cy+math.sin(a)*pr*0.95
                    rr=pr*0.78
                    wrap_draw(dr,lambda dx,dy,px=px,py=py,rr=rr,petal=petal:dr.ellipse((px-rr+dx,py-rr+dy,px+rr+dx,py+rr+dy),fill=rgba(petal,230)))
                wrap_draw(dr,lambda dx,dy,cx=cx,cy=cy:dr.ellipse((cx-2.5+dx,cy-2.5+dy,cx+2.5+dx,cy+2.5+dy),fill=(243,201,92,240)))
    img=finish(img,layer)
    # height / normal / roughness: gentle clump relief + fine grain, matte
    h=(n_mid-0.5)*0.35+(n_small-0.5)*0.35+(n_fine-0.5)*0.4+0.15
    normal_rough(h,0.88+0.06*n_fine+0.02*(n_small-0.5),'grass_handpainted_normal.png','grass_handpainted_rough.png',strength=3.2)
    alb=save_albedo_alpha(img,'grass_handpainted_albedo.png','grass_handpainted_rough.png')
    return alb

# =====================================================================
# 2) HAND-PAINTED ASPHALT ROAD
# =====================================================================
ALB_NAME='asphalt_handpainted_albedo.png'
def paint_road():
    n_big=pnoise(240,401); n_mid=pnoise(78,402); n_small=pnoise(18,403); n_fine=pnoise(4.5,404); n_clump=pnoise(46,405)
    deep=col('454d58'); mid=col('505a66'); light=col('5f6976'); pale=col('6f7883'); warm=col('626266'); dust=col('727371')
    # calm slate base, gentle warm/cool brush fields (less cloudy than before)
    t=softstep(0.25,0.76,n_big*0.5+n_mid*0.5)
    base=deep[None,None,:]*(1-t[...,None])+mid[None,None,:]*t[...,None]
    t2=softstep(0.52,0.88,n_small*0.6+n_mid*0.4)
    base=base*(1-t2[...,None]*0.16)+light[None,None,:]*(t2[...,None]*0.16)
    t3=softstep(0.58,0.90,n_big*0.45+n_clump*0.55)
    base=base*(1-t3[...,None]*0.11)+warm[None,None,:]*(t3[...,None]*0.11)
    base=base+(n_fine[...,None]-0.5)*4.0
    img=Image.fromarray(np.clip(base,0,255).astype(np.uint8),'RGB').convert('RGBA')
    # ---- broad hand-painted brush bands along road direction (vertical) ----
    layer=Image.new('RGBA',(S,S),(0,0,0,0)); dr=ImageDraw.Draw(layer)
    pal=[deep,mid,light,pale,dust,col('3b434e'),col('58626e'),col('6a717a')]
    for i in range(140):
        x,y=rng.uniform(0,S),rng.uniform(0,S); ln=rng.uniform(170,440); ang=math.pi/2+rng.normal(0,0.14)
        p1=(x+math.cos(ang)*ln*0.5+rng.uniform(-34,34),y+math.sin(ang)*ln*0.5+rng.uniform(-24,24))
        p2=(x+math.cos(ang)*ln+rng.uniform(-26,26),y+math.sin(ang)*ln)
        pts=bez((x,y),p1,p2,10); w=rng.uniform(12,34); c=pal[rng.integers(0,len(pal))]; a=int(rng.uniform(34,64))
        bb=(min(p[0] for p in pts)-w*2,min(p[1] for p in pts)-w*2,max(p[0] for p in pts)+w*2,max(p[1] for p in pts)+w*2)
        wrap_draw(dr,lambda dx,dy,pts=pts,w=w,c=c,a=a:draw_stroke(dr,pts,w,w*0.55,c,a,dx,dy),bb)
    layer=layer.filter(ImageFilter.GaussianBlur(1.15)); img=finish(img,layer)
    # ---- finer cross / diagonal brush dabs for painterly asphalt surface ----
    layer=Image.new('RGBA',(S,S),(0,0,0,0)); dr=ImageDraw.Draw(layer)
    for i in range(300):
        x,y=rng.uniform(0,S),rng.uniform(0,S); ln=rng.uniform(38,130); ang=math.pi/2+rng.normal(0,0.42)
        p1=(x+math.cos(ang)*ln*0.5+rng.uniform(-14,14),y+math.sin(ang)*ln*0.5+rng.uniform(-14,14))
        p2=(x+math.cos(ang)*ln+rng.uniform(-10,10),y+math.sin(ang)*ln)
        pts=bez((x,y),p1,p2,7); w=rng.uniform(5.5,14); c=pal[rng.integers(0,len(pal))]; a=int(rng.uniform(38,74))
        bb=(min(p[0] for p in pts)-w*2,min(p[1] for p in pts)-w*2,max(p[0] for p in pts)+w*2,max(p[1] for p in pts)+w*2)
        wrap_draw(dr,lambda dx,dy,pts=pts,w=w,c=c,a=a:draw_stroke(dr,pts,w,w*0.35,c,a,dx,dy),bb)
    layer=layer.filter(ImageFilter.GaussianBlur(0.55)); img=finish(img,layer)
    # ---- subtle worn repair patches ----
    layer=Image.new('RGBA',(S,S),(0,0,0,0)); dr=ImageDraw.Draw(layer)
    for i in range(10):
        cx,cy=rng.uniform(0,S),rng.uniform(0,S); rx,ry=rng.uniform(65,160),rng.uniform(85,220); a=int(rng.uniform(8,16))
        c=warm if rng.random()<0.5 else deep
        pts=[(cx+math.cos(t)*rx*rng.uniform(0.85,1.15),cy+math.sin(t)*ry*rng.uniform(0.85,1.15)) for t in np.linspace(0,2*math.pi,14,endpoint=False)]
        bb=(cx-rx*1.3,cy-ry*1.3,cx+rx*1.3,cy+ry*1.3)
        wrap_draw(dr,lambda dx,dy,pts=pts,c=c,a=a:dr.polygon([(x+dx,y+dy) for x,y in pts],fill=rgba(c,a)),bb)
    layer=layer.filter(ImageFilter.GaussianBlur(14)); img=finish(img,layer)
    # ---- hand-painted aggregate: clustered irregular paint dabs & short flecks ----
    layer=Image.new('RGBA',(S,S),(0,0,0,0)); dr=ImageDraw.Draw(layer)
    agg_cols=[col('858b92'),col('95999c'),col('a6a49f'),col('727882'),col('626872'),col('9b9488'),col('b0ada5')]
    grid=32
    for gy in range(grid):
        for gx in range(grid):
            # gentle clustered density from low-frequency noise
            if rng.random()<0.22: continue
            cx=(gx+rng.uniform(0.08,0.92))*S/grid; cy=(gy+rng.uniform(0.08,0.92))*S/grid
            cl=float(n_clump[int(cy)%S,int(cx)%S])
            count=2 if cl>0.58 else 1
            for k in range(count):
                x=cx+rng.uniform(-15,15); y=cy+rng.uniform(-15,15)
                w=rng.uniform(4.0,9.0); h=rng.uniform(2.8,6.0); ang=rng.uniform(0,math.pi)
                c=agg_cols[rng.integers(0,len(agg_cols))]; a=int(rng.uniform(95,190))
                if rng.random()<0.30:
                    # short painterly fleck
                    ex=x+math.cos(ang)*rng.uniform(8,20); ey=y+math.sin(ang)*rng.uniform(8,20)
                    pts=[(x+rng.uniform(-2,2),y+rng.uniform(-2,2)),(ex+rng.uniform(-2,2),ey+rng.uniform(-2,2))]
                    wrap_draw(dr,lambda dx,dy,pts=pts,c=c,a=a,h=h:draw_stroke(dr,pts,h*1.2,h*0.4,c,a,dx,dy,False))
                else:
                    pts=[]
                    for j in range(5):
                        rr=0.72+0.45*rng.random(); t=ang+j*2*math.pi/5
                        pts.append((x+math.cos(t)*w*rr,y+math.sin(t)*h*rr))
                    wrap_draw(dr,lambda dx,dy,pts=pts,c=c,a=a:dr.polygon([(px+dx,py+dy) for px,py in pts],fill=rgba(c,a)))
    # a few slightly larger pale stones so the painted surface reads at distance
    for i in range(160):
        x,y=rng.uniform(0,S),rng.uniform(0,S); w=rng.uniform(6.0,12.0); h=rng.uniform(4.0,8.0); ang=rng.uniform(0,math.pi)
        c=agg_cols[rng.integers(0,len(agg_cols))]; a=int(rng.uniform(80,155)); pts=[]
        for j in range(5):
            rr=0.70+0.45*rng.random(); t=ang+j*2*math.pi/5
            pts.append((x+math.cos(t)*w*rr,y+math.sin(t)*h*rr))
        wrap_draw(dr,lambda dx,dy,pts=pts,c=c,a=a:dr.polygon([(px+dx,py+dy) for px,py in pts],fill=rgba(c,a)))
    img=finish(img,layer)
    h=(n_fine-0.5)*0.46+(n_small-0.5)*0.25+(n_mid-0.5)*0.12+0.12
    normal_rough(h,0.86+0.05*n_fine+0.025*(n_mid-0.5),'asphalt_handpainted_normal.png','asphalt_handpainted_rough.png',strength=2.0)
    alb=save_albedo_alpha(img,'asphalt_handpainted_albedo.png','asphalt_handpainted_rough.png')
    return alb

if __name__=='__main__':
    grass=paint_grass(); road=paint_road()
    print('ground textures saved:', grass.size, road.size)
