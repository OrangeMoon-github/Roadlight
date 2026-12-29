#!/usr/bin/env python3
"""Bake a tileable 256x256 blue-noise rank field (void-and-cluster, 16-bit ranks)
to data/noise/blue_noise_256.bin for deterministic forest/vegetation importance sampling.

rank 0..65535: thresholding rank <= density*65535 gives a blue-noise point subset at any
density; toroidal/tileable, so world-space cells wrap seamlessly.
"""
import os, sys, time
import numpy as np

ROOT=os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..'))
OUT=os.path.join(ROOT,'data','noise')
N=256
SIGMA=1.9
SEED=20261229

def run(n=N, sigma=SIGMA, seed=SEED):
    rng=np.random.default_rng(seed)
    radius=int(np.ceil(sigma*3.0))
    yy,xx=np.mgrid[-radius:radius+1,-radius:radius+1]
    kern=np.exp(-(xx*xx+yy*yy)/(2.0*sigma*sigma)).astype(np.float64)
    # toroidal kernel indexed by wrapped deltas for fast add/remove
    ksize=radius*2+1
    def update(E, y, x, sign):
        ys=(np.arange(y-radius, y+radius+1) % n)
        xs=(np.arange(x-radius, x+radius+1) % n)
        # use np.ix_ for wrap-safe outer indexing
        E[np.ix_(ys,xs)] += sign*kern
    # initial pattern ~10% ones
    P=np.zeros((n,n),dtype=np.bool_)
    idx=rng.choice(n*n,size=max(1,int(n*n*0.10)),replace=False)
    P.flat[idx]=True
    E=np.zeros((n,n),dtype=np.float64)
    for y,x in zip(*np.where(P)):
        update(E,y,x,1.0)
    # phase 1: make prototype (tightest cluster == largest void)
    ones=P.copy()
    swaps=0
    for _ in range(n*n*3):
        score=np.where(ones,E,-1e18)
        ci=int(np.argmax(score)); cy,cx=divmod(ci,n)
        ones[cy,cx]=False; update(E,cy,cx,-1.0)
        score=np.where(~ones,E,1e18)
        vi=int(np.argmin(score)); vy,vx=divmod(vi,n)
        if vi==ci:
            ones[cy,cx]=True; update(E,cy,cx,1.0); break
        ones[vy,vx]=True; update(E,vy,vx,1.0)
        swaps+=1
    P=ones
    num_ones=int(P.sum())
    # phase 2: remove prototype points from tightest cluster down, assigning ranks top-down
    work=P.copy(); Ew=E.copy(); rank=np.zeros((n,n),dtype=np.uint16)
    for i in range(num_ones-1,-1,-1):
        score=np.where(work,Ew,-1e18)
        ci=int(np.argmax(score)); y,x=divmod(ci,n)
        work[y,x]=False; rank[y,x]=i; update(Ew,y,x,-1.0)
    # phase 3: restore the prototype and fill voids largest-void first, increasing ranks
    work=P.copy(); Ew=E.copy()
    for i in range(num_ones,n*n):
        score=np.where(~work,Ew,1e18)
        vi=int(np.argmin(score)); y,x=divmod(vi,n)
        work[y,x]=True; rank[y,x]=i; update(Ew,y,x,1.0)
    return rank, swaps

if __name__=='__main__':
    t0=time.time()
    size=N
    for arg in sys.argv[1:]:
        if arg.startswith('--size='):size=int(arg.split('=')[1])
    rank,swaps=run(size)
    os.makedirs(OUT,exist_ok=True)
    path=os.path.join(OUT,'blue_noise_%d.bin'%size)
    rank.astype('<u2').tofile(path)
    # preview: threshold 12%, 30%, 55% panels
    from PIL import Image
    panels=[]
    for thr in (0.12,0.30,0.55):
        g=np.where((rank.astype(np.float32)/65535.0)<=thr,20,235).astype(np.uint8)
        panels.append(g)
    prev=np.concatenate(panels,axis=1)
    prev_path=os.path.join(ROOT,'docs','previews','environment','tree_distribution','blue_noise_preview.png')
    os.makedirs(os.path.dirname(prev_path),exist_ok=True)
    Image.fromarray(prev,'L').save(prev_path)
    print('blue_noise_%d saved'%size,'shape',rank.shape,'swaps',swaps,'sec',round(time.time()-t0,2))
