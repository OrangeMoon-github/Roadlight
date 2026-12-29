#!/usr/bin/env python3
"""Bake Terrain3D inputs for the 16 x 10 km world:
- data/map/t3d_height.bin  float32 world heights, 4096 x 3072, 4 m spacing
  covering x[-8192,8192) z[-4096,8192) (region_size 1024, vertex_spacing 4)
- data/map/t3d_control.bin uint32 packed base/overlay texture ids + blend
Layers: 0 pasture 1 tussock 2 rock 3 snow 4 shingle 5 soil 6 bush 7 scree

Mountain pass (visual Terrain3D only; gameplay collision still uses the source
heightfield): adds multi-scale ridged/craggy relief to hills & alpine peaks,
masks it away from roads, towns, POIs, lakes and lowlands, and paints sharper
rock faces / snowfields / patches of snow on ledges with a jagged snowline.
"""
import json, os
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter, binary_dilation

HERE=os.path.dirname(os.path.abspath(__file__)); ROOT=os.path.abspath(os.path.join(HERE,'..','..'))
OUT=os.path.join(ROOT,'data','map')
META=json.load(open(os.path.join(OUT,'nz_south_world.json'),encoding='utf-8'))
GW=META['grid']['w']; GH=META['grid']['h']
MINX=META['world']['min_x']; MAXX=META['world']['max_x']
MINZ=META['world']['min_z']; MAXZ=META['world']['max_z']
WM=MAXX-MINX; HM=MAXZ-MINZ
SRC=np.frombuffer(open(os.path.join(OUT,'nz_south_height.bin'),'rb').read(),dtype='<f4').reshape(GH,GW).astype(np.float32)
BIOMES=np.array(Image.open(os.path.join(OUT,'nz_south_biomes.png')).convert('RGBA'),dtype=np.float32)/255.0
SHORE=np.array(Image.open(os.path.join(OUT,'nz_south_shore.png')).convert('RGBA'),dtype=np.float32)/255.0
BIOMES=gaussian_filter(BIOMES,sigma=(6.5,6.5,0.0))
BIOMES=np.clip(BIOMES,0,None); BIOMES/=np.maximum(BIOMES.sum(axis=-1,keepdims=True),1e-5)
_sy,_sx=np.gradient(SRC.astype(np.float64),HM/(GH-1),WM/(GW-1))
SLOPE_SRC=np.sqrt(_sx*_sx+_sy*_sy).astype(np.float32)
SLOPE_SRC=gaussian_filter(SLOPE_SRC,4.0)
WATER=np.array(Image.open(os.path.join(OUT,'nz_south_water.png')).convert('RGBA'))

SPACING=4.0
ORIGIN_X=-8192.0; ORIGIN_Z=-4096.0
COLS=4096; ROWS=3072
LAYER_NAMES=['pasture','tussock','rock','snow','shingle','soil','bush','scree']

def bilinear(arr,x,z):
    # arr is [GH,GW,(C)] over source grid mapped to world bounds
    fx=np.clip((x-MINX)/WM*(GW-1),0,GW-1.001); fz=np.clip((z-MINZ)/HM*(GH-1),0,GH-1.001)
    ix=fx.astype(np.int32); iz=fz.astype(np.int32); tx=(fx-ix).astype(np.float32); tz=(fz-iz).astype(np.float32)
    if arr.ndim==2:
        return (arr[iz,ix]*(1-tx)+arr[iz,ix+1]*tx)*(1-tz)+(arr[iz+1,ix]*(1-tx)+arr[iz+1,ix+1]*tx)*tz
    out=np.empty(x.shape+(arr.shape[-1],),dtype=np.float32)
    for c in range(arr.shape[-1]):
        a=arr[...,c]
        out[...,c]=(a[iz,ix]*(1-tx)+a[iz,ix+1]*tx)*(1-tz)+(a[iz+1,ix]*(1-tx)+a[iz+1,ix+1]*tx)*tz
    return out

def sstep(x,a,b):
    t=np.clip((x-a)/(b-a),0.0,1.0)
    return t*t*(3.0-2.0*t)

