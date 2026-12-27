#!/usr/bin/env python3
"""Generate 33^3 RGBA8 color grading LUTs for Godot Environment.adjustment_color_correction.
LUT mapping: input sRGB grid -> graded sRGB output, slices along blue (z), pixels (x=R, y=G).
Layered grading: separate colour treatment for shadow / midtone / highlight luminance bands:
 - shadows: matte lifted cool teal-blue
 - midtones: gentle warm golden balance + slight saturation lift (tea grass / warm hills)
 - highlights: warm ivory rolloff, controlled desaturation for clean snow & clouds
 - soft S curve & black lift for painterly airy look.
Run: python3 tools/gen_color_lut.py"""
import os, numpy as np
from PIL import Image
ROOT=os.path.abspath(os.path.join(os.path.dirname(__file__),'..'))
OUT=os.path.join(ROOT,'data','map')
N=33

def sstep(x,a,b):
    t=np.clip((x-a)/(b-a),0.0,1.0)
    return t*t*(3.0-2.0*t)

def grade(rgb, strength=1.0, mode="layered"):
    """rgb: float array (...,3) in sRGB 0..1 -> graded sRGB."""
    c=rgb.copy()
    Y=c[...,0]*0.2126+c[...,1]*0.7152+c[...,2]*0.0722
    # smooth luminance bands (overlapping colour layers)
    wS=1.0-sstep(Y,0.06,0.46)
    wH=sstep(Y,0.56,0.92)
    wM=sstep(Y,0.10,0.36)*(1.0-sstep(Y,0.58,0.88))
    # painterly soft S-curve + airy black lift
    s=c*c*(3.0-2.0*c)
    c=c*(1.0-0.16)+s*0.16
    # per-layer saturation (keep chroma balanced across layers)
    if mode=="golden":
        sat=1.0+0.085*wM-0.040*wH-0.035*wS
    elif mode=="cinematic":
        sat=1.0+0.045*wM-0.070*wH-0.020*wS
    else:
        sat=1.0+0.060*wM-0.045*wH-0.035*wS
    Y=c[...,0]*0.2126+c[...,1]*0.7152+c[...,2]*0.0722
    c=Y[...,None]+(c-Y[...,None])*sat[...,None]
    # layer toning offsets (in sRGB-ish display space)
    if mode=="golden":
        sh=np.array([-0.014,0.008,0.032]); mid=np.array([0.022,0.012,-0.012]); hi=np.array([0.026,0.016,-0.008])
        lift=np.array([0.008,0.011,0.022]); hi_gain=0.985
    elif mode=="cinematic":
        sh=np.array([-0.018,0.010,0.038]); mid=np.array([0.020,0.008,-0.012]); hi=np.array([0.018,0.012,-0.004])
        lift=np.array([0.007,0.010,0.020]); hi_gain=0.99
    else:
        sh=np.array([-0.010,0.008,0.026]); mid=np.array([0.016,0.008,-0.010]); hi=np.array([0.018,0.012,-0.005])
        lift=np.array([0.009,0.011,0.019]); hi_gain=0.992
    c=c+wS[...,None]*sh+wM[...,None]*mid+wH[...,None]*hi
    c=c+wS[...,None]*lift
    # gentle highlight rolloff (protect whites / snow / clouds)
    c=c*hi_gain + 0.006*(1.0-hi_gain)/0.015 if False else c
    c=np.where(c>0.94, 0.94+(c-0.94)*0.88, c)
    # soft black point so shadows keep a hint of colour
    c=np.clip(c,0.0,1.0)
    return np.clip(rgb*(1.0-strength)+c*strength,0.0,1.0)

def save_lut(name,strength,mode):
    lin=np.linspace(0.0,1.0,N,dtype=np.float32)
    imgs=[]
    for z in range(N):
        img=np.zeros((N,N,4),dtype=np.uint8)
        for y in range(N):
            for x in range(N):
                inp=np.array([lin[x],lin[y],lin[z]],dtype=np.float32)
                out=grade(inp[None,:],strength,mode)[0]
                img[y,x,0]=np.clip(round(float(out[0])*255.0),0,255)
                img[y,x,1]=np.clip(round(float(out[1])*255.0),0,255)
                img[y,x,2]=np.clip(round(float(out[2])*255.0),0,255)
                img[y,x,3]=255
        imgs.append(img.tobytes())
    path=os.path.join(OUT,name)
    with open(path,'wb') as f:
        for b in imgs: f.write(b)
    print('saved',name,len(imgs),'slices',N,'^3')

if __name__=='__main__':
    save_lut('color_lut_layered.bin',1.06,'layered')
    save_lut('color_lut_golden.bin',1.02,'golden')
    save_lut('color_lut_cinematic.bin',1.00,'cinematic')
