#!/usr/bin/env python3
"""Stylized cartoon hand-painted building material set (clean, bold shapes, low detail, strong PBR relief).
Poly Haven CC0 bases guide palette / scale; surfaces are simplified into clean gouache colour fields with
chunky bevels, AO cavities and crisp height-derived normals. Also builds a subtle painted-metal set for
the rounded metal trim / structure language. Outputs 1024 RGBA to assets/textures/building/."""
import os, math, numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
OUT='assets/textures/building'; os.makedirs(OUT,exist_ok=True)
S=1024
yy,xx=np.mgrid[0:S,0:S].astype(np.float32)+0.5

def col(h): return np.array([int(h[i:i+2],16) for i in (0,2,4)],dtype=np.float32)
def stretch(x,lo=2,hi=98):
    a=np.percentile(x,lo); b=np.percentile(x,hi); return np.clip((x-a)/max(1e-5,b-a),0,1)
def noise(sigma,seed):
    r=np.random.default_rng(seed).standard_normal((S,S)).astype(np.float32)
    a=gaussian_filter(r,sigma,mode='wrap'); a=(a-a.mean())/max(a.std(),1e-5); return np.clip(a*0.5+0.5,0,1)
def smoothstep(a,b,x):
    t=np.clip((x-a)/(b-a+1e-9),0,1); return t*t*(3-2*t)
def normal_from_height(h,strength):
    dhx=(np.roll(h,-1,1)-np.roll(h,1,1))*0.5; dhy=(np.roll(h,-1,0)-np.roll(h,1,0))*0.5
    nx=-dhx*strength; ny=-dhy*strength; nz=np.ones_like(nx); ln=np.sqrt(nx*nx+ny*ny+nz*nz)
    return np.stack([nx/ln*0.5+0.5,ny/ln*0.5+0.5,nz/ln*0.5+0.5],axis=-1)*255.0
def save_set(name,albedo,nrm,rough,ao,h):
    Image.fromarray(np.clip(albedo,0,255).astype(np.uint8),'RGB').convert('RGBA').save(os.path.join(OUT,name+'_albedo.png'))
    Image.fromarray(np.clip(nrm,0,255).astype(np.uint8),'RGB').convert('RGBA').save(os.path.join(OUT,name+'_normal.png'))
    for tag,arr in [('rough',rough),('ao',ao),('height',h)]:
        a=np.repeat(np.clip(arr,0,1)[...,None]*255.0,3,axis=2).astype(np.uint8)
        Image.fromarray(a,'RGB').convert('RGBA').save(os.path.join(OUT,'%s_%s.png'%(name,tag)))
    print('saved',name)

def lerp_col(a,b,t): return a[None,None,:]*(1-t[...,None])+b[None,None,:]*t[...,None]

def painted_plaster():
    # clean cartoon plaster: almost flat warm off-white, only very broad soft gouache clouds
    n1=noise(95,2001); n2=noise(42,2002)
    t=np.clip(0.42+0.34*(n1-0.5)+0.18*(n2-0.5)+0.06*(noise(12,2003)-0.5),0,1)
    base=lerp_col(col('ded8cc'),col('f3eee4'),smoothstep(0.15,0.85,t))
    # faint broad warm/cool shifts
    base[...,0]+=(n1-0.5)*5.0; base[...,2]+=(n2-0.5)*5.0
    # PBR: soft broad trowel relief + large bevel panel feel
    hb=gaussian_filter(noise(70,2004),0,mode='wrap')
    h=np.clip(0.28+0.44*hb+0.12*(noise(22,2005)-0.5),0,1)
    nrm=normal_from_height(h,6.0)
    ao=np.clip(0.86+0.14*stretch(h,10,90),0,1)
    rough=np.clip(0.84+0.06*(noise(32,2006)-0.5)+0.04*(1.0-h),0.78,0.94)
    save_set('painted_plaster',base,nrm,rough,ao,h)