# ---------------- protection mask: roads, towns, POIs ----------------
# Road points are [x, y, z] in world space on the source grid (10 m cells).
prot=np.zeros((GH,GW),dtype=bool)
for r in META['roads']:
    pts=np.array(r['pts'],dtype=np.float32)
    ix=np.clip(np.round((pts[:,0]-MINX)/WM*(GW-1)).astype(np.int16),0,GW-1)
    iz=np.clip(np.round((pts[:,2]-MINZ)/HM*(GH-1)).astype(np.int16),0,GH-1)
    prot[iz,ix]=True
# dilate road pixels a little so the distance field starts outside the road shoulder
road_prot=np.zeros_like(prot); road_prot[prot]=True

def draw_disc(mask,cx,cz,radius_m):
    fx=(cx-MINX)/WM*(GW-1); fz=(cz-MINZ)/HM*(GH-1)
    rx=radius_m/WM*(GW-1); rz=radius_m/HM*(GH-1)
    x0=max(0,int(np.floor(fx-rx))); x1=min(GW,int(np.ceil(fx+rx))+1)
    z0=max(0,int(np.floor(fz-rz))); z1=min(GH,int(np.ceil(fz+rz))+1)
    if x1<=x0 or z1<=z0: return
    xs=(np.arange(x0,x1,dtype=np.float32)-fx)/(WM/(GW-1))
    zs=(np.arange(z0,z1,dtype=np.float32)-fz)/(HM/(GH-1))
    xx,zz=np.meshgrid(xs,zs)
    mask[z0:z1,x0:x1] |= (xx*xx+zz*zz)<=radius_m*radius_m

for t in META['towns']:
    draw_disc(road_prot,float(t['x']),float(t['z']),320.0)
for p in META['pois']:
    draw_disc(road_prot,float(p['x']),float(p['z']),105.0)
# small extra dilation for road shoulders (about 20 m)
road_prot=binary_dilation(road_prot,iterations=2)
DIST_M=(distance_transform_edt(~road_prot)*(WM/(GW-1))).astype(np.float32)

# sea distance for coastal shingle
sea_mask=WATER[...,0]>128
sea_dist=distance_transform_edt(~sea_mask)
sea_dist=gaussian_filter(sea_dist.astype(np.float32),1.5)*(WM/GW)

# ---------------- mountain relief noise (T3D 4 m grid) ----------------
SHAPE=(ROWS,COLS)
def gnoise(sigma,seed):
    rng=np.random.default_rng(seed)
    a=rng.standard_normal(SHAPE,dtype=np.float32)
    a=gaussian_filter(a,sigma=sigma,mode='wrap')
    a-=a.mean()
    sd=float(a.std())
    if sd>1e-6: a/=sd
    return a.astype(np.float32)

def ridge(n,sharp=2.0,scale=0.62):
    r=1.0-np.clip(np.abs(n)*scale,0.0,1.0)
    return (r**sharp).astype(np.float32)

# broad alpine massifs with a few sharp winding ridge crests + low-amplitude crag/rough detail
def norm(a):
    a-=a.mean(); a/=max(float(a.std()),1e-5); return a
nm=norm(0.62*gnoise((86,44),101)+0.38*gnoise((44,86),102))
rmacro=ridge(nm,1.65,0.62)
del nm
nmed=norm(0.60*gnoise((28,13),103)+0.40*gnoise((13,28),104))
rmed=ridge(nmed,1.75,0.64)
del nmed
crag=gnoise(8.0,105)
rough=gnoise(3.2,106)

# additional diagonal spur/buttress ridges so massifs branch naturally
n_spur=norm(0.55*gnoise((20,44),109)+0.45*gnoise((44,20),110))
r_spur=ridge(n_spur,1.85,0.68)
del n_spur
relief=rmacro*1.0+rmed*0.34+r_spur*0.36+crag*0.12+rough*0.032
crest=np.clip((rmacro-0.54)/0.46,0.0,1.0)**1.55
relief+=crest*0.15
relief-=relief.mean()
relief/=max(float(relief.std()),1e-5)
relief=np.clip(relief,-2.6,5.5).astype(np.float32)
del rmacro,rmed,r_spur,crag,rough,crest

