#!/usr/bin/env python3
"""Reference-style (Overwatch / BlizzConline New York) smooth stylized PBR textures.
Mostly smooth painted colour fields with soft gradients, barely-there directional grain/seams and smooth satin/gloss
roughness. No wavy grain, no procedural patterns, no grunge/noise."""
import os, numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
OUT='assets/models/lakeside/tavern/components/textures'
os.makedirs(OUT,exist_ok=True)
S=512
yy,xx=np.mgrid[0:S,0:S]/S
def sfield(sigma,seed):
    r=np.random.default_rng(seed); a=gaussian_filter(r.random((S,S)),sigma,mode='wrap')
    a=(a-a.mean())/max(a.std(),1e-6); return np.clip(a*0.5,-1,1)
def colorize(v,c0,c1):
    c0=np.array(c0,float); c1=np.array(c1,float)
    return np.clip(c0[None,None,:]*(1-v[...,None])+c1[None,None,:]*v[...,None],0,1)
def save_set(name,alb,rough,height=None,nrm=0.0):
    Image.fromarray((np.clip(alb,0,1)*255).astype(np.uint8)).save(f'{OUT}/{name}_albedo.png')
    Image.fromarray((np.clip(rough,0,1)*255).astype(np.uint8)).save(f'{OUT}/{name}_rough.png')
    if height is None: height=np.zeros((S,S))
    dx=(np.roll(height,-1,1)-np.roll(height,1,1))*.5
    dy=(np.roll(height,-1,0)-np.roll(height,1,0))*.5
    nx=-dx*nrm*28.; ny=-dy*nrm*28.; nz=np.ones_like(nx); l=np.sqrt(nx*nx+ny*ny+nz*nz)
    ni=np.stack([(nx/l)*.5+.5,(ny/l)*.5+.5,(nz/l)*.5+.5],axis=-1)
    Image.fromarray((ni*255).astype(np.uint8)).save(f'{OUT}/{name}_normal.png')
    print('tex',name)

# ---------- OAK: smooth warm satin oak, ultra-subtle straight long grain ----------
grain=0.5+0.5*np.sin((xx*26+yy*1.4+0.06*np.sin(yy*2*np.pi))*2*np.pi)
val=np.clip(0.47+0.10*(yy-0.5)*0+0.07*np.sin((yy*1+0.25*np.sin(xx*2*np.pi))*2*np.pi)+0.045*(grain-0.5)+0.045*sfield(55,11),0,1)
alb=colorize(val,(0.47,0.29,0.155),(0.74,0.51,0.30))
rough=np.clip(0.37+0.025*sfield(50,12)+0.015*(grain-0.5),0,1)
save_set('oak',alb,rough,grain*0.18+0.08*sfield(25,13),0.12)

# ---------- WALNUT: smooth deep warm walnut, faint straight grain ----------
grain=0.5+0.5*np.sin((xx*22+yy*1.0+0.05*np.sin(yy*2*np.pi))*2*np.pi)
val=np.clip(0.46+0.07*np.sin((yy*1+0.2*np.sin(xx*2*np.pi))*2*np.pi+0.6)+0.04*(grain-0.5)+0.04*sfield(52,21),0,1)
alb=colorize(val,(0.185,0.105,0.065),(0.39,0.245,0.155))
rough=np.clip(0.38+0.025*sfield(48,22)+0.012*(grain-0.5),0,1)
save_set('walnut',alb,rough,grain*0.16,0.10)

# ---------- TEAL: smooth painted teal metal ----------
val=np.clip(0.46+0.08*np.sin((yy*0.8+xx*0.2)*2*np.pi)+0.03*sfield(55,31),0,1)
alb=colorize(val,(0.085,0.30,0.295),(0.17,0.45,0.43))
rough=np.clip(0.33+0.025*sfield(45,32),0,1)
save_set('teal',alb,rough,None,0.0)

