#!/usr/bin/env python3
"""Remove black premultiplied fringes from tree atlases.

The tree leaf/LOD PNGs were exported with semi-transparent edge pixels blended
against black and fully transparent pixels left pure black. Linear filtering and
mipmaps then pull black into the cutout edges, producing a dark outline around
foliage (especially at distance for the LOD atlases).

This tool keeps the alpha channel untouched, replaces RGB of every non-opaque
pixel (alpha < 230) with the RGB of the nearest opaque pixel (edge-color bleed /
decontamination), so bilinear/mip filtering always blends leaf/bark colors.
"""
import os, sys
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt

ROOT=os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..'))
FILES=['orchard_sprays.png','deciduous_lod_atlas.png','conifer_lod_atlas.png']

def process(path):
    a=np.asarray(Image.open(path).convert('RGBA')).copy()
    alpha=a[...,3]
    rgb=a[...,:3].astype(np.float32)
    opaque=alpha>=230
    if not opaque.any() or opaque.all():
        print('skip',path); return
    dist,idx=distance_transform_edt(~opaque,return_indices=True)
    ref=rgb[idx[0],idx[1]].astype(np.uint8)
    fill=alpha<230
    a[...,:3][fill]=ref[fill]
    Image.fromarray(a,'RGBA').save(path,optimize=True)
    rgb2=a[...,:3].astype(np.float32)
    trans=alpha<8; semi=(alpha>=8)&(alpha<230)
    print(os.path.basename(path),'filled_px',int(fill.sum()),
          'trans_rgb_mean',round(float(rgb2[trans].mean()),1) if trans.any() else 0,
          'semi_lum/opaque_lum',round(float((rgb2[semi].mean()+1)/(rgb2[opaque].mean()+1)),2) if semi.any() else 1)

for name in FILES:
    process(os.path.join(ROOT,'assets','textures','vegetation',name))