# additional patch / snowline fields
n_snow=gnoise(24,201)      # irregular snowline / big snowfields
n_patch=gnoise(14.0,202)   # coherent rock/snow patch breakups
n_detail=gnoise(3.2,203)   # finer crag / snow texture breakup
n_regional=gnoise(70,204)  # very broad peak height variation
n_range_in=norm(0.60*gnoise((30,14),107)+0.40*gnoise((14,30),108))
r_range=ridge(n_range_in,1.38,0.58)
del n_range_in

# ---------------- new T3D height ----------------
h_out=np.memmap(os.path.join(OUT,'t3d_height.bin'),dtype='<f4',mode='w+',shape=(ROWS,COLS))
HNEW=np.empty((ROWS,COLS),dtype=np.float32)
xs=ORIGIN_X+(np.arange(COLS,dtype=np.float32))*SPACING
BLOCK=96
for z0 in range(0,ROWS,BLOCK):
    z1=min(ROWS,z0+BLOCK)
    zs=ORIGIN_Z+(np.arange(z0,z1,dtype=np.float32))*SPACING
    X,Z=np.meshgrid(xs,zs)
    h0=bilinear(SRC,X,Z).astype(np.float32)
    pd=bilinear(DIST_M,X,Z).astype(np.float32)
    protect=sstep(pd,14.0,120.0)
    sh=bilinear(SHORE,X,Z)
    wnear=np.maximum(SHORE.dtype.type(0.0),np.maximum(np.maximum(sh[...,0],sh[...,1]),np.maximum(sh[...,2],sh[...,3])))
    water_fac=1.0-sstep(wnear,0.34,0.43)
    safe=(protect*water_fac).astype(np.float32)
    # only hills & mountains; lowlands/foothills get subtle ruggedness, peaks get craggy relief
    hill=sstep(h0,70.0,430.0)
    alpine_boost=1.0+0.60*sstep(h0,360.0,720.0)
    reg=0.84+0.34*np.clip(0.5+0.5*n_regional[z0:z1],0.0,1.0)
    # extra massif lift on existing high peaks so summits become taller & spikier
    rel=relief[z0:z1]
    dh=safe*hill*alpine_boost*reg*(38.0*rel+5.5*np.clip(rel,0.0,4.0)**1.2)
    # --- distant alpine backdrop ranges around the southern/eastern/north-eastern map rim ---
    env_south=sstep(Z,5920.0,6640.0)*(1.0-sstep(Z,7250.0,7850.0))*sstep(X,900.0,2350.0)*(1.0-sstep(X,5550.0,7000.0))
    env_east=sstep(X,6000.0,7100.0)*(1.0-sstep(X,7700.0,8120.0))*sstep(Z,-2750.0,-1500.0)*(1.0-sstep(Z,2300.0,3350.0))
    env_north=sstep(-Z,1350.0,2500.0)*(1.0-sstep(-Z,3350.0,3950.0))*sstep(X,2000.0,3350.0)*(1.0-sstep(X,6150.0,7500.0))
    env_range=np.maximum(np.maximum(env_south,env_east),env_north)
    r_env=env_range*safe*(0.42+0.58*np.clip(0.5+0.5*n_regional[z0:z1],0.0,1.0))
    range_h=r_env*(255.0+108.0*np.clip(rel+0.45,0.0,4.2)**1.08+30.0*rel+5.5*np.clip(rel,0.0,4.0)**1.2)
    range_h+=r_env*(14.0*np.clip(n_patch[z0:z1],-2.0,2.0)+7.0*np.clip(n_detail[z0:z1],-2.0,2.0)+62.0*(r_range[z0:z1]-0.42))
    hn=h0+dh+range_h
    # natural sedimentary / fracture ledges: gently wavy rock benches with steeper risers
    # (snow settles on the flatter ledges, rock stays exposed on the risers)
    step=46.0
    warp_h=20.0*np.clip(n_patch[z0:z1],-1.5,1.5)+9.0*np.clip(n_detail[z0:z1],-1.5,1.5)
    q=(hn+warp_h)/step
    f=q-np.floor(q)
    fs=np.clip((f-0.36)/0.52,0.0,1.0)
    fs=fs*fs*(3.0-2.0*fs)
    ht=(np.floor(q)+fs)*step-warp_h
    tmask=np.clip(0.20*hill+0.32*env_range,0.0,0.38)*safe*sstep(hn,210.0,410.0)
    hn=hn*(1.0-tmask)+ht*tmask
    # keep lake beds / protected lowlands stable even if masks missed a spot
    hn=np.where((h0<40.0)&(env_range<0.01),h0,hn)
    HNEW[z0:z1]=hn
    h_out[z0:z1]=hn
