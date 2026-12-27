#!/usr/bin/env python3
"""Generate clean stylized brick maps for the Lakeside Tavern stone walls.
Same 4×8 running-bond grid as the original texture. Bricks are clean pastel blocks with softly beveled edges
and a fine stone grain (no blotchy patterns, chips or holes); mortar joints are recessed and only slightly
deeper in tone. Outputs albedo / normal / height / roughness / AO at 1024² tileable."""
import os, numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter
OUT='assets/models/lakeside/tavern/textures'
os.makedirs(OUT,exist_ok=True)
S=1024
yy,xx=np.mgrid[0:S,0:S]/S

def noise(sigma,seed):
    r=np.random.default_rng(seed)
    a=gaussian_filter(r.standard_normal((S,S)),sigma*S,mode='wrap')
    a=(a-a.mean())/max(a.std(),1e-6)
    return np.clip(a*0.5+0.5,0,1)
def h2(a,b,seed=0):
    v=np.sin(a*127.1+b*311.7+seed*74.7)*43758.5453
    return v-np.floor(v)

# ---- running-bond brick grid (identical layout to original stone texture) ----
ROWS=8; COLS=4
row=np.floor(yy*ROWS).astype(int)
lv=yy*ROWS-row
coff=xx*COLS+(row%2)*0.5
col=np.floor(coff).astype(int)%COLS
lu=coff-np.floor(coff)
du=np.minimum(lu,1.0-lu); dv=np.minimum(lv,1.0-lv)
hu=3.0/256.0; hv=3.0/128.0
dx=(du-hu)*256.0
dy=(dv-hv)*128.0
inside=(dx>0)&(dy>0)

# soft, clean chamfer with barely-there hand-made waviness
n_edge=noise(0.014,11)
n_grain=noise(0.0035,12)      # fine stone grain (the only surface texture)
n_soft=noise(0.055,13)        # very gentle broad tone variation, no visible pattern
bev_u=15.0; bev_v=13.0
e_u=dx/bev_u+(n_edge-0.5)*0.22
e_v=dy/bev_v+(n_edge-0.5)*0.18
e=np.minimum(e_u,e_v)
edge=np.clip(e,0.0,1.0)
bevel=edge*edge*(3.0-2.0*edge)   # smooth rounded chamfer

# per-brick random
br_col=h2(col,row,1.0); br_h=h2(col,row,2.0); br_tint=h2(col,row,3.0)
# pastel slate-blue / lavender / warm-grey palette from the original tavern bricks
PALETTE=np.array([
 (170,169,188),(181,173,196),(163,165,186),(185,176,188),
 (158,167,186),(179,171,186),(168,176,192),(188,178,198),
 (161,161,180),(175,167,190),(183,173,190),(166,170,182),
],dtype=float)
idx=(np.floor(br_col*len(PALETTE)).astype(int))%len(PALETTE)
base=PALETTE[idx]*(0.97+0.06*br_h[...,None])+(br_tint[...,None]-0.5)*np.array([5,2,-4])[None,None,:]

# ---- height: clean bevel + recessed mortar + fine grain only ----
h_brick=0.88+0.06*br_h+0.018*(n_soft-0.5)+0.014*(n_grain-0.5)
h_mortar=0.085+0.025*(n_grain-0.5)
height=np.where(inside, h_mortar*(1-bevel)+h_brick*bevel, h_mortar)
# soft narrow groove right at the joint center
joint=np.clip(1.0-np.minimum(np.maximum(dx,-7)/7.0,np.maximum(dy,-7)/7.0),0,1)
height=np.where(inside, height, height-0.02*joint)
height=np.clip(height,0,1)

def grad(h):
    return (np.roll(h,-1,1)-np.roll(h,1,1))*0.5,(np.roll(h,-1,0)-np.roll(h,1,0))*0.5
