#!/usr/bin/env python3
"""Generate printed front-label textures for the Lakeside Tavern bottle kit from the fictional brand bible.
Clean modern paper labels: brand symbol tile + bilingual brand/product typography + linear colour bands.
No tiny dots/round ornaments."""
import os, json, math
from PIL import Image, ImageDraw, ImageFont
ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BRAND_MANIFEST=os.path.join(ROOT,'assets/art/tavern_brands/brand_manifest.json')
ICON_DIR=os.path.join(ROOT,'assets/art/tavern_brands/icons')
OUT_DIR=os.path.join(ROOT,'assets/art/tavern_brands/labels')
DOC_DIR=os.path.join(ROOT,'docs/design/tavern_brands')
os.makedirs(OUT_DIR,exist_ok=True); os.makedirs(DOC_DIR,exist_ok=True)
F_CN='/System/Library/Fonts/Hiragino Sans GB.ttc'
F_EN='/System/Library/Fonts/Avenir Next Condensed.ttc'
F_EN2='/System/Library/Fonts/Avenir Next.ttc'
def fcn(sz,bold=True): return ImageFont.truetype(F_CN,sz,index=2 if bold else 0)
def fen(sz,w=0): return ImageFont.truetype(F_EN,sz,index=w)
def fen2(sz,w=5): return ImageFont.truetype(F_EN2,sz,index=w)
BRANDS={b['slug']:b for b in json.load(open(BRAND_MANIFEST))['brands']}
# label geometry aspect per bottle kind — must match build_tavern_components.py label patches
GEOM={'wine':(0.810,'tall'),'beer':(0.897,'tall'),'flask':(1.310,'wide'),'clear':(0.857,'tall'),
      'slim':(1.002,'tall'),'round':(1.156,'wide'),'spirit':(0.698,'tall')}
LABELS=[
 dict(id='afterglow_amber_ale', brand='afterglow', kind='beer', cn='余晖琥珀艾尔', en='AMBER ALE', abv='5.4% VOL', vol='330 ML', dark=False, meta='精酿啤酒 · EST. 1998'),
 dict(id='afterglow_sundown_wheat', brand='afterglow', kind='round', cn='蜂蜜小麦啤酒', en='SUNDOWN WHEAT', abv='4.8% VOL', vol='500 ML', dark=False, meta='小麦啤酒 · EST. 1998'),
 dict(id='lakeside_morning_mist', brand='lakeside', kind='beer', cn='湖湾晨雾拉格', en='MORNING MIST LAGER', abv='4.6% VOL', vol='330 ML', dark=False, meta='湖畔拉格 · EST. 1996'),
 dict(id='lakeside_dockside_wheat', brand='lakeside', kind='round', cn='码头小麦啤', en='DOCKSIDE WHEAT', abv='5.0% VOL', vol='500 ML', dark=False, meta='小麦啤酒 · EST. 1996'),
 dict(id='redrock_cabernet', brand='redrock', kind='wine', cn='红岩赤霞珠', en='CABERNET', abv='13.5% VOL', vol='750 ML', dark=False, meta='干红葡萄酒 · EST. 2004'),
 dict(id='redrock_shiraz', brand='redrock', kind='wine', cn='坡地设拉子', en='SLOPE SHIRAZ', abv='14.0% VOL', vol='750 ML', dark=True, meta='干红葡萄酒 · EST. 2004'),
 dict(id='mistlake_chenin', brand='mistlake', kind='clear', cn='雾湖白诗南', en='CHENIN BLANC', abv='12.0% VOL', vol='750 ML', dark=False, meta='白葡萄酒 · EST. 2011'),
 dict(id='mistlake_sparkling', brand='mistlake', kind='wine', cn='晨雾起泡', en='MORNING MIST SPARKLING', abv='11.5% VOL', vol='750 ML', dark=True, meta='起泡葡萄酒 · EST. 2011'),
 dict(id='pineiron_fir_gin', brand='pineiron', kind='flask', cn='冷杉金酒', en='FIR GIN', abv='43% VOL', vol='500 ML', dark=True, meta='金酒 · EST. 2016'),
 dict(id='pineiron_pine_smoke', brand='pineiron', kind='round', cn='松烟利口酒', en='PINE SMOKE LIQUEUR', abv='28% VOL', vol='500 ML', dark=False, meta='利口酒 · EST. 2016'),
 dict(id='olddock_aged_rum', brand='olddock', kind='spirit', cn='桶陈朗姆', en='AGED RUM', abv='40% VOL', vol='700 ML', dark=True, meta='深色朗姆 · EST. 2008'),
 dict(id='olddock_harbor_whisky', brand='olddock', kind='round', cn='港湾威士忌', en='HARBOR WHISKY', abv='43% VOL', vol='700 ML', dark=False, meta='调和威士忌 · EST. 2008'),
 dict(id='milepost_no7_rye', brand='milepost', kind='slim', cn='7号黑麦威士忌', en='NO.7 RYE WHISKEY', abv='45% VOL', vol='750 ML', dark=True, meta='黑麦威士忌 · EST. 2014'),
 dict(id='milepost_highway_bourbon', brand='milepost', kind='spirit', cn='公路波本', en='HIGHWAY BOURBON', abv='46% VOL', vol='750 ML', dark=False, meta='波本威士忌 · EST. 2014'),
 dict(id='beacon_wildflower', brand='beacon', kind='round', cn='荆条花蜂蜜酒', en='WILDFLOWER MEAD', abv='11% VOL', vol='500 ML', dark=False, meta='蜂蜜酒 · EST. 2019'),
 dict(id='beacon_cider', brand='beacon', kind='flask', cn='灯塔山苹果酒', en='BEACON CIDER', abv='5.5% VOL', vol='330 ML', dark=True, meta='苹果酒 · EST. 2019'),
]
def blend(c1,c2,t):
    def rgb(c): return tuple(int(c[i:i+2],16) for i in (1,3,5)) if isinstance(c,str) else tuple(c)
    a=rgb(c1); b=rgb(c2)
    return tuple(int(round(a[i]*(1-t)+b[i]*t)) for i in range(3))
