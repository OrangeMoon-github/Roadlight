#!/usr/bin/env python3
"""Generate hand-painted alpine terrain layer textures (rock / snow / scree):
1024x1024 seamless RGBA albedo + tangent-space normal maps for Terrain3D layers.
Rock: natural banded blue-grey alpine slate with weathered warm faces, subtle
strata and sparse fractures (seamless spectral noise; no obvious repeating cells).
Snow: soft cool-white wind drifts with gentle blue hollows.
Scree: grey-brown talus gravel with subtle angular facets."""
import os, numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
ROOT=os.path.abspath(os.path.join(os.path.dirname(__file__),'..'))
OUT=os.path.join(ROOT,'assets','terrain','layers')
os.makedirs(OUT,exist_ok=True)
N=1024
yy,xx=np.mgrid[0:N,0:N].astype(np.float32)/N

def norm(a):
    a=a-a.mean(); a=a/(a.std()+1e-6); return a.astype(np.float32)

def spectral(beta,seed,amin=1.0,amax=64.0,ax=1.0,ay=1.0):
    r=np.random.default_rng(seed)
    fx=np.fft.fftfreq(N)[None,:]*N
    fy=np.fft.fftfreq(N)[:,None]*N
    kx=fx*ax; ky=fy*ay
    k=np.sqrt(kx*kx+ky*ky)+1e-6
    mag=k**(-beta)*np.exp(-(k/amax)**2)
    mag[k<amin]=0.0
    spec=mag*np.exp(1j*r.uniform(0,2*np.pi,(N,N)))
    return norm(np.fft.ifft2(spec).real)

def sstep(x,a,b):
    t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)

def voronoi(cells,seed):
    r=np.random.default_rng(seed)
    jx=r.uniform(0.10,0.90,(cells,cells)).astype(np.float32)
    jy=r.uniform(0.10,0.90,(cells,cells)).astype(np.float32)
    cr=r.uniform(0.0,1.0,(cells,cells)).astype(np.float32)
    X=xx*cells; Y=yy*cells
    ix=np.floor(X).astype(np.int32); iy=np.floor(Y).astype(np.int32)
    f1=np.full((N,N),1e9,np.float32); f2=np.full((N,N),1e9,np.float32)
    best_r=np.zeros((N,N),np.float32)
    for dy in (-1,0,1):
        cy=(iy+dy)%cells
        for dx in (-1,0,1):
            cx=(ix+dx)%cells
            px=(ix+dx)+jx[cy,cx]; py=(iy+dy)+jy[cy,cx]
            d=np.sqrt((X-px)**2+(Y-py)**2).astype(np.float32)
            closer=d<f1
            f2=np.where(closer,f1,np.minimum(f2,d))
            best_r=np.where(closer,cr[cy,cx],best_r)
            f1=np.where(closer,d,f1)
    return f1,f2,(f2-f1).astype(np.float32),best_r

def normal_map(h,strength):
    dx=(np.roll(h,1,axis=1)-np.roll(h,-1,axis=1))*0.5
    dy=(np.roll(h,1,axis=0)-np.roll(h,-1,axis=0))*0.5
    nx=-dx*strength; ny=-dy*strength; nz=np.ones_like(h)
    l=np.sqrt(nx*nx+ny*ny+nz*nz)
    out=np.stack([(nx/l)*0.5+0.5,(ny/l)*0.5+0.5,(nz/l)*0.5+0.5],axis=-1)
    return np.clip(out*255.0,0,255).astype(np.uint8)

def save_rgb(name,arr):
    rgb=np.clip(arr,0,255).astype(np.uint8)
    lum=rgb.astype(np.float32).mean(axis=-1)
    alpha=np.clip(238.0+lum*0.062,238,254).astype(np.uint8)
    rgba=np.concatenate([rgb,alpha[...,None]],axis=-1)
    Image.fromarray(rgba,'RGBA').save(os.path.join(OUT,name))