# ---------- STEEL: smooth satin cool steel ----------
val=np.clip(0.50+0.09*np.sin((xx*0.8+yy*0.5)*np.pi)+0.03*sfield(60,41),0,1)
alb=colorize(val,(0.49,0.55,0.57),(0.76,0.81,0.82))
rough=np.clip(0.31+0.025*sfield(50,42),0,1)
save_set('steel',alb,rough,None,0.0)

# ---------- IRON: smooth matte dark blue-charcoal steel ----------
val=np.clip(0.5+0.06*sfield(58,51),0,1)
alb=colorize(val,(0.115,0.15,0.16),(0.19,0.235,0.245))
rough=np.full((S,S),0.50)+0.02*sfield(45,52)
save_set('iron',alb,rough,None,0.0)

# ---------- COPPER: smooth warm satin copper ----------
val=np.clip(0.50+0.11*np.sin((xx*0.7+yy*0.6)*np.pi)+0.045*sfield(55,61),0,1)
alb=colorize(val,(0.57,0.28,0.14),(0.86,0.51,0.29))
rough=np.clip(0.32+0.025*sfield(45,62),0,1)
save_set('copper',alb,rough,None,0.0)

# ---------- BRASS: smooth muted warm brass ----------
val=np.clip(0.52+0.09*np.sin((xx*0.5+yy*0.9)*np.pi)+0.03*sfield(55,71),0,1)
alb=colorize(val,(0.56,0.40,0.16),(0.85,0.67,0.32))
rough=np.clip(0.29+0.02*sfield(48,72),0,1)
save_set('brass',alb,rough,None,0.0)

# ---------- CONCRETE: smooth warm stone grey ----------
val=np.clip(0.5+0.09*sfield(58,81),0,1)
alb=colorize(val,(0.55,0.53,0.48),(0.78,0.75,0.69))
rough=np.full((S,S),0.80)+0.025*sfield(45,82)
save_set('concrete',alb,rough,None,0.0)

# ---------- LEATHER: smooth deep forest-green leather ----------
val=np.clip(0.50+0.09*sfield(52,91),0,1)
alb=colorize(val,(0.085,0.155,0.115),(0.19,0.31,0.235))
rough=np.clip(0.52+0.03*sfield(45,92),0,1)
save_set('leather',alb,rough,0.08*sfield(22,93),0.16)

# ---------- LEAF: smooth stylized green with subtle central vein & two-tone lobes ----------
vein=1-np.clip(np.abs(xx-0.5)/0.030,0,1)
grad=np.clip(0.30+yy*0.50,0,1)+0.14*(xx>0.5).astype(float)+0.04*sfield(55,101)
grad=np.clip(grad,0,1)
def leaf_set(name,c0,c1,mult=1.0):
    a=colorize(grad,c0,c1)*mult
    a=a*(1-0.22*vein[...,None])+np.array([0.62,0.78,0.44])[None,None,:]*(0.22*vein[...,None])
    save_set(name,np.clip(a,0,1),np.full((S,S),0.64)+0.03*sfield(45,102),vein,0.12)
leaf_set('leaf',(0.17,0.40,0.18),(0.40,0.63,0.27))
leaf_set('leaf_dark',(0.12,0.30,0.15),(0.29,0.49,0.22),1.0)
leaf_set('leaf_light',(0.22,0.48,0.22),(0.50,0.73,0.34),1.0)

# ---------- AMBER BEER ----------
val=np.clip(0.40+0.30*(yy-0.5)+0.10*np.sin((xx*0.8+yy*0.5)*np.pi)+0.03*sfield(55,111),0,1)
alb=colorize(val,(0.72,0.43,0.09),(0.97,0.77,0.28))
rough=np.full((S,S),0.11)
save_set('amber_beer',alb,rough,None,0.0)

# ---------- FOAM ----------
b=0.5+0.5*np.tanh(2.6*sfield(34,121))
val=np.clip(0.55+0.17*b,0,1)
alb=colorize(val,(0.88,0.83,0.72),(1.0,0.98,0.93))
rough=np.full((S,S),0.66)
save_set('foam',alb,rough,b,0.12)
print('smooth reference-style textures done')