def hex2rgb(h): return tuple(int(h[i:i+2],16) for i in (1,3,5))
def fit_font(draw,text,font_fn,maxw,start,min_sz):
    sz=start
    while sz>min_sz:
        f=font_fn(sz)
        if draw.textlength(text,font=f)<=maxw: return f,sz
        sz-=1
    return font_fn(min_sz),min_sz
def load_mark(slug):
    im=Image.open(os.path.join(ICON_DIR,slug+'_mark.png')).convert('RGBA')
    bb=im.getbbox(); return im.crop(bb)
def draw_tracked(draw,x,y,txt,font,fill,tracking=0,anchor='mm'):
    widths=[draw.textlength(ch,font=font) for ch in txt]
    total=sum(widths)+tracking*(len(txt)-1)
    cur=x-(total/2 if anchor=='mm' else (total if anchor=='rm' else 0))
    for ch,w in zip(txt,widths):
        draw.text((cur,y),ch,font=font,fill=fill,anchor='lm')
        cur+=w+tracking
    return total
def render_label(L,scale=2):
    b=BRANDS[L['brand']]; p=b['palette']; asp,_=GEOM[L['kind']]
    W=round(640*asp); H=640
    S=scale
    img=Image.new('RGB',(W*S,H*S),hex2rgb(p['primary'] if L['dark'] else '#EFE8D8'))
    d=ImageDraw.Draw(img)
    base=hex2rgb(p['bg']) if L['dark'] else (239,232,216)
    d.rectangle([0,0,W*S,H*S],fill=base)
    ink=hex2rgb(p['primary']) if L['dark'] else hex2rgb(p['dark'])
    accent=hex2rgb(p['accent'])
    secondary=hex2rgb(p['secondary'])
    muted=blend(p['primary'],p['bg'],0.35) if L['dark'] else blend(p['dark'],'#EFE8D8',0.35)
    # border & colour bands (all straight/linear)
    d.rectangle([14*S,14*S,(W-14)*S,(H-14)*S],outline=blend(accent,base,0.25 if L['dark'] else 0.15),width=2*S)
    # bottom stacked colour bands
    d.rectangle([0,(H-46)*S,W*S,(H-22)*S],fill=accent)
    d.rectangle([0,(H-22)*S,W*S,H*S],fill=secondary if not L['dark'] else blend(secondary,base,0.25))
    # side accent bar
    d.rectangle([0,0,10*S,(H-46)*S],fill=accent)
    wide = asp>=1.10
    mark=load_mark(L['brand'])
    if wide:
        tile=236; tx=52; ty=(H-46-tile)//2 - 4
        text_x=tx+tile+38; maxw=W-text_x-40
        # emblem tile
        tile_bg=hex2rgb(p['bg']) if L['dark'] else hex2rgb(p['bg'])
        d.rounded_rectangle([tx*S,ty*S,(tx+tile)*S,(ty+tile)*S],radius=10*S,fill=tile_bg,outline=accent,width=4*S)
        mw=tile*0.68; mh=mw*mark.height/mark.width
        if mh>tile*0.68: mh=tile*0.68; mw=mh*mark.width/mark.height
        ms=mark.resize((int(mw*S),int(mh*S)),Image.LANCZOS)
        img.paste(ms,(int((tx+tile/2)*S-ms.width/2),int((ty+tile/2)*S-ms.height/2)),ms)
        # brand
        f_b,_=fit_font(d,b['name_cn'],fcn,maxw,32,22)
        d.text((text_x*S,ty*S+18*S),b['name_cn'],font=ImageFont.truetype(F_CN,f_b.size*S,index=2),fill=ink,anchor='lm')
        f_be,_=fit_font(d,b['name_en'],lambda s:fen(s,0),maxw,21,14)
        draw_tracked(d,text_x*S,(ty+58)*S,b['name_en'],ImageFont.truetype(F_EN,f_be.size*S,index=0),accent,tracking=2.2*S,anchor='lm')
        # rule
        d.rectangle([text_x*S,(ty+84)*S,(text_x+maxw)*S,(ty+87)*S],fill=blend(accent,base,0.35))
        # product
        f_p,_=fit_font(d,L['cn'],fcn,maxw,42,24)
        d.text((text_x*S,(ty+124)*S),L['cn'],font=ImageFont.truetype(F_CN,f_p.size*S,index=2),fill=ink,anchor='lm')
        f_pe,_=fit_font(d,L['en'],lambda s:fen(s,2),maxw,23,15)
        draw_tracked(d,text_x*S,(ty+166)*S,L['en'],ImageFont.truetype(F_EN,f_pe.size*S,index=2),accent if L['dark'] else blend(secondary,base,0.2),tracking=1.8*S,anchor='lm')
        # meta
        f_m=ImageFont.truetype(F_CN,15*S,index=0)
        d.text((text_x*S,(ty+198)*S),L['meta'],font=f_m,fill=muted,anchor='lm')
    else:
        tile=182 if W>=500 else 158
        tx=(W-tile)//2; ty=44 if W>=500 else 40
        maxw=W-88
        d.rounded_rectangle([tx*S,ty*S,(tx+tile)*S,(ty+tile)*S],radius=10*S,fill=hex2rgb(p['bg']),outline=accent,width=4*S)
        mw=tile*0.68; mh=mw*mark.height/mark.width
        if mh>tile*0.68: mh=tile*0.68; mw=mh*mark.width/mark.height
        ms=mark.resize((int(mw*S),int(mh*S)),Image.LANCZOS)
        img.paste(ms,(int((tx+tile/2)*S-ms.width/2),int((ty+tile/2)*S-ms.height/2)),ms)
        cy=ty+tile+32
        f_b,_=fit_font(d,b['name_cn'],fcn,maxw,33,22)
        d.text((W/2*S,cy*S),b['name_cn'],font=ImageFont.truetype(F_CN,f_b.size*S,index=2),fill=ink,anchor='mm')
        f_be,_=fit_font(d,b['name_en'],lambda s:fen(s,0),maxw,20,13)
        draw_tracked(d,W/2*S,(cy+40)*S,b['name_en'],ImageFont.truetype(F_EN,f_be.size*S,index=0),accent,tracking=2.0*S,anchor='mm')
        ry=cy+68
        d.rectangle([(W/2-maxw/2)*S,ry*S,(W/2+maxw/2)*S,(ry+3)*S],fill=blend(accent,base,0.35))
        f_p,_=fit_font(d,L['cn'],fcn,maxw,39,22)
        d.text((W/2*S,(ry+48)*S),L['cn'],font=ImageFont.truetype(F_CN,f_p.size*S,index=2),fill=ink,anchor='mm')
        f_pe,_=fit_font(d,L['en'],lambda s:fen(s,2),maxw,22,13)
        draw_tracked(d,W/2*S,(ry+86)*S,L['en'],ImageFont.truetype(F_EN,f_pe.size*S,index=2),accent if L['dark'] else blend(secondary,base,0.2),tracking=1.6*S,anchor='mm')
        f_m=ImageFont.truetype(F_CN,15*S,index=0)
        d.text((W/2*S,(ry+122)*S),L['meta'],font=f_m,fill=muted,anchor='mm')
    # bottom info (ABV / volume)
    f_i=ImageFont.truetype(F_EN,22*S,index=2)
    info=f"{L['abv']}   ·   {L['vol']}"
    d.text((W/2*S, (H-72)*S), info, font=ImageFont.truetype(F_CN,16*S,index=0), fill=ink, anchor='mm')
    out=img.resize((W,H),Image.LANCZOS)
    out.save(os.path.join(OUT_DIR,L['id']+'.png'))
    return out

