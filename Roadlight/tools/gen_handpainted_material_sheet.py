#!/usr/bin/env python3
"""Build the hand-painted ground style sheet: material swatches (2x2 tiling), source -> hand-painted
comparison from Poly Haven bases, palettes and the style rules."""
import os, numpy as np
from PIL import Image, ImageDraw, ImageFont
G='assets/textures/ground'; PH='assets/third_party/polyhaven/1k'; OUT='docs/previews/materials'
os.makedirs(OUT,exist_ok=True)
F_CN='/System/Library/Fonts/Hiragino Sans GB.ttc'; F_EN='/System/Library/Fonts/Avenir Next Condensed.ttc'
def f(p,i,s):
    try:return ImageFont.truetype(p,s,index=i)
    except:return ImageFont.truetype(p,s)
def cn_b(s):return f(F_CN,2,s)
def cn_r(s):return f(F_CN,0,s)
def en_h(s):return f(F_EN,8,s)
def en_b(s):return f(F_EN,0,s)
def hexc(h):return tuple(int(h[i:i+2],16) for i in (0,2,4))
W,H=2000,1540
top=np.array([27,38,45],float); bot=np.array([14,21,26],float); yg=np.linspace(0,1,H)[:,None]
bg=(top[None,None,:]*(1-yg[...,None])+bot[None,None,:]*yg[...,None]); bg=np.broadcast_to(bg,(H,W,3)).astype(np.uint8)
sheet=Image.fromarray(bg,'RGB'); dr=ImageDraw.Draw(sheet)
dr.text((64,40),'余晖公路 · 简约手绘地面材质规范',font=cn_b(48),fill=hexc('f1ead9'))
dr.text((66,103),'HAND-PAINTED GROUND  ·  PLAZA & ROADS  ·  GOUACHE PBR  ·  UNIFIED PALETTE',font=cn_r(22),fill=hexc('8fa6ab'))
dr.text((W-64,62),'ROADLIGHT  /  STYLE 02',font=en_h(22),fill=hexc('6f8a90'),anchor='ra')
dr.line((64,143,W-64,143),fill=hexc('32434a'),width=2)

