#!/usr/bin/env python3
"""Derive data/map/grass_mask_soft.bin (4096x3072 uint8, 4 m cells) from data/map/t3d_control.bin.

Values 0..255 = soft grass-eligibility weight from Terrain3D base/overlay blend
(pasture 0 / tussock 1 / soil 5 / bush 6 eligible; rock 2 / snow 3 / shingle 4 / scree 7 not).
A light gaussian smooth turns layer-blend steps into natural gradients used by GrassField's
material-aligned edge falloff.
"""
import os
import numpy as np
from scipy.ndimage import gaussian_filter

ROOT=os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..'))
OUT=os.path.join(ROOT,'data','map')
COLS=4096; ROWS=3072
ctrl=np.fromfile(os.path.join(OUT,'t3d_control.bin'),dtype='<u4').reshape(ROWS,COLS)
base=((ctrl>>27)&31)
over=((ctrl>>22)&31)
blend=((ctrl>>14)&255).astype(np.float32)/255.0
elig=np.zeros(32,dtype=np.float32)
for i in (0,1,5,6): elig[i]=1.0
w=elig[base]*(1.0-blend)+elig[over]*blend
# light smooth (~1.6m sigma) so 4m cells read as soft terrain material weights
w=gaussian_filter(w.astype(np.float32),sigma=0.6,mode='nearest')
w8=np.clip(np.round(w*255.0),0,255).astype(np.uint8)
w8.tofile(os.path.join(OUT,'grass_mask_soft.bin'))
# validation vs legacy 8m mask (base layer only, threshold .5)
old=np.fromfile(os.path.join(OUT,'grass_mask.bin'),dtype=np.uint8).reshape(ROWS//2,COLS//2)
block=w.reshape(ROWS//2,2,COLS//2,2).mean(axis=(1,3))
pred=(block>=0.30)
print('grass_mask_soft saved',w8.shape,'file_mb',round(os.path.getsize(os.path.join(OUT,'grass_mask_soft.bin'))/1048576,2))
print('weight mean',round(float(w.mean()),3),'>=0.30 ratio',round(float((w>=0.30).mean()),3),'old eligible ratio',round(float((old>0).mean()),3),'agreement vs old',round(float((pred==(old>0)).mean()),3))