rendered=[]
for L in LABELS:
    asp,_=GEOM[L['kind']]
    rendered.append((L,render_label(L),asp))
# manifest
man={'format':'roadlight.tavern.labels.v1','note':'Front label textures for branded tavern bottles. Label geometry aspect must match GEOM in build_tavern_components.py.',
     'labels':[dict(id=L['id'],brand=L['brand'],brand_cn=BRANDS[L['brand']]['name_cn'],kind=L['kind'],aspect=round(asp,3),product_cn=L['cn'],product_en=L['en'],abv=L['abv'],volume=L['vol'],dark_style=L['dark'],file='labels/'+L['id']+'.png') for L,u,asp in rendered]}
json.dump(man,open(os.path.join(ROOT,'assets/art/tavern_brands/label_manifest.json'),'w'),indent=1,ensure_ascii=False)
# contact sheet
cols=5; rows=(len(rendered)+cols-1)//cols; cw=430; ch=440; gap=22; head=92
SW=cols*cw+(cols+1)*gap; SH=head+rows*ch+(rows+1)*gap
sheet=Image.new('RGB',(SW,SH),(238,231,217)); sd=ImageDraw.Draw(sheet)
sd.rectangle([0,0,SW,head],fill=(27,52,54))
sd.text((44,head//2),"湖湾酒馆 · 品牌瓶标图鉴  ·  TAVERN BOTTLE LABELS",font=fcn(38),fill=(243,237,225),anchor='lm')
sd.text((SW-44,head//2),f"{len(rendered)} LABELS  /  8 BRANDS  /  v1",font=fen(28,0),fill=(198,170,116),anchor='rm')
for i,(L,im,asp) in enumerate(rendered):
    cx=gap+(i%cols)*(cw+gap); cy=head+gap+(i//cols)*(ch+gap)
    sd.rounded_rectangle([cx,cy,cx+cw,cy+ch],radius=16,fill=(250,246,237),outline=(210,199,180),width=2)
    target_h=292; target_w=min(cw-60,int(target_h*asp)); target_w=max(target_w,180)
    thumb=im.resize((target_w,target_h),Image.LANCZOS)
    sheet.paste(thumb,(cx+(cw-target_w)//2,cy+24))
    b=BRANDS[L['brand']]
    sd.text((cx+22,cy+334),L['cn'],font=fcn(25),fill=(30,46,46))
    sd.text((cx+22,cy+368),b['name_cn']+"  ·  "+L['en'],font=fcn(17,False),fill=(120,92,52))
    sd.text((cx+22,cy+398),f"{L['kind']}  /  {L['abv']}  /  {L['vol']}",font=fen(20,2),fill=(106,110,102))
sheet.save(os.path.join(DOC_DIR,'labels_sheet.png'))
print('labels',len(rendered),'generated; sheet saved',sheet.size)