def painted_roof():
    # chunky rounded cartoon roof tiles (10 cols x 12 staggered rows) with strong bevels & deep seams
    cols,rows=10,12; tw=S/cols; th=S/rows
    row=np.floor((yy-1.0)/th).astype(int)%rows
    xf_raw=xx+ (row%2)*tw*0.5
    cix=np.floor((xf_raw-1.0)/tw).astype(int)%cols
    px=(xf_raw-1.0)-np.floor((xf_raw-1.0)/tw)*tw
    py=(yy-1.0)-np.floor((yy-1.0)/th)*th
    # rounded bottom tile lip: slightly curved bottom edge (scallop)
    lip=4.0*np.sin(np.clip(px/tw,0,1)*math.pi)
    gy=8.0-lip   # bottom seam varies -> subtle rounded bottom
    gx=5.5
    # signed distance to rounded tile rect (round bottom corners strongly, top corners small)
    rad_b=16.0; rad_t=4.0
    dx=np.minimum(px-gx, (tw-gx)-px)
    dy=np.minimum(py-2.5, (th-gy)-py)
    # corner rounding: use bottom corners radius rad_b, top rad_t
    bot=(py>th*0.52)
    rad=np.where(bot,rad_b,rad_t)
    # SDF approx for rounded rect inside cell
    qx=np.maximum(rad-dx,0); qy=np.maximum(rad-dy,0)
    inside_d=dx-dy*0  # helper
    # distance to edge positive inside; corner distance
    edge=np.minimum(dx,dy)
    corner=np.where((dx<rad)&(dy<rad), np.sqrt((rad-dx)**2+(rad-dy)**2), edge)
    # actually inside distance when in corner: rad - dist from corner circle centre
    cdist=np.where((dx<rad)&(dy<rad), rad-np.sqrt((rad-dx)**2+(rad-dy)**2), edge)
    mask=smoothstep(-1.6,1.6,cdist)
    bevel=smoothstep(0.0,9.0,cdist)
    # tile colours: neutral light stone/clay so building tint controls roof colour
    pal=np.array([col('cdc5b8'),col('d8d1c4'),col('c3baac'),col('ded7cb'),col('d2c9bb')],dtype=np.float32)
    hsh=(np.sin(cix*91.7+row*217.3+1.7)*43758.5453); hsh=hsh-np.floor(hsh)
    tile=pal[(np.floor(hsh*len(pal)).astype(int))%len(pal)]
    # row-to-row subtle shading (upper overlap casts shadow at top of tile)
    shade=0.93+0.09*smoothstep(0.0,th*0.65,py)
    tile=tile*shade[...,None]
    # soft broad painterly cloud on tiles
    cloud=noise(70,2101)
    tile+=((cloud-0.5)*9.0)[...,None]
    # dark seam/groove colour
    seam=col('6b6259')[None,None,:]+((noise(10,2102)-0.5)*6.0)[...,None]
    rgb=seam*(1-mask[...,None])+tile*mask[...,None]
    # thin bright rounded lip highlight along bottom edge
    lip_hi=np.clip(1.0-np.abs(cdist-4.0)/3.0,0,1)*smoothstep(0.55,0.8,py/th)
    rgb+=lip_hi[...,None]*np.array([14,13,11])[None,None,:]
    # height: tile top rises with bevel; seam recessed; PBR normal strong
    h=np.clip(0.10+0.80*bevel,0,1)
    h=gaussian_filter(h,0.7,mode='wrap')
    nrm=normal_from_height(h,11.0)
    ao=np.clip(0.34+0.66*bevel,0.28,1.0)
    rough=np.clip(0.70+0.16*(1.0-bevel)+0.05*(noise(18,2103)-0.5),0.64,0.92)
    save_set('painted_roof_tiles',rgb,nrm,rough,ao,h)

def painted_planks():
    # big clean cartoon planks (6 horizontal boards with staggered butt joints)
    rows=6; ph=S/rows
    row=np.floor((yy-1.0)/ph).astype(int)%rows
    py=(yy-1.0)-np.floor((yy-1.0)/ph)*ph
    # butt joint per row at pseudo-random x
    joints=np.array([0.18,0.62,0.34,0.80,0.06,0.48],dtype=np.float32)
    jx=(joints[row]*S)
    # wrapped distance to butt joint along x
    djb=np.abs(((xx-jx+S/2)%S)-S/2)
    gap_h=7.0; gap_v=4.5
    dh=py-gap_h*.5; dh2=(ph-gap_h*.5)-py
    dv=djb-gap_v*.5
    edge=np.minimum(np.minimum(dh,dh2),dv)
    mask=smoothstep(-1.4,1.6,edge)
    bevel=smoothstep(0.0,8.0,edge)
    pal=np.array([col('c9ae8b'),col('d2b896'),col('bfa27f'),col('d8c09f'),col('c4a886')],dtype=np.float32)
    hsh=(np.sin(row*71.3+np.floor((xx-jx+S/2)/S+0.5)*191.1+2.1)*43758.5453); hsh=hsh-np.floor(hsh)
    base=pal[(np.floor(hsh*len(pal)).astype(int))%len(pal)]
    # broad soft wood grain bands (2-3 low contrast waves, no fine noise)
    gy=py/ph
    grain=np.sin(gy*math.pi*2*2.0+np.sin(xx*0.006+row)*1.4)
    base=base*(1.0+0.045*grain[...,None])+((noise(60,2201)-0.5)*7.0)[...,None]
    seam=col('6f543c')[None,None,:]+((noise(12,2202)-0.5)*4.0)[...,None]
    rgb=seam*(1-mask[...,None])+base*mask[...,None]
    # subtle rounded highlight along plank top edge
    hi=np.clip(1.0-np.abs(dh-5.0)/3.5,0,1)*smoothstep(0.0,5.0,dh)
    rgb+=hi[...,None]*np.array([10,9,7])[None,None,:]
    h=np.clip(0.10+0.80*bevel,0,1)
    h=gaussian_filter(h,0.8,mode='wrap')
    nrm=normal_from_height(h,9.5)
    ao=np.clip(0.40+0.60*bevel,0.34,1.0)
    rough=np.clip(0.76+0.14*(1.0-bevel)+0.04*(noise(24,2203)-0.5),0.70,0.93)
    save_set('painted_planks',rgb,nrm,rough,ao,h)

