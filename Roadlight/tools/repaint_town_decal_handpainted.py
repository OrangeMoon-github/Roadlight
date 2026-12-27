#!/usr/bin/env python3
"""Repaint the town ground decal (RGBA overlay projected on terrain) built dirt/gravel/path/apron areas
into clean hand-painted gouache tones so leftover baked paths match the new painted plaza/roads.
Lakeside only by default; keeps the decal alpha mask intact."""
import os, numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
ROOT='data/map'
def col(h): return np.array([int(h[i:i+2],16) for i in (0,2,4)],dtype=np.float32)
def repaint(tid):
    path=os.path.join(ROOT,'town_%s_ground.png'%tid)
    im=np.asarray(Image.open(path).convert('RGBA'),dtype=np.float32)
    rgb=im[...,:3]/255.0; alpha=im[...,3]
    H,W=alpha.shape
    lum=rgb@np.array([0.299,0.587,0.114],dtype=np.float32)
    R,G,B=rgb[...,0],rgb[...,1],rgb[...,2]
    # baked earthen surfaces: dirt paths, gravel, aprons, camp pads, building/plaza backing
    earthy=(alpha>8)&(lum>0.28)&(lum<0.79)&(R>G-0.025)&((R-B)>0.045)&(G>B-0.035)
    # soften mask & source luminance so high-frequency photo grain disappears
    m=gaussian_filter(earthy.astype(np.float32),0.8,mode='nearest')
    Ls=gaussian_filter(lum,1.4,mode='nearest')
    rng=np.random.default_rng(7701)
    n1=gaussian_filter(rng.standard_normal((H,W)).astype(np.float32),22,mode='wrap')
    n2=gaussian_filter(rng.standard_normal((H,W)).astype(np.float32),5,mode='wrap')
    n1=(n1-n1.mean())/max(n1.std(),1e-5); n2=(n2-n2.mean())/max(n2.std(),1e-5)
    # normalize luminance to the earthen range, add soft painterly variation
    vals=Ls[earthy]; lo=np.percentile(vals,5) if vals.size else 0.4; hi=np.percentile(vals,95) if vals.size else 0.75
    t=np.clip((Ls-lo)/max(1e-4,hi-lo),0,1)
    t=np.clip(t*0.80+0.20*(n1*0.5+0.5)+0.05*n2,0,1)
    stops=[(0.0,col('8c7658')),(0.28,col('a28967')),(0.55,col('b69c78')),(0.80,col('c9b08a')),(1.0,col('dac49f'))]
    out=np.zeros((H,W,3),dtype=np.float32)
    for i in range(len(stops)-1):
        p0,c0=stops[i]; p1,c1=stops[i+1]
        mm=(t>=p0)&(t<=p1); f=np.clip((t-p0)/max(1e-5,p1-p0),0,1)
        out[mm]=c0[None,:]*(1-f[mm,None])+c1[None,:]*f[mm,None]
    # quantize softly for flat hand-painted clusters
    qim=Image.fromarray(np.clip(out,0,255).astype(np.uint8),'RGB').quantize(colors=6,method=Image.Quantize.MEDIANCUT,dither=Image.Dither.NONE).convert('RGB')
    qa=np.asarray(qim,dtype=np.float32)
    out=out*0.52+qa*0.48
    out+=(n2*2.2)[...,None]
    blend=np.clip(m*1.35,0,1)[...,None]
    new_rgb=rgb*255.0*(1-blend)+out*blend
    res=np.dstack([np.clip(new_rgb,0,255),alpha]).astype(np.uint8)
    Image.fromarray(res,'RGBA').save(path)
    print('repainted',tid,'pixels',int(earthy.sum()))
if __name__=='__main__':
    repaint('lakeside')