dhx,dhy=grad(height)
strength=9.0
nx=-dhx*strength; ny=-dhy*strength; nz=np.ones_like(nx)
ln=np.sqrt(nx*nx+ny*ny+nz*nz)
normal=np.stack([nx/ln*0.5+0.5,ny/ln*0.5+0.5,nz/ln*0.5+0.5],axis=-1)

# ---- AO: only joint depth & chamfer base; no blotches ----
ao_brick=0.90+0.10*bevel
ao_mortar=0.58+0.10*joint
ao=np.where(inside, ao_mortar*(1-bevel)+ao_brick*bevel, ao_mortar)
ao=np.clip(gaussian_filter(ao,1.5,mode='wrap'),0.0,1.0)

# ---- albedo: clean flat brick colours + fine grain; soft mortar ----
col_brick=base.copy()
# fine stone grain only (subtle, uniform, no pattern)
grain=(n_grain-0.5)*13.0+(n_soft-0.5)*5.0
col_brick=col_brick+grain[...,None]
# delicate rounded-edge light on the chamfer, no painted lines
hl=np.clip(1.0-np.abs(edge-0.34)/0.30,0,1)*0.5
col_brick=col_brick+np.array([12,11,14])[None,None,:]*(hl*(0.5+0.5*n_grain))[...,None]
col_brick*= (1.0-0.06*np.clip(1.0-edge*4.0,0,1))[...,None]
# mortar: soft warm slate, only slightly deeper than brick, fine grit
col_mortar=np.array([126,124,140])[None,None,:]+((n_grain-0.5)*17.0+(n_soft-0.5)*5.0)[...,None]
col_mortar=col_mortar*(1.0-0.08*joint[...,None])+np.array([104,103,118])[None,None,:]*(0.08*joint[...,None])
albedo=np.where(inside[...,None], col_mortar*(1-bevel[...,None])+col_brick*bevel[...,None], col_mortar)
# very light baked crevice tone so the joints stay readable but not dark/black
albedo=albedo*(0.93+0.07*ao[...,None])
albedo=np.clip(albedo,0,255)

# ---- roughness: matte stone, fine grain variation ----
rough_brick=0.84+0.05*n_grain+0.02*(n_soft-0.5)+0.05*(1-bevel)
rough_mortar=0.95+0.025*n_grain
rough=np.where(inside, rough_mortar*(1-bevel)+rough_brick*bevel, rough_mortar)
rough=np.clip(rough,0,1)

def save(name,arr,mode='RGB'):
    if arr.dtype==np.uint8:a=arr
    elif 'albedo' in name:a=np.clip(arr,0,255).astype(np.uint8)
    else:a=(np.clip(arr,0,1)*255.0).astype(np.uint8)
    Image.fromarray(a,mode).save(os.path.join(OUT,name+'.png'))
save('brick_albedo',albedo)
save('brick_normal',normal)
save('brick_height',np.repeat((height*255).astype(np.uint8)[...,None],3,axis=2))
save('brick_rough',np.repeat((rough*255).astype(np.uint8)[...,None],3,axis=2))
save('brick_ao',np.repeat((ao*255).astype(np.uint8)[...,None],3,axis=2))

sheet=Image.new('RGB',(5*320,360),(24,30,34)); d=ImageDraw.Draw(sheet)
for i,(f,t) in enumerate([('brick_albedo','ALBEDO'),('brick_height','HEIGHT'),('brick_normal','NORMAL'),('brick_rough','ROUGHNESS'),('brick_ao','AO')]):
    im=Image.open(os.path.join(OUT,f+'.png')).convert('RGB').resize((300,300),Image.LANCZOS)
    sheet.paste(im,(10+i*320,10)); d.text((14+i*320,318),t,fill=(235,228,212))
sheet.save('docs/previews/glass/tavern_brick_maps.png')
print('brick maps regenerated; albedo mean',albedo.reshape(-1,3).mean(axis=0),'height range',height.min(),height.max(),'rough mean',rough.mean())