def painted_marble():
    # clean pale marble slabs (3 rows, staggered 3 slabs per row) with rounded bevels, soft veins, no specks
    rows=3; cols=3; rh=S/rows
    # per-row joint offsets to stagger slabs
    offs=[0.0,0.33*S,0.66*S]
    row=np.floor((yy-1.0)/rh).astype(int)%rows
    py=(yy-1.0)-np.floor((yy-1.0)/rh)*rh
    xoff=np.array(offs,dtype=np.float32)[row]
    xr=xx+xoff
    cix=np.floor((xr-1.0)/rh).astype(int)%cols
    px=(xr-1.0)-np.floor((xr-1.0)/rh)*rh
    gap=4.0
    dx=np.minimum(px-gap*.5,(rh-gap*.5)-px)
    dy=np.minimum(py-gap*.5,(rh-gap*.5)-py)
    edge=np.minimum(dx,dy)
    mask=smoothstep(-1.2,1.4,edge)
    bevel=smoothstep(0.0,10.0,edge)
    pal=np.array([col('d9d3c9'),col('e2dcd2'),col('d0c9be'),col('e8e3da'),col('d6cfc5')],dtype=np.float32)
    hsh=(np.sin(cix*113.1+row*277.7+3.3)*43758.5453); hsh=hsh-np.floor(hsh)
    base=pal[(np.floor(hsh*len(pal)).astype(int))%len(pal)]
    # soft hand-painted veins: two broad warped bands only
    w1=np.sin((xx*2.1+yy*1.6)/S*math.pi*2+np.sin(yy/S*math.pi*2*2)*1.2+row*0.8)
    vein=np.clip(1.0-np.abs(w1)*7.0,0,1)**2.0
    base=base*(1-0.11*vein[...,None])+col('a9adb0')[None,None,:]*(0.11*vein[...,None])
    base+=((noise(64,2301)-0.5)*5.0)[...,None]
    seam=col('857d72')[None,None,:]
    rgb=seam*(1-mask[...,None])+base*mask[...,None]
    h=np.clip(0.08+0.84*bevel,0,1)
    h=gaussian_filter(h,0.8,mode='wrap')
    nrm=normal_from_height(h,7.5)
    ao=np.clip(0.42+0.58*bevel,0.36,1.0)
    rough=np.clip(0.58+0.16*(1.0-bevel)+0.035*(noise(30,2302)-0.5),0.52,0.82)
    save_set('painted_marble',rgb,nrm,rough,ao,h)

def painted_metal():
    # subtle painted metal: light neutral base, long soft brushed bands, crisp specular roughness variation
    # anisotropic streaks (long along U / x)
    r=np.random.default_rng(2401).standard_normal((S,S)).astype(np.float32)
    streak=gaussian_filter(r,sigma=(0.6,46.0),mode='wrap'); streak=(streak-streak.mean())/max(streak.std(),1e-5)
    broad=noise(70,2402)
    base=np.ones((S,S,3),dtype=np.float32)*col('d5d5d1')[None,None,:]
    base+=(streak[...,None]*3.0)+((broad-0.5)*8.0)[...,None]
    # subtle horizontal sheen bands
    band=np.sin(yy/S*math.pi*2*3.0+broad*2.0)
    base*=(1.0+0.025*band[...,None])
    h=np.clip(0.5+0.10*gaussian_filter(streak,sigma=(1.0,20.0),mode='wrap')+0.06*(broad-0.5),0,1)
    nrm=normal_from_height(h,2.0)
    ao=np.clip(0.94+0.06*broad,0.88,1.0)
    rough=np.clip(0.30+0.07*band+0.035*streak+0.03*(broad-0.5),0.20,0.44)
    save_set('painted_metal',base,nrm,rough,ao,h)

if __name__=='__main__':
    painted_plaster(); painted_roof(); painted_planks(); painted_marble(); painted_metal()