def tile2x2(path,size):
    im=Image.open(path).convert('RGB'); t=im.resize((size//2,size//2),Image.LANCZOS)
    out=Image.new('RGB',(size,size))
    for y in (0,size//2):
        for x in (0,size//2): out.paste(t,(x,y))
    return out
mats=[
 ('陶土广场砖','TERRACOTTA PLAZA TILES','painted_terracotta_tiles_albedo.png','Poly Haven · patio_tiles','广场外框 / 棋盘砖 / 露台',['7d4a36','a25e44','bd7452','cf855e','dc986e','e8ad84','f0bf9b'],'e3b47a'),
 ('奶油石板','CREAM STONE PAVERS','painted_stone_pavers_albedo.png','Poly Haven · precast_stone_paving','广场内场 / 人行道 / 露台',['8f8371','aa9c84','c4b497','dcc9a8','ead7b6','f2e3c4','f9eed8'],'8fa3b5'),
 ('手绘沥青','PAINTED ASPHALT','asphalt_handpainted_albedo.png','自制手绘 · 与草地同流程','公路 / 主街 / 路口',['3f4650','49515c','565f6a','646c75','8b8f93','e9e2cf'],'8ea1b3'),
 ('手绘砾石','PAINTED GRAVEL','painted_gravel_albedo.png','Poly Haven · gravel_floor_02','路肩 / 砂石路 / 场地',['746c59','8a8068','a09479','b7a98b','d2c4a4'],'c2b28d'),
 ('手绘泥土','PAINTED DIRT','painted_dirt_albedo.png','Poly Haven · dirt','土路 / 步道 / 镇内小径',['695740','7d684a','927955','a88c64','bfa57a'],'b79a6e'),
]
cw=368; gap=20; y0=166; ch=572
for i,(cn,en,fn,src,use,pal,accent) in enumerate(mats):
    x=64+i*(cw+gap)
    dr.rounded_rectangle((x,y0,x+cw,y0+ch),22,fill=hexc('233139'),outline=hexc('32454d'),width=2)
    sw=tile2x2(os.path.join(G,fn),320)
    m=Image.new('L',(320,320),0); ImageDraw.Draw(m).rounded_rectangle((0,0,319,319),16,fill=255)
    sheet.paste(sw,(x+24,y0+24),m)
    dr.rounded_rectangle((x+24,y0+24,x+343,y0+343),16,outline=hexc('3b4d55'),width=2)
    dr.text((x+26,y0+362),cn,font=cn_b(28),fill=hexc('f3eddc'))
    dr.text((x+26,y0+400),en,font=en_b(18),fill=hexc(accent))
    dr.text((x+26,y0+430),src,font=cn_r(16),fill=hexc('90a8ac'))
    dr.text((x+26,y0+455),use,font=cn_r(17),fill=hexc('bacbc9'))
    dr.text((x+26,y0+494),'2 × 2 平铺 · 1024 × 1024',font=cn_r(15),fill=hexc('789196'))
    for j,hx in enumerate(pal):
        cx=x+26+j*38
        dr.rounded_rectangle((cx,y0+522,cx+30,y0+548),6,fill=hexc(hx),outline=hexc('40545c'),width=1)

# ---- source -> adapted comparison (bottom left) ----
y1=778; xL=64; wL=916; hL=700
dr.rounded_rectangle((xL,y1,xL+wL,y1+hL),22,fill=hexc('233139'),outline=hexc('32454d'),width=2)
dr.text((xL+26,y1+20),'写实基底 → 手绘重绘',font=cn_b(27),fill=hexc('f1ead9'))
dr.text((xL+300,y1+29),'POLY HAVEN CC0  TO  GOUACHE HAND-PAINTED',font=en_b(18),fill=hexc('8fa6ab'))
pairs=[('patio_tiles','painted_terracotta_tiles_albedo.png','陶土砖'),('precast_stone_paving','painted_stone_pavers_albedo.png','奶油石板'),('gravel_floor_02','painted_gravel_albedo.png','砾石'),('dirt','painted_dirt_albedo.png','泥土')]
for i,(aid,adapted,label) in enumerate(pairs):
    yy=y1+78+i*148
    srcp=os.path.join(PH,aid,aid+'_diff_1k.jpg')
    a=Image.open(srcp).convert('RGB').resize((126,126),Image.LANCZOS)
    b=Image.open(os.path.join(G,adapted)).convert('RGB').resize((126,126),Image.LANCZOS)
    m2=Image.new('L',(126,126),0); ImageDraw.Draw(m2).rounded_rectangle((0,0,125,125),12,fill=255)
    sheet.paste(a,(xL+28,yy),m2); sheet.paste(b,(xL+250,yy),m2)
    dr.text((xL+170,yy+48),'→',font=cn_b(26),fill=hexc('8fa6ab'))
    dr.text((xL+396,yy+18),label,font=cn_b(24),fill=hexc('f1ead9'))
    dr.text((xL+396,yy+54),aid+'  >  '+adapted.replace('_albedo.png',''),font=en_b(16),fill=hexc('8fa6ab'))
    dr.text((xL+396,yy+86),'保留排布/缝隙 · 映射色板 · 去污渍噪点 · 手绘笔触/克制颗粒',font=cn_r(15),fill=hexc('a9bdbe'))

# ---- style rules (bottom right) ----
xR=1004; wR=932
dr.rounded_rectangle((xR,y1,xR+wR,y1+hL),22,fill=hexc('233139'),outline=hexc('32454d'),width=2)
dr.text((xR+26,y1+20),'手绘风规范',font=cn_b(27),fill=hexc('f1ead9'))
dr.text((xR+188,y1+28),'HAND-PAINTED STYLE RULES',font=en_b(18),fill=hexc('8fa6ab'))
rules=[
 ('01','有限色板','每种材质 6–9 个色阶，由亮度梯度映射固定手绘色板，不做照片色彩'),
 ('02','低反差','亮部不纯白、暗部不纯黑；砖缝/暗部保持暖灰或低饱和棕灰'),
 ('03','笔触 > 噪点','宽软色带 + 稀疏手绘卵石/骨料笔触；不要密集写实颗粒与污渍'),
 ('04','结构靠形','砖缝 / 石板倒角 / 车道线 / 路肩用几何与柔和法线表达，法线强度 0.4–0.65'),
 ('05','哑光地面','粗糙度 0.80–0.96；SPECULAR 0.16–0.22；金属度 0；云影统一响应'),
 ('06','世界尺度','地面按世界 XZ 采样，砖块/笔触比例固定，不随网格拉伸'),
 ('07','同一大气层','所有铺装共享低频冷暖色带与 MapNZ 云影，整体像同一张插画'),
]
yy=y1+82
for num,title,desc in rules:
    dr.rounded_rectangle((xR+26,yy,xR+66,yy+34),8,fill=hexc('2d4149'),outline=hexc('40575f'),width=1)
    dr.text((xR+46,yy+17),num,font=en_b(17),fill=hexc('b7c9c8'),anchor='mm')
    dr.text((xR+82,yy-2),title,font=cn_b(21),fill=hexc('f1ead9'))
    dr.text((xR+82,yy+28),desc,font=cn_r(16),fill=hexc('b3c5c4'))
    yy+=82
# palette bar at bottom of rules card
dr.text((xR+28,y1+hL-80),'GROUND PALETTE',font=en_b(17),fill=hexc('7e979c'))
allpal=['7d4a36','bd7452','dc986e','f0bf9b','8f8371','dcc9a8','f2e3c4','3f4650','565f6a','8b8f93','746c59','a09479','d2c4a4','695740','927955','bfa57a','35743a','5d9846','82b24e']
for j,hx in enumerate(allpal):
    cx=xR+28+j*46
    dr.rounded_rectangle((cx,y1+hL-52,cx+38,y1+hL-14),7,fill=hexc(hx),outline=hexc('42565e'),width=1)
dr.text((64,H-44),'预览图：docs/previews/materials/handpainted_plaza_road_sheet.png  ·  代码：scripts/PaintedGround.gd / shaders/painted_ground.gdshader / shaders/map_road.gdshader',font=cn_r(17),fill=hexc('8aa1a5'))
dr.text((W-64,H-44),'ROADLIGHT  /  PAINTED GROUND',font=en_b(17),fill=hexc('607a80'),anchor='ra')
sheet.save(os.path.join(OUT,'handpainted_plaza_road_sheet.png'))
print('sheet saved',sheet.size)
