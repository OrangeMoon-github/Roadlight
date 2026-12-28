#!/usr/bin/env python3
"""Hand-painted cloth flag textures for Lakeside's South Quay street lamp banners.
Rebuilds the original W / L A K E banner artwork (red west side, jade east side, gold
stripes) as painted fabric albedo; the cloth waving is done in shaders/cloth_flag.gdshader."""
import os, math, numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

OUT='assets/textures/town'
PREV='docs/previews/environment/lakeside_town'
os.makedirs(OUT,exist_ok=True); os.makedirs(PREV,exist_ok=True)
W,H=512,936
W_PX=.98; H_PX=1.79
FONT_SERIF='/System/Library/Fonts/Supplemental/Georgia Bold.ttf'
FONT_SMALL='/System/Library/Fonts/Supplemental/Times New Roman Bold.ttf'

def hex_rgb(h): return tuple(int(h[i:i+2],16) for i in (0,2,4))

def fit_font(path,text,target_w,target_h,max_size=520):
    size=8; best=None
    for s in range(18,max_size,4):
        f=ImageFont.truetype(path,s)
        b=f.getbbox(text)
        tw,bh=b[2]-b[0],b[3]-b[1]
        if tw<=target_w and bh<=target_h:
            if best is None or bh>best[1]: best=(s,bh,f)
        elif s>80 and best is not None:
            break
    if best is None:
        return ImageFont.truetype(path,40)
    return best[2]

def cloth_base(base_hex,seed):
    rng=np.random.default_rng(seed)
    base=np.array(hex_rgb(base_hex),dtype=np.float32)
    yy,xx=np.mgrid[0:H,0:W].astype(np.float32)
    u=xx/W; v=yy/H
    # gentle vertical painted gradient (top a touch lighter, bottom deeper)
    shade=1.07-0.11*v + 0.025*np.sin(v*math.pi)
    # soft sunlit fold / billow light bands baked very gently into the cloth
    fold=0.030*np.sin(u*math.pi*2.0+0.6)*np.sin(v*math.pi*1.1+0.3)
    fold+=0.018*np.sin(u*math.pi*4.0-1.2+v*2.0)
    # fine woven fabric micro-texture: warp/weft threads
    weave=0.028*np.sin(xx*math.pi*0.62)*np.sin(yy*math.pi*0.62)
    weave+=0.014*np.sin(xx*math.pi*0.155+yy*0.3)+0.012*np.sin(yy*math.pi*0.155-xx*0.2)
    # subtle thread irregularity
    noise=rng.normal(0,1,(H//4,W//4)).astype(np.float32)
    noise=np.asarray(Image.fromarray(noise).resize((W,H),Image.BILINEAR),dtype=np.float32)
    shade=shade+fold+weave+noise*0.010
    arr=np.clip(base[None,None,:]*shade[:,:,None],0,255).astype(np.uint8)
    img=Image.fromarray(arr,'RGB').convert('RGBA')
    dr=ImageDraw.Draw(img,'RGBA')
    # side hems: subtle darker stitched edge lines like painted cloth
    hem=hex_rgb(base_hex)
    dr.rectangle((0,0,10,H),fill=(*hem,60)); dr.rectangle((W-11,0,W,H),fill=(*hem,60))
    dr.line((11,0,11,H),fill=(255,245,220,28),width=2)
    dr.line((W-12,0,W-12,H),fill=(0,0,0,28),width=2)
    return img,dr

def y_from_center(k): # local vertical offset k meters from banner centre -> pixel y
    return int(round((0.5 - k/H_PX)*H))

def draw_stripe(dr,k):
    w=int(round(.93/W_PX*W)); h=int(round(.038/H_PX*H)); cy=y_from_center(k)
    x0=(W-w)//2
    gold=hex_rgb('e5a852')
    dr.rectangle((x0,cy-h//2,x0+w,cy+h//2),fill=(*gold,255))
    # painted highlight & lower shade on the gold band
    dr.rectangle((x0,cy-h//2,x0+w,cy-h//2+3),fill=(255,232,160,120))
    dr.rectangle((x0,cy+h//2-3,x0+w,cy+h//2),fill=(150,95,34,90))

def draw_centered_text(img,text,font,cy,color,shadow=True):
    dr=ImageDraw.Draw(img,'RGBA')
    b=font.getbbox(text)
    tw,th=b[2]-b[0],b[3]-b[1]
    x=(W-tw)//2 - b[0]; y=int(cy-th//2) - b[1]
    if shadow:
        dr.text((x+3,y+4),text,font=font,fill=(0,0,0,52))
    dr.text((x,y),text,font=font,fill=(*hex_rgb(color),255))
    return x,y,tw,th

def add_print_texture(img):
    # let the weave/soft light show faintly through the ink so it reads as dyed/printed cloth
    a=np.asarray(img).astype(np.float32)
    yy,xx=np.mgrid[0:H,0:W].astype(np.float32)
    weave=0.985+0.022*np.sin(xx*math.pi*0.62)*np.sin(yy*math.pi*0.62)+0.010*np.sin(xx*math.pi*0.155+yy*0.3)
    a[...,:3]=np.clip(a[...,:3]*weave[:,:,None],0,255)
    return Image.fromarray(a.astype(np.uint8),'RGBA')

def make(base_hex,seed,out_name):
    img,dr=cloth_base(base_hex,seed)
    # gold bands: top band + double bottom bands (same layout as tools/quay/district.py standard())
    for k in (0.76,-0.81,-0.69):
        draw_stripe(dr,k)
    # big W (ivory C059-like serif), upper body
    w_w=.69/W_PX*W; w_h=.61/H_PX*H
    fw=fit_font(FONT_SERIF,'W',w_w,w_h,520)
    draw_centered_text(img,'W',fw,y_from_center(0.18),'ffe4af')
    # L A K E small white serif below
    l_w=.71/W_PX*W; l_h=.106/H_PX*H
    fl=fit_font(FONT_SMALL,'L A K E',l_w,l_h,110)
    draw_centered_text(img,'L A K E',fl,y_from_center(-0.39),'fff1cc')
    img=add_print_texture(img).convert('RGB')
    # very soft cloth thickness / antialias soften, then re-sharpen edges lightly
    img=img.filter(ImageFilter.GaussianBlur(0.25))
    img.save(os.path.join(OUT,out_name))
    return img

red=make('b53f3b',20261228,'lakeside_flag_red.png')
jade=make('156369',20261229,'lakeside_flag_jade.png')
# preview side by side against a neutral wall tone
pv=Image.new('RGB',(W*2+90,H+60),(206,199,184))
pv.paste(red,(30,30)); pv.paste(jade,(W+60,30))
pv.save(os.path.join(PREV,'flag_textures_preview.png'))
print('flag textures saved',red.size,jade.size)