h_out.flush()

# slope of the new visual terrain (for rock/snow placement)
dz=np.empty_like(HNEW); dx=np.empty_like(HNEW)
dz[1:-1,:]=(HNEW[2:,:]-HNEW[:-2,:])/(2.0*SPACING); dz[0,:]=dz[1,:]; dz[-1,:]=dz[-2,:]
dx[:,1:-1]=(HNEW[:,2:]-HNEW[:,:-2])/(2.0*SPACING); dx[:,0]=dx[:,1]; dx[:,-1]=dx[:,-2]
SLOPE_NEW=np.sqrt(dx*dx+dz*dz).astype(np.float32)
SLOPE_NEW=gaussian_filter(SLOPE_NEW,sigma=0.75,mode='nearest')
del dz,dx

# ---------------- control map (rock / snow / scree / lowland layers) ----------------
c_out=np.memmap(os.path.join(OUT,'t3d_control.bin'),dtype='<u4',mode='w+',shape=(ROWS,COLS))
counts=np.zeros(8,dtype=np.int64)
for z0 in range(0,ROWS,BLOCK):
    z1=min(ROWS,z0+BLOCK)
    zs=ORIGIN_Z+(np.arange(z0,z1,dtype=np.float32))*SPACING
    X,Z=np.meshgrid(xs,zs)
    h=HNEW[z0:z1]
    sl=SLOPE_NEW[z0:z1]
    bm=bilinear(BIOMES,X,Z)
    sh=bilinear(SHORE,X,Z)
    sd=bilinear(sea_dist,X,Z)
    # organic bush patches (west rainforest + scattered native bush patches)
    n1=(np.sin(X*0.0017+2.1*Z*0.0009)+np.sin(Z*0.0021-X*0.0013+1.7))*0.25+0.5
    n2=(np.sin(X*0.0043+1.7)+np.sin(Z*0.0051-0.6))*0.25+0.5
    west=np.clip((-500.0-(X+(n1-0.5)*1500.0))/2600.0,0.0,1.0)
    west=west*west*(3-2*west)
    patches=np.clip((n2*0.6+n1*0.4-0.62)/0.22,0.0,1.0)*np.clip((260.0-h)/150.0,0.0,1.0)
    bush_frac=np.clip(west*0.45+patches*0.22,0.0,0.62)
    # lowland source weights
    w_pasture=bm[...,0]*(1.0-bush_frac)
    w_bush=bm[...,0]*bush_frac
    w_tussock=bm[...,1]*(1.0-bush_frac*0.35)
    rock_ok=np.clip((h-110.0)/190.0,0.0,1.0)*0.25+np.clip((sl-0.34)/0.52,0.0,1.0)*0.65
    rock_ok=np.clip(rock_ok,0.0,1.0)
    w_rk=bm[...,2]*rock_ok
    w_rock=w_rk*0.58
    w_scree=w_rk*0.42
    snow_ok=np.clip((h-280.0)/220.0,0.0,1.0)
    w_snow=bm[...,3]*snow_ok*0.6
    w_shingle=np.zeros_like(h)
    # lake shore bands (SDF channels R waka G glacier B mist -> 0.5 is shoreline)
    for ch,scale in ((0,1.0),(1,1.0),(2,0.9)):
        v=sh[...,ch]
        # natural pebble/sand beach ring (about 20-30 m wide) + shallow lakebed shelf
        band=np.clip((v-0.43)/0.05,0.0,1.0)*(1.0-np.clip((v-0.57)/0.05,0.0,1.0))
        w_shingle=np.maximum(w_shingle,band*scale*2.7)
    # river gravel bars (channel A)
    v=sh[...,3]
    rb=np.clip((v-0.30)/0.11,0.0,1.0)*(1.0-np.clip((v-0.54)/0.09,0.0,1.0))
    w_shingle=np.maximum(w_shingle,rb*0.95)
    # sea coast shingle band
    coast=np.clip(1.0-(sd-4.0)/34.0,0.0,1.0)*np.clip((h-(float(META['water']['sea_level'])-0.6))/1.2,0.0,1.0)
    w_shingle=np.maximum(w_shingle,coast*0.9)
    w_soil=0.16*np.clip(bm[...,2]+bm[...,3],0.0,1.0)*(0.6+0.8*n1)+0.22*w_shingle
    # tarn ring (kept separately so raised alpine ranges do not inherit gravel)
    tarn=META['water']['tarn']
    tr=np.hypot(X-float(tarn['x']),Z-float(tarn['z']))
    tband=np.clip((float(tarn.get('radius',112.0))*1.55-tr)/(float(tarn.get('radius',112.0))*0.55),0.0,1.0)
    w_tarn=np.clip(tband*0.75,0.0,1.0)

    # ---------------- alpine rock / snow / scree ----------------
    # same backdrop range envelopes as height pass -> give the far ranges fuller snow caps
    env_south=sstep(Z,5920.0,6640.0)*(1.0-sstep(Z,7250.0,7850.0))*sstep(X,900.0,2350.0)*(1.0-sstep(X,5550.0,7000.0))
    env_east=sstep(X,6000.0,7100.0)*(1.0-sstep(X,7700.0,8120.0))*sstep(Z,-2750.0,-1500.0)*(1.0-sstep(Z,2300.0,3350.0))
    env_north=sstep(-Z,1350.0,2500.0)*(1.0-sstep(-Z,3350.0,3950.0))*sstep(X,2000.0,3350.0)*(1.0-sstep(X,6150.0,7500.0))
    r_env_ctl=np.maximum(np.maximum(env_south,env_east),env_north)
    sn_p=np.clip(n_snow[z0:z1],-2.2,2.2)
    pt_p=np.clip(n_patch[z0:z1],-2.2,2.2)
    sn_line=np.clip(0.5+0.34*sn_p+0.07*pt_p,0.0,1.0)
    snowline=170.0+138.0*sn_line
    snow_alt=sstep(h,snowline-28.0,snowline+78.0)
    snow_alt=np.maximum(snow_alt,sstep(h,390.0,545.0))
    snow_alt=np.maximum(snow_alt,r_env_ctl*sstep(h,280.0,400.0))
    steep=sstep(sl,0.60,1.30)
    cliff=sstep(sl,1.08,2.25)
    snow_slope=1.0-sstep(sl,1.55,2.80)
    outn=np.clip(0.50+0.30*pt_p+0.18*sn_p,0.0,1.0)
    snow_patch=np.clip(0.55+0.22*pt_p+0.16*sn_p,0.0,1.0)
    # broad coherent snowfields; rock ridges / cliffs cut through with coherent patches
    w_snow_a=snow_alt*(0.48+0.52*snow_slope)*(0.82+0.18*snow_patch)*(1.0-0.16*cliff)*sstep(h,125.0,230.0)*2.25
    cap=r_env_ctl*sstep(h,215.0,355.0)*(1.0-0.32*cliff)*(0.72+0.28*snow_patch)
    w_snow_a=np.maximum(w_snow_a,cap*3.0)
    rock_alt=sstep(h,125.0,300.0)
    rock_slope=sstep(sl,0.26,0.78)
    w_rock_f=rock_alt*rock_slope*1.30 \
        +sstep(h,75.0,215.0)*sstep(sl,0.30,0.78)*0.78 \
        +np.clip((outn-0.56)*3.2,0.0,1.0)*sstep(h,85.0,230.0)*0.55 \
        +cliff*0.48
    w_rock_f=np.maximum(w_rock_f,w_snow_a*(0.28*steep+0.26*cliff+0.16*np.clip((pt_p-0.15)*1.6,0.0,1.0))*(1.0-0.55*r_env_ctl))
    w_rock_a=w_rock_f*(0.30+0.70*steep)*(0.85+0.25*outn)
    w_scree_a=w_rock_f*(0.92-0.58*steep)*0.85*(1.0-0.48*w_snow_a)
    w_rock=np.maximum(w_rock,w_rock_a)
    w_scree=np.maximum(w_scree,w_scree_a)
    w_snow=np.maximum(w_snow,w_snow_a)
    # far backdrop ranges: thick snow caps with rock ridges/cliffs poking through
    rsnow=r_env_ctl*sstep(h,150.0,268.0)
    if np.any(rsnow>0.01):
        w_snow += rsnow*2.35*(0.72+0.28*snow_patch)*(1.0-0.38*cliff)
        w_rock *= (1.0-0.26*rsnow)
        w_scree *= (1.0-0.46*rsnow)
        w_tussock *= (1.0-0.36*rsnow)
    # ------- layered foothill transition: tea grass -> golden tussock -> talus scree -> rock -------
    # smooth, overlapping ramps so flatland grass melts into the mountain foot (no hard green/grey seam)
    foot_h=sstep(h,26.0,165.0)
    mid_rock=sstep(h,92.0,265.0)*sstep(sl,0.32,0.92)
    cliff_rock=sstep(sl,0.76,1.55)*sstep(h,68.0,195.0)
    rock_steep=np.clip(mid_rock*0.96+cliff_rock*0.70,0.0,1.30)
    w_rock=np.maximum(w_rock,rock_steep*1.08)
    # talus / scree apron fanning out around the base of rock walls and leaving a soft gravel skirt
    apron=sstep(h,38.0,135.0)*sstep(sl,0.20,0.62)*(1.0-sstep(sl,1.05,1.75))
    w_scree=np.maximum(w_scree,apron*0.90+rock_steep*0.24*sstep(sl,0.55,1.15))
    # golden/tea tussock belt at the foot, strongest on gentle lower slopes, fading into pasture & rock
    base_tuss=sstep(h,20.0,118.0)*sstep(sl,0.04,0.28)*1.38*(1.0-0.18*r_env_ctl)*(1.0-0.60*sstep(sl,0.38,0.70))
    base_tuss=np.clip(base_tuss,0.0,1.15)
    w_tussock += bm[...,0]*base_tuss*0.85 + 0.34*base_tuss
    w_pasture *= (1.0-0.72*base_tuss)
    w_scree += 0.26*base_tuss*(1.0-0.65*sstep(sl,0.50,0.88))
    # vegetation is gently suppressed uphill & on rock, not cut on a hard height line
    green=sstep(h,105.0,270.0)
    green=np.maximum(green,np.clip(rock_steep*0.86,0.0,0.92))
    veg_cut=1.0-0.95*green
    w_pasture*=veg_cut
    w_bush*=(1.0-0.94*green)
    w_tussock*=np.clip(1.0-0.62*sstep(h,130.0,310.0)-0.52*sstep(sl,0.42,0.82)*sstep(h,68.0,170.0),0.0,1.0)
    w_soil*=(1.0-0.90*green)*(1.0-sstep(h,55.0,125.0))*(1.0-sstep(sl,0.35,0.72))
    w_shingle*=(1.0-sstep(h,55.0,120.0))*(1.0-sstep(sl,0.35,0.72))
    w_shingle=np.maximum(w_shingle,w_tarn*sstep(h,180.0,250.0))

    nf=(np.sin(X*0.011+np.sin(Z*0.007)*2.3)*np.sin(Z*0.009-X*0.004+1.1)*0.5+0.5)
    nf2=(np.sin(X*0.027+1.9*Z*0.017)*np.sin(Z*0.023-X*0.011+0.4)*0.5+0.5)
    W=np.stack([w_pasture,w_tussock,w_rock,w_snow,w_shingle,w_soil,w_bush,w_scree],axis=-1)
    W*= (0.82+0.26*nf+0.09*nf2+0.06*np.clip(n_patch[z0:z1],-2.0,2.0))[...,None]
    W=np.clip(W,0,None)
    order=np.argsort(-W,axis=-1)
    base=order[...,0].astype(np.uint32); over=order[...,1].astype(np.uint32)
    b0=np.take_along_axis(W,base[...,None].astype(np.int64),axis=-1)[...,0]
    b1=np.take_along_axis(W,over[...,None].astype(np.int64),axis=-1)[...,0]
    blend=np.clip(b1/np.maximum(b0+b1,1e-5)*255.0,0,255).astype(np.uint32)
    ctrl=(base<<27)|(over<<22)|(blend<<14)
    c_out[z0:z1,:]=ctrl
    for i in range(8): counts[i]+=int(np.sum(base==i))