# ================= ROCK =================
large=spectral(2.3,11,1,6)
med=spectral(2.1,12,3,18)
fine=spectral(1.9,13,8,80)
veryfine=spectral(1.6,14,20,180)
warp=spectral(2.3,15,1,5)
# irregular strata: anisotropic noise bands (soft, no regular sine stripes)
bandA=spectral(2.0,16,2,22,ax=0.42,ay=1.15)
bandB=spectral(2.0,17,2,22,ax=1.15,ay=0.42)
strata=norm(bandA*0.58+bandB*0.32+warp*0.30)
# sparse winding fracture lines from zero contour of a mid-frequency field
crf=spectral(2.2,18,3,26)
crack=1.0-sstep(np.abs(crf),0.02,0.16)
crf2=spectral(2.1,19,6,50)
crack2=1.0-sstep(np.abs(crf2),0.015,0.11)
fmod=sstep(spectral(2.3,20,1,8),-0.25,0.9)
cracks=np.clip(crack*0.62+crack2*0.22,0.0,1.0)*(0.28+0.72*fmod)
# height for normal map
h=large*0.20+med*0.24+strata*0.20+fine*0.10+veryfine*0.03-cracks*0.26
h=gaussian_filter(h,0.7)
# albedo palette: comfortable medium slate blue-grey + weathered warm faces
c_dark=np.array([70,77,86],np.float32)
c_base=np.array([119,125,133],np.float32)
c_cool=np.array([149,157,167],np.float32)
c_warm=np.array([189,175,156],np.float32)
c_light=np.array([222,215,200],np.float32)
tone=np.clip(0.48+0.20*large+0.15*med+0.10*strata,0.0,1.0)
col=c_base[None,None,:]*(1-tone[...,None])+c_cool[None,None,:]*tone[...,None]
# warm weathered strata/patches (soft broad transitions)
warm=np.clip(sstep(strata*0.62+med*0.35+large*0.25,-0.25,1.15)*0.72+0.05,0.0,0.78)[...,None]
col=col*(1-warm*0.50)+c_warm[None,None,:]*(warm*0.50)
# pale sun-bleached faces
light=(sstep(med*0.45+large*0.35+fine*0.30,0.55,1.45)*(0.25+0.25*sstep(large,-0.3,1.2)))[...,None]
col=col*(1-light*0.34)+c_light[None,None,:]*(light*0.34)
# cool shadow stains
stain=np.clip(sstep(warp+med*0.35,-0.7,0.25),0.0,1.0)[...,None]
col=col*(1-stain*0.20)+c_cool[None,None,:]*(stain*0.20)
# fractures subtle & soft
dark=np.clip(cracks*1.05,0.0,1.0)[...,None]
col=col*(1-dark*0.34)+c_dark[None,None,:]*(dark*0.34)
# subtle painterly grain
col*=(1.0+0.035*fine[...,None]+0.02*veryfine[...,None])
save_rgb('rock_alb.png',col)
save_rgb('rock_nrm.png',normal_map(h,6.0))

# ================= SNOW =================
drift=spectral(2.5,21,1,10)
drift2=spectral(2.2,22,3,28,ax=1.45,ay=0.78)
ripple=np.sin(2*np.pi*(9.0*yy+1.8*drift)+0.35*np.sin(2*np.pi*2.0*xx+drift2))
hs=drift*0.66+drift2*0.24+ripple*0.09+spectral(2.0,23,8,70)*0.035
hs=gaussian_filter(hs,0.85)
s_hi=np.array([247,250,253],np.float32)
s_mid=np.array([227,236,246],np.float32)
s_sh=np.array([188,205,225],np.float32)
s_warm=np.array([255,251,243],np.float32)
t=np.clip(0.55+0.30*hs,0.0,1.0)
scol=s_sh[None,None,:]*(1-t[...,None])+s_mid[None,None,:]*t[...,None]
hi=sstep(hs,0.35,1.2)[...,None]
scol=scol*(1-hi*0.72)+s_hi[None,None,:]*(hi*0.72)
wcol=sstep(spectral(2.2,24,1,7),0.15,1.35)[...,None]*0.16
scol=scol*(1-wcol)+s_warm[None,None,:]*wcol
hol=(1-sstep(hs,-0.8,0.25))[...,None]
scol=scol*(1-hol*0.32)+s_sh[None,None,:]*(hol*0.32)
save_rgb('snow_alb.png',scol)
save_rgb('snow_nrm.png',normal_map(hs*0.85,6.0))

# ================= SCREE / TALUS =================
_,fe1,_,fr1=voronoi(34,31)
_,_,fe2,fr2=voronoi(76,32)
facets=np.clip((1.0-sstep(fe1,0.0,0.10))*0.35+(1.0-sstep(fe2,0.0,0.08))*0.18,0.0,1.0)
gravel=spectral(1.85,33,10,140)
hs2=(fr1*0.40+fr2*0.35)*0.55-facets*0.30+gaussian_filter(gravel,0.6)*0.34
sc_dark=np.array([82,82,82],np.float32)
sc_mid=np.array([139,135,128],np.float32)
sc_hi=np.array([198,191,177],np.float32)
sc_cool=np.array([122,130,140],np.float32)
tt=np.clip(0.35+0.36*fr1+0.22*fr2+0.12*gravel,0.0,1.0)
scol2=sc_dark[None,None,:]*(1-tt[...,None])+sc_mid[None,None,:]*tt[...,None]
hi2=sstep(tt,0.68,0.98)[...,None]
scol2=scol2*(1-hi2*0.42)+sc_hi[None,None,:]*(hi2*0.42)
cool=(spectral(2.2,34,1,9)[...,None]*0.35+0.5)
cool=np.clip(cool,0,1)*0.30
scol2=scol2*(1-cool)+sc_cool[None,None,:]*cool
dark2=np.clip(facets*0.9,0.0,1.0)[...,None]
scol2=scol2*(1-dark2*0.24)+sc_dark[None,None,:]*(dark2*0.24)
save_rgb('scree_alb.png',scol2)
save_rgb('scree_nrm.png',normal_map(hs2,8.0))
print('alpine layer textures saved: rock / snow / scree')
