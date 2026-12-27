#!/usr/bin/env python3
"""Flatten large-scale light/dark mottling in hand-painted ground textures while keeping fine
grass/aggregate detail and alpha data. Produces clean, even painted surfaces (no dirty patches).
Usage: python3 tools/clean_ground_mottling.py   (then run tools/gen_ground_pbr.py)"""
import os, numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
ROOT=os.path.abspath(os.path.join(os.path.dirname(__file__),'..'))
G=os.path.join(ROOT,'assets','textures','ground')
T=os.path.join(ROOT,'assets','terrain','layers')

def clean(path, k_low, k_mid, k_fine, chroma_k, sig_low=42.0, sig_mid=7.0, preserve_alpha=True):
    im=Image.open(path); mode=im.mode
    arr=np.asarray(im.convert('RGBA'),dtype=np.float32)
    rgb=arr[...,:3].copy(); alpha=arr[...,3].copy()
    L=rgb@np.array([0.2126,0.7152,0.0722],dtype=np.float32)
    mean=float(L.mean())
    low=gaussian_filter(L, sig_low, mode='wrap'); mid=gaussian_filter(L, sig_mid, mode='wrap')
    Ln=mean + k_low*(low-mean) + k_mid*(mid-low) + k_fine*(L-mid)
    C=rgb-L[...,None]
    Clow=gaussian_filter(C, sigma=(sig_low,sig_low,0), mode='wrap')
    Cmean=Clow.mean((0,1),keepdims=True)
    Cn=C - (1.0-chroma_k)*(Clow-Cmean)
    out=Ln[...,None]+Cn
    out=np.clip(out,0,255)
    res=np.dstack([out,alpha]).astype(np.uint8)
    Image.fromarray(res,'RGBA').save(path)
    L2=res[...,:3].astype(np.float32)@np.array([0.2126,0.7152,0.0722],dtype=np.float32)
    print(os.path.basename(path),'L std',round(float(L.std()),1),'->',round(float(L2.std()),1),'p5/p95',np.percentile(L2,[5,95]).round(1))

def main():
    # roads / paved / earth: remove cloudy blotches, keep fine aggregate & soft brushwork
    clean(os.path.join(G,'asphalt_handpainted_albedo.png'), 0.22, 0.30, 0.62, 0.38)
    clean(os.path.join(G,'painted_gravel_albedo.png'), 0.20, 0.34, 0.62, 0.42)
    clean(os.path.join(G,'painted_dirt_albedo.png'), 0.26, 0.38, 0.68, 0.42)
    # painted meadow ground: uniform base, reduced tuft contrast
    clean(os.path.join(G,'grass_handpainted_albedo.png'), 0.18, 0.30, 0.62, 0.42)
    # terrain grass layers: flatten low/mid luminance only; keep alpha intact
    clean(os.path.join(T,'pasture_alb.png'), 0.30, 0.42, 0.82, 0.36, sig_low=30.0, sig_mid=5.0)
    clean(os.path.join(T,'tussock_alb.png'), 0.30, 0.42, 0.82, 0.36, sig_low=30.0, sig_mid=5.0)
if __name__=='__main__': main()
