#!/usr/bin/env python3
"""Build the hand-painted PBR sets for grass ground and asphalt from the approved hand-painted albedos.
Adds proper relief: stronger bevelled/clump normals, cavity AO, height maps and varied matte roughness.
Outputs: painted_grass_{albedo,normal,rough,ao,height}.png and asphalt_handpainted_{normal,rough,ao,height}.png."""
import os, numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
G='assets/textures/ground'; S=1024
def load_rgb(name):
    return np.asarray(Image.open(os.path.join(G,name)).convert('RGB').resize((S,S),Image.LANCZOS),dtype=np.float32)
def lum(rgb): return (rgb/255.0)@np.array([0.299,0.587,0.114],dtype=np.float32)
def stretch(x,lo=2,hi=98):
    a=np.percentile(x,lo); b=np.percentile(x,hi); return np.clip((x-a)/max(1e-5,b-a),0,1)
def noise(sigma,seed):
    r=np.random.default_rng(seed).standard_normal((S,S)).astype(np.float32)
    a=gaussian_filter(r,sigma,mode='wrap'); a=(a-a.mean())/max(a.std(),1e-5); return np.clip(a*0.5+0.5,0,1)
def normal_from_height(h,strength):
    dhx=(np.roll(h,-1,1)-np.roll(h,1,1))*0.5; dhy=(np.roll(h,-1,0)-np.roll(h,1,0))*0.5
    nx=-dhx*strength; ny=-dhy*strength; nz=np.ones_like(nx); ln=np.sqrt(nx*nx+ny*ny+nz*nz)
    return np.stack([nx/ln*0.5+0.5,ny/ln*0.5+0.5,nz/ln*0.5+0.5],axis=-1)
def save_gray(name,arr,alpha_from=None):
    a=np.repeat(np.clip(arr,0,1)[...,None]*255.0,3,axis=2).astype(np.uint8)
    im=Image.fromarray(a,'RGB').convert('RGBA')
    if alpha_from is not None:
        aa=Image.fromarray((np.clip(alpha_from,0,1)*255).astype(np.uint8),'L')
        im.putalpha(aa)
    im.save(os.path.join(G,name))
def save_normal(name,nrm,height=None):
    a=(np.clip(nrm,0,1)*255).astype(np.uint8)
    im=Image.fromarray(a,'RGB').convert('RGBA')
    if height is not None:
        aa=Image.fromarray((np.clip(height,0,1)*255).astype(np.uint8),'L')
        im.putalpha(aa)
    im.save(os.path.join(G,name))
def save_albedo_rgba(name,rgb,alpha):
    a=np.clip(rgb,0,255).astype(np.uint8)
    im=Image.fromarray(a,'RGB').convert('RGBA')
    im.putalpha(Image.fromarray((np.clip(alpha,0,1)*255).astype(np.uint8),'L'))
    im.save(os.path.join(G,name))

def grass_pbr():
    src=Image.open(os.path.join(G,'grass_handpainted_albedo.png')).convert('RGB').resize((S,S),Image.LANCZOS)
    rgb=np.asarray(src,dtype=np.float32); L=lum(rgb)
    # micro-only relief (high-pass) so the cleaned, even painted ground stays clean: no amplified
    # low-frequency light/dark clouds in AO / normals / roughness.
    hp=L-gaussian_filter(L,1.8,mode='wrap')
    micro=stretch(hp,4,96)
    med=noise(5.0,901); fine=noise(1.3,902); grit=noise(0.8,903)
    h=np.clip(0.58*micro+0.16*(med-0.5)+0.16*(fine-0.5)+0.10*(grit-0.5)+0.5,0,1)
    h=gaussian_filter(h,0.5,mode='wrap')
    nrm=normal_from_height(h,1.05)
    # nearly even AO / roughness: only subtle micro cavity, no large dark pockets
    ao=np.clip(0.93+0.07*stretch(gaussian_filter(h,5.0,mode='wrap'),6,94),0.90,1.0)
    rough=np.clip(0.89+0.025*(1.0-micro)+0.012*(fine-0.5),0.86,0.94)
    save_albedo_rgba('painted_grass_albedo.png',rgb,rough)
    # Terrain3D reads the normal texture alpha as roughness: keep it high & matte
    save_normal('painted_grass_normal.png',nrm,rough)
    save_gray('painted_grass_rough.png',rough)
    save_gray('painted_grass_ao.png',ao)
    save_gray('painted_grass_height.png',h,alpha_from=h)
    a=np.asarray(Image.open(os.path.join(G,'painted_grass_normal.png')),dtype=np.float32)/255.0*2-1
    print('painted_grass normal std',round(float(a[...,0].std()),3),'rough mean/std',round(float(rough.mean()),2),round(float(rough.std()),2))

def asphalt_pbr():
    rgb=load_rgb('asphalt_handpainted_albedo.png'); L=lum(rgb)
    # fine aggregate micro-relief only: do NOT amplify broad luminance clouds into bump/AO/roughness
    hp=L-gaussian_filter(L,1.8,mode='wrap')
    hp=stretch(hp,5,95)
    med=noise(9,911); fine=noise(1.5,912); grit=noise(0.9,913)
    h=np.clip(0.62*hp+0.13*(med-0.5)+0.15*(grit-0.5)+0.10*(fine-0.5)+0.5,0,1)
    h=gaussian_filter(h,0.55,mode='wrap')
    nrm=normal_from_height(h,2.1)
    ao=np.clip(0.94+0.06*stretch(gaussian_filter(h,4.0,mode='wrap'),6,94),0.91,1.0)
    # matte clean painted asphalt with only very subtle fine polish variation
    rough=np.clip(0.88+0.025*(1.0-hp)+0.02*(grit-0.5),0.85,0.94)
    save_normal('asphalt_handpainted_normal.png',nrm,h)
    save_gray('asphalt_handpainted_rough.png',rough)
    save_gray('asphalt_handpainted_ao.png',ao)
    save_gray('asphalt_handpainted_height.png',h,alpha_from=h)
    a=np.asarray(Image.open(os.path.join(G,'asphalt_handpainted_normal.png')),dtype=np.float32)/255.0*2-1
    print('asphalt normal std',round(float(a[...,0].std()),3),'rough mean/std',round(float(rough.mean()),2),round(float(rough.std()),2))

if __name__=='__main__':
    grass_pbr(); asphalt_pbr()