c_out.flush()
# compact 8 m grass-eligibility mask for the streaming 3D field grass:
# 1 where the terrain material is tea pasture / tussock / soil / bushy lowland, 0 on rock, snow, shingle & scree.
ctrl_all=np.array(c_out)
base_all=((ctrl_all>>27)&31).astype(np.uint8)
elig=np.isin(base_all,[0,1,5,6]).astype(np.uint8)
gm=elig.reshape(ROWS//2,2,COLS//2,2).mean(axis=(1,3))
gmask=(gm>=0.5).astype(np.uint8)
gmask.tofile(os.path.join(OUT,'grass_mask.bin'))
print('grass_mask saved',gmask.shape,'eligible ratio',round(float(gmask.mean()),3))
# 4 m soft grass-eligibility weight (0..255): base/overlay Terrain3D blend, lightly smoothed
over_all=((ctrl_all>>22)&31).astype(np.uint8)
blend_all=((ctrl_all>>14)&255).astype(np.float32)/255.0
elig_tab=np.zeros(32,dtype=np.float32)
for _i in (0,1,5,6): elig_tab[_i]=1.0
w_soft=elig_tab[base_all]*(1.0-blend_all)+elig_tab[over_all]*blend_all
w_soft=gaussian_filter(w_soft.astype(np.float32),sigma=0.6,mode='nearest')
np.clip(np.round(w_soft*255.0),0,255).astype(np.uint8).tofile(os.path.join(OUT,'grass_mask_soft.bin'))
print('grass_mask_soft saved (4m)',ROWS,COLS)
# ---- mountain volumetric fog mask (512x384 RGBA8, 32 m cells) ----
# R = visual terrain height / 1400 m, G = alpine influence mask (reaches mountain feet), B = high rocky veil factor
rocky=np.isin(base_all,[2,3,7]).astype(np.float32)
alpine_f=sstep(HNEW,30.0,125.0)*(0.36+0.64*np.clip(SLOPE_NEW/1.0,0.0,1.0))
alpine_f=np.maximum(alpine_f,rocky*sstep(HNEW,28.0,135.0)*0.85)
alpine_f=np.clip(gaussian_filter(alpine_f,sigma=3.0,mode='nearest'),0.0,1.0)
high_f=sstep(HNEW,175.0,460.0)
def _ds8(a):
    return a.reshape(ROWS//8,8,COLS//8,8).mean(axis=(1,3)).astype(np.float32)
h8=np.clip(_ds8(np.clip(HNEW,0.0,1400.0))/1400.0,0.0,1.0)
a8=np.clip(_ds8(alpine_f),0.0,1.0)
p8=np.clip(_ds8(high_f),0.0,1.0)
fog_rgba=np.zeros((ROWS//8,COLS//8,4),np.uint8)
fog_rgba[...,0]=np.clip(h8*255.0,0,255).astype(np.uint8)
fog_rgba[...,1]=np.clip(a8*255.0,0,255).astype(np.uint8)
fog_rgba[...,2]=np.clip(p8*255.0,0,255).astype(np.uint8)
fog_rgba[...,3]=255
fog_rgba.tofile(os.path.join(OUT,'mountain_fog_mask.bin'))
print('mountain_fog_mask saved',fog_rgba.shape)
print('t3d height/control saved',ROWS,COLS,'spacing',SPACING,'origin',ORIGIN_X,ORIGIN_Z)
print('base layer counts:',{LAYER_NAMES[i]:int(counts[i]) for i in range(8)})
ctrl=np.array(c_out[::4,::4])
base=(ctrl>>27)&31
palette=np.array([[88,132,62],[176,150,84],[92,98,106],[235,240,244],[176,172,160],[112,92,70],[52,86,52],[112,104,94]],dtype=np.uint8)
prev=palette[np.clip(base,0,7)]
Image.fromarray(prev,'RGB').save(os.path.join(ROOT,'docs','design','t3d_control_preview.png'))
