#!/usr/bin/env python3
"""Fictional Lakeside Tavern drinks brands: icon tiles (PNG + SVG), brand manifest & brand sheet.
Style: modern geometric/linear marks, flat rich palettes, no small dots or circular ornaments."""
import os, json, math
from PIL import Image, ImageDraw, ImageFont

ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ICON_DIR=os.path.join(ROOT,'assets/art/tavern_brands/icons')
SHEET_DIR=os.path.join(ROOT,'docs/design/tavern_brands')
MANIFEST=os.path.join(ROOT,'assets/art/tavern_brands/brand_manifest.json')
os.makedirs(ICON_DIR,exist_ok=True); os.makedirs(SHEET_DIR,exist_ok=True)
F_CN='/System/Library/Fonts/Hiragino Sans GB.ttc'
F_EN='/System/Library/Fonts/Avenir Next Condensed.ttc'
def font_cn(sz,bold=True): return ImageFont.truetype(F_CN,sz,index=2 if bold else 0)
def font_en(sz,weight=0): return ImageFont.truetype(F_EN,sz,index=weight)

# ---------------- brand bible data ----------------
BRANDS=[
 dict(slug='afterglow',name_cn='余晖酿造',name_en='AFTERGLOW BREWING',category='精酿啤酒厂',founded='1998',
  location='余晖公路 · 湖湾镇西口',
  products=['余晖琥珀艾尔 Afterglow Amber Ale','路标淡色艾尔 Mile Marker Pale Ale','蜂蜜小麦啤酒 Sundown Wheat'],
  story='由一对跑长途货运的夫妻在旧公路修车铺里创办。每天傍晚，他们用湖湾的麦芽和路旁野花蜂蜜酿一锅“日落琥珀艾尔”；酒标上的横向色带是公路尽头的晚霞，箭头形的公路透视指向家的方向。余晖酿造是湖湾酒馆招牌生啤的长期供应商。',
  short='公路边的旧修车铺起家，用湖湾麦芽与野花蜂蜜酿日落琥珀艾尔。',
  palette={'bg':'#223035','primary':'#F1E3C6','accent':'#E09A4A','secondary':'#C97C36','dark':'#162124'},
  icon_desc='炭黑底：奶油色公路透视梯形 + 三道收窄的琥珀色晚霞横带 + 地平线；无圆点装饰。',
  bottle_pairings=[('beer','bottle_amber','label_cream','label_ochre'),('wine','bottle_brown','label_cream','label_wine')],
  palette_order=['#F1E3C6','#E09A4A','#C97C36','#223035']),
 dict(slug='lakeside',name_cn='湖湾酿造',name_en='LAKESIDE BREWING',category='湖畔拉格 / 小麦啤',founded='1996',
  location='湖湾老码头 · 船工合作社',
  products=['湖湾晨雾拉格 Morning Mist Lager','码头小麦啤 Dockside Wheat','湖畔皮尔森 Shoreline Pilsner'],
  story='始于 1996 年，由湖湾码头船工合作社创办。酒厂取湖湾软水与岸边啤酒花，酿出清冽的拉格；清晨湖面起雾时开锅，因此得名“晨雾”。图标用一面风帆和两道错位的湖浪构成，是镇上夏日集市与湖畔露台最常见的本地啤酒。',
  short='老码头船工合作社创办，用湖湾软水酿清爽拉格，图标是风帆与湖浪。',
  palette={'bg':'#1D4F50','primary':'#EFE6D2','accent':'#9BC7BE','secondary':'#2E7772','dark':'#133334'},
  icon_desc='深湖青底：奶油色风帆与船壳 + 两道错位浅青/奶油色湖浪条带。',
  bottle_pairings=[('beer','bottle_emerald','label_cream','label_teal'),('round','bottle_teal','label_cream','label_teal')],
  palette_order=['#EFE6D2','#9BC7BE','#2E7772','#1D4F50']),
 dict(slug='redrock',name_cn='红岩酒庄',name_en='RED ROCK WINERY',category='葡萄酒庄',founded='2004',
  location='湖湾镇东侧 · 红岩坡观景台',
  products=['红岩赤霞珠 Red Rock Cabernet','坡地设拉子 Slope Shiraz','晚霞桃红 Rosé of Red Rock'],
  story='位于湖湾东侧红岩坡，第三代酿酒师在旧公路观景台下方的砾石坡上种植赤霞珠与设拉子。名字来自坡地裸露的赭红岩层；酒标用层叠的几何岩脊记录每个年份的晚霞与干旱。酒庄坚持手工修剪，产量不大，但每一瓶都带着红岩坡的矿物质感。',
  short='红岩坡观景台下的家族酒庄，砾石坡赤霞珠与设拉子，图标是层叠岩脊。',
  palette={'bg':'#5A2328','primary':'#EFE3CC','accent':'#C8724C','secondary':'#D9A45B','dark':'#2A1C1C'},
  icon_desc='酒红底：赭黄与赤陶两层几何台地 + 奶油色等高线细线。',
  bottle_pairings=[('wine','bottle_emerald','label_cream','label_wine'),('wine','bottle_burgundy','label_cream','label_ochre')],
  palette_order=['#EFE3CC','#D9A45B','#C8724C','#5A2328']),
 dict(slug='mistlake',name_cn='雾湖酒庄',name_en='MISTLAKE VINEYARDS',category='白葡萄酒 / 起泡',founded='2011',
  location='湖湾北岸 · 旧冰库酒窖',
  products=['雾湖白诗南 Mistlake Chenin Blanc','晨雾起泡 Morning Mist Sparkling','北岸灰皮诺 North Shore Pinot Gris'],
  story='坐落在湖湾北岸晨雾最重的低洼地，只种耐寒白葡萄，酒窖由旧制冰厂冷库改造。酒液带青苹果、梨与湿石气息；图标以四道错位的雾带和两根细长的芦苇构成，记录每个春天湖面未散的清晨。产量稀少，多供湖湾本地餐馆。',
  short='北岸低洼地白葡萄园，旧冰库酒窖，晨雾与芦苇的灵感，产白诗南与起泡。',
  palette={'bg':'#2B4741','primary':'#EDEAE0','accent':'#8FB0A0','secondary':'#C9B77A','dark':'#1B2E2A'},
  icon_desc='深松绿底：四道错位雾带（雾白/灰绿）+ 两根淡金色细芦苇。',
  bottle_pairings=[('clear','bottle_smoke','label_cream','label_teal'),('wine','bottle_smoke','label_teal','label_cream')],
  palette_order=['#EDEAE0','#8FB0A0','#C9B77A','#2B4741']),
 dict(slug='pineiron',name_cn='松针与铁',name_en='PINE & IRON DISTILLERY',category='金酒 / 冷杉烈酒',founded='2016',
  location='松针岭脚下 · 旧铁匠铺',
  products=['松针与铁冷杉金酒 Fir Gin','松烟利口酒 Pine Smoke Liqueur','山林苦味酒 Forest Amaro'],
  story='一位退休护林员和一位铁匠在松针岭脚下合开的小蒸馏所。他们用冷杉针、杜松子和山泉冷浸蒸馏，铜制蒸馏器由铁匠亲手锤打。图标用三层折线松枝和一根铜色树干组成，意为“林子与铁”；瓶标上的铜色来自蒸馏器本身。',
  short='护林员与铁匠合开的松针岭蒸馏所，冷杉金酒与松烟利口酒，图标是几何松树。',
  palette={'bg':'#1E3B30','primary':'#EFE5CF','accent':'#C17A45','secondary':'#8FA394','dark':'#12241D'},
  icon_desc='深松绿底：三层几何松枝（奶油/灰绿/奶油）+ 铜色树干。',
  bottle_pairings=[('flask','bottle_emerald','label_cream','label_ochre'),('round','bottle_teal','label_cream','label_ochre')],
  palette_order=['#EFE5CF','#C17A45','#8FA394','#1E3B30']),
 dict(slug='olddock',name_cn='老码头蒸馏所',name_en='OLD DOCK DISTILLERY',category='朗姆 / 威士忌',founded='2008',
  location='湖湾旧货运码头 · 3 号仓库',
  products=['老码头桶陈朗姆 Old Dock Aged Rum','港湾威士忌 Harbor Whisky','码头黑朗姆 Dockside Dark'],
  story='湖湾旧货运码头停运后，几位港口工人把 3 号仓库改成蒸馏坊，用湖区橡木桶陈酿深色朗姆与“港湾威士忌”。图标是三根高低错落的系缆桩与一条黄铜吃水线；品牌色取自夜色湖水、旧仓库铁皮与码头黄铜灯。',
  short='旧货运码头仓库改建，湖橡木桶陈朗姆与港湾威士忌，图标是三根系缆桩和水线。',
  palette={'bg':'#1B303C','primary':'#E6DAC3','accent':'#B68A4A','secondary':'#8C4A3C','dark':'#101E26'},
  icon_desc='墨蓝底：三根高低不同的奶油色系缆桩 + 黄铜吃水线 + 两道水波线。',
  bottle_pairings=[('spirit','bottle_ink','label_cream','label_teal'),('round','bottle_amber','label_cream','label_ochre')],
  palette_order=['#E6DAC3','#B68A4A','#8C4A3C','#1B303C']),
 dict(slug='milepost',name_cn='里程碑烈酒',name_en='MILEPOST SPIRITS',category='黑麦威士忌 / 波本',founded='2014',
  location='余晖公路 · 旧 7 号里程碑',
  products=['7号黑麦威士忌 Milepost No.7 Rye','公路波本 Highway Bourbon','里程碑小批量 Reserve'],
  story='为纪念余晖公路旧 7 号里程碑旁的第一家路边酒馆而创立。酿酒师用本地黑麦与玉米做小批量壶式蒸馏，每年只装 700 桶，桶号手写。图标是一块切角路碑，里面用几何折线刻出巨大的“7”，像夜里车灯照到的第一块路牌。',
  short='致敬旧 7 号里程碑旁的第一家路边酒馆，小批量黑麦威士忌，图标是切角路碑与数字 7。',
  palette={'bg':'#2A2622','primary':'#EEE3CE','accent':'#C79A52','secondary':'#8C6A3C','dark':'#181512'},
  icon_desc='烟炭底：金麦色切角里程碑轮廓 + 奶油色几何“7”字折线。',
  bottle_pairings=[('slim','bottle_brown','label_ochre','label_dark'),('spirit','bottle_smoke','label_cream','label_ochre')],
  palette_order=['#EEE3CE','#C79A52','#8C6A3C','#2A2622']),
 dict(slug='beacon',name_cn='灯塔山蜂蜜酒',name_en='BEACON HILL MEADERY',category='蜂蜜酒 / 苹果酒',founded='2019',
  location='湖湾东侧 · 灯塔山养蜂场',
  products=['荆条花蜂蜜酒 Wildflower Mead','灯塔山苹果酒 Beacon Cider','晚蜜半甜蜂蜜酒 Amber Honey'],
  story='湖湾东边灯塔山上的养蜂人世家，用针叶林野花蜜与湖边苹果酿蜂蜜酒。小酒厂只在春秋两季开锅，酒标上的三道斜切光束来自废弃灯塔的旧透镜。品牌图标是一座几何灯塔与向右下方切出的三段蜜金色光束，底部的绿色折面代表山脊。',
  short='灯塔山养蜂人世家，用野花蜜与湖边苹果酿蜂蜜酒，图标是几何灯塔与三道蜜金光束。',
  palette={'bg':'#352A1F','primary':'#F0D9A8','accent':'#D9A441','secondary':'#2F4A3C','dark':'#1E1711'},
  icon_desc='深棕底：奶油色几何灯塔 + 三道蜜金色斜切光束 + 松绿色山脊折面。',
  bottle_pairings=[('round','bottle_amber','label_cream','label_ochre'),('flask','bottle_smoke','label_ochre','label_cream')],
  palette_order=['#F0D9A8','#D9A441','#2F4A3C','#352A1F']),
]

# ---------------- dual canvas (PIL + SVG) ----------------
class Canvas:
    def __init__(self,size=512,scale=2):
        self.size=size; self.s=scale
        self.img=Image.new('RGBA',(size*scale,size*scale),(0,0,0,0))
        self.d=ImageDraw.Draw(self.img)
        self.svg=[]
    def _p(self,pts): return [(x*self.s,y*self.s) for x,y in pts]
    def _c(self,c): return c
    def poly(self,pts,fill):
        self.d.polygon(self._p(pts),fill=fill)
        p=' '.join(f'{x:.1f},{y:.1f}' for x,y in pts)
        self.svg.append(f'<polygon points="{p}" fill="{fill}"/>')
    def line(self,pts,fill,width=4):
        self.d.line(self._p(pts),fill=fill,width=max(1,int(round(width*self.s))),joint='curve')
        p=' '.join(f'{x:.1f},{y:.1f}' for x,y in pts)
        self.svg.append(f'<polyline points="{p}" fill="none" stroke="{fill}" stroke-width="{width}" stroke-linejoin="miter" stroke-linecap="square"/>')
    def rect(self,x,y,w,h,fill):
        self.poly([(x,y),(x+w,y),(x+w,y+h),(x,y+h)],fill)
    def rrect(self,x,y,w,h,r,fill=None,outline=None,width=1):
        xy=[x*self.s,y*self.s,(x+w)*self.s,(y+h)*self.s]
        if fill: self.d.rounded_rectangle(xy,radius=r*self.s,fill=fill)
        if outline: self.d.rounded_rectangle(xy,radius=r*self.s,outline=outline,width=max(1,int(round(width*self.s))))
        f=fill or 'none'; o=outline or 'none'
        self.svg.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{f}" stroke="{o}" stroke-width="{width}"/>')
    def text(self,x,y,txt,size,font,fill,anchor='mm',spacing=0):
        f=font(int(round(size*self.s)))
        if spacing<=0:
            self.d.text((x*self.s,y*self.s),txt,font=f,fill=fill,anchor=anchor)
            svg_anchor={'mm':'middle','lm':'start','rm':'end','ms':'middle'}.get(anchor,'middle')
            self.svg.append(f'<text x="{x}" y="{y}" font-family="{f.getname()[0]}" font-size="{size}" font-weight="{f.getname()[1]}" fill="{fill}" text-anchor="{svg_anchor}" dominant-baseline="central">{txt}</text>')
        else:
            # manual tracking for PIL
            widths=[self.d.textlength(ch,font=f) for ch in txt]
            total=sum(widths)+spacing*self.s*(len(txt)-1)
            cur=x*self.s-(total/2 if anchor=='mm' else (total if anchor=='rm' else 0))
            for ch,w in zip(txt,widths):
                self.d.text((cur,y*self.s),ch,font=f,fill=fill,anchor='lm')
                cur+=w+spacing*self.s
            self.svg.append(f'<text x="{x}" y="{y}" font-family="{f.getname()[0]}" font-size="{size}" font-weight="{f.getname()[1]}" fill="{fill}" text-anchor="middle" dominant-baseline="central" letter-spacing="{spacing}">{txt}</text>')
    def png(self,path):
        out=self.img.resize((self.size,self.size),Image.LANCZOS)
        out.save(path)
    def svg_file(self,path):
        body='\n  '.join(self.svg)
        open(path,'w').write(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512" width="512" height="512">\n  {body}\n</svg>\n')

def blend(c1,c2,t):
    a=[int(c1[i:i+2],16) for i in (1,3,5)]; b=[int(c2[i:i+2],16) for i in (1,3,5)]
    return '#%02X%02X%02X'%tuple(int(round(a[i]*(1-t)+b[i]*t)) for i in range(3))

def draw_mark(b,c):
    s=b['slug']
    if s=='afterglow':
        # horizon + tapered sunset bands + road trapezoid with negative center lane
        c.line([(92,208),(420,208)],b['palette']['primary'],9)
        c.poly([(122,196),(390,196),(352,170),(160,170)],b['palette']['accent'])
        c.poly([(172,160),(340,160),(312,132),(200,132)],blend(b['palette']['accent'],b['palette']['primary'],0.28))
        c.poly([(214,122),(298,122),(272,100),(240,100)],b['palette']['primary'])
        c.poly([(232,222),(280,222),(336,312),(176,312)],b['palette']['primary'])
        c.poly([(252,228),(260,228),(274,300),(242,300)],b['palette']['bg'])
        # small arrow chevron above road? keep clean
    elif s=='lakeside':
        # sailboat: mast, main sail, jib, hull; two offset wave bars
        c.line([(254,94),(254,212)],b['palette']['primary'],7)
        c.poly([(244,104),(244,196),(156,196)],b['palette']['primary'])
        c.poly([(264,118),(344,196),(264,196)],b['palette']['accent'])
        c.poly([(146,210),(366,210),(334,244),(178,244)],b['palette']['primary'])
        c.poly([(102,258),(388,258),(408,274),(122,274)],b['palette']['accent'])
        c.poly([(136,288),(402,288),(382,304),(116,304)],b['palette']['primary'])
    elif s=='redrock':
        # two stepped mesa blocks + contour lines (no circles)
        c.poly([(88,286),(88,224),(158,224),(178,192),(256,192),(276,224),(328,224),(344,188),(400,188),(400,286)],b['palette']['secondary'])
        c.poly([(112,310),(112,258),(180,258),(200,232),(284,232),(304,258),(360,258),(378,230),(428,230),(428,310)],b['palette']['accent'])
        c.line([(124,278),(416,278)],b['palette']['primary'],4)
        c.line([(164,262),(358,262)],b['palette']['primary'],4)
        c.line([(146,296),(382,296)],blend(b['palette']['accent'],b['palette']['dark'],0.35),5)
    elif s=='mistlake':
        # offset slanted mist bands + thin reeds
        bands=[(104,138,392,138,416,158,128,158,b['palette']['accent']),
               (128,174,416,174,390,194,102,194,b['palette']['primary']),
               (96,210,386,210,412,230,122,230,b['palette']['accent']),
               (126,246,418,246,392,266,100,266,b['palette']['primary']),
               (106,282,396,282,380,298,118,298,blend(b['palette']['accent'],b['palette']['bg'],0.25))]
        for x0,y0,x1,y1,x2,y2,x3,y3,col in bands:
            c.poly([(x0,y0),(x1,y1),(x2,y2),(x3,y3)],col)
        c.line([(318,108),(318,296)],b['palette']['secondary'],5)
        c.line([(344,132),(344,296)],b['palette']['secondary'],4)
        c.poly([(294,112),(318,132),(300,140)],b['palette']['secondary'])
        c.poly([(344,138),(368,154),(350,164)],b['palette']['secondary'])
    elif s=='pineiron':
        # three stacked geometric pine tiers + copper trunk + iron side checks
        c.poly([(256,92),(304,162),(208,162)],b['palette']['primary'])
        c.poly([(256,142),(324,224),(188,224)],b['palette']['secondary'])
        c.poly([(256,200),(346,288),(166,288)],b['palette']['primary'])
        c.rect(246,288,20,30,b['palette']['accent'])
        c.line([(116,106),(116,306)],b['palette']['accent'],6)
        c.line([(396,106),(396,306)],b['palette']['accent'],6)
        c.line([(116,118),(146,118)],b['palette']['accent'],6)
        c.line([(366,118),(396,118)],b['palette']['accent'],6)
    elif s=='olddock':
        # three mooring posts with angled tops, brass waterline + two wave lines
        c.poly([(138,250),(138,144),(158,124),(178,144),(178,250)],b['palette']['primary'])
        c.poly([(216,250),(216,102),(240,80),(264,102),(264,250)],b['palette']['primary'])
        c.poly([(302,250),(302,166),(320,148),(338,166),(338,250)],b['palette']['primary'])
        c.line([(90,256),(422,256)],b['palette']['accent'],11)
        c.line([(114,282),(360,282)],b['palette']['primary'],5)
        c.line([(160,302),(406,302)],b['palette']['accent'],5)
    elif s=='milepost':
        # clipped milestone slab + big geometric '7' + base line
        c.poly([(156,302),(156,156),(256,94),(356,156),(356,302)],b['palette']['accent'])
        c.poly([(180,286),(180,168),(256,122),(332,168),(332,286)],b['palette']['bg'])
        c.poly([(204,170),(308,170),(308,204),(286,204),(286,188),(204,188)],b['palette']['primary'])
        c.poly([(286,204),(308,204),(254,276),(222,276)],b['palette']['primary'])
        c.line([(184,302),(328,302)],b['palette']['secondary'],6)
    elif s=='beacon':
        # cliff, geometric lighthouse, three honey beams to the right
        c.poly([(124,306),(204,260),(256,278),(308,260),(388,306)],b['palette']['secondary'])
        c.poly([(176,282),(190,164),(236,164),(250,282)],b['palette']['primary'])
        c.poly([(214,96),(266,148),(162,148)],b['palette']['accent'])
        c.rect(182,150,62,18,b['palette']['primary'])
        c.line([(226,148),(226,166)],b['palette']['dark'],4)
        # beams (3 angular trapezoids)
        c.poly([(266,148),(430,114),(430,138),(266,160)],b['palette']['accent'])
        c.poly([(266,166),(444,164),(444,190),(266,180)],blend(b['palette']['accent'],b['palette']['primary'],0.35))
        c.poly([(262,184),(424,212),(416,236),(256,198)],b['palette']['accent'])
        # honeycomb hex outline subtle at left
        hexp=[(118,148),(146,132),(174,148),(174,184),(146,200),(118,184)]
        c.line(hexp+[hexp[0]],b['palette']['secondary'],4)

def make_icon(b):
    c=Canvas(512,2)
    p=b['palette']
    c.rrect(0,0,512,512,84,fill=p['bg'])
    c.rrect(18,18,476,476,68,outline=blend(p['bg'],p['primary'],0.28),width=2.5)
    draw_mark(b,c)
    # divider
    c.line([(126,352),(386,352)],blend(p['bg'],p['accent'],0.75),3)
    # chinese name
    c.text(256,400,b['name_cn'],48,font_cn, p['primary'])
    # english name auto-fit with tracking
    en=b['name_en']
    fnt=font_en
    for sz in (26,25,24,23,22,21,20):
        sp=2.2
        total=sum(ImageDraw.Draw(Image.new('RGB',(1,1))).textlength(ch,font=fnt(sz)) for ch in en)+sp*(len(en)-1)
        if total<=408: break
    c.text(256,448,en,sz,fnt,p['accent'],spacing=sp)
    # small bottom rule / category
    c.text(256,478,b['category'],17,font_cn,p['primary'],anchor='mm') if False else None
    c.line([(196,474),(316,474)],blend(p['bg'],p['primary'],0.30),2)
    c.png(os.path.join(ICON_DIR,b['slug']+'_icon.png'))
    c.svg_file(os.path.join(ICON_DIR,b['slug']+'_icon.svg'))
    # transparent symbol-only mark (for labels/signage)
    cm=Canvas(512,2); draw_mark(b,cm)
    cm.png(os.path.join(ICON_DIR,b['slug']+'_mark.png'))
    cm.svg_file(os.path.join(ICON_DIR,b['slug']+'_mark.svg'))

for b in BRANDS: make_icon(b)

# ---------------- brand manifest ----------------
manifest={'format':'roadlight.tavern.brands.v1','note':'Fictional drinks brands for Lakeside Tavern bottles/labels. Icons in icons/<slug>_icon.png|svg.',
 'brands':[{k:v for k,v in b.items() if k not in ('palette_order',)} for b in BRANDS]}
json.dump(manifest,open(MANIFEST,'w'),indent=1,ensure_ascii=False)

# ---------------- brand sheet ----------------
def wrap_text(draw,text,font,maxw):
    lines=[]; cur=''
    for ch in text:
        if ch=='\n': lines.append(cur); cur=''; continue
        t=cur+ch
        if draw.textlength(t,font=font)>maxw and cur:
            lines.append(cur); cur=ch
        else: cur=t
    if cur: lines.append(cur)
    return lines

W=2360; H=1540
sheet=Image.new('RGB',(W,H),(243,237,225)); d=ImageDraw.Draw(sheet)
# header band
d.rectangle([0,0,W,128],fill=(27,52,54))
d.text((54,64),"湖湾酒馆 · 虚构酒厂品牌图鉴  ·  LAKESIDE TAVERN DRINKS BRANDS",font=font_cn(42),fill=(243,237,225),anchor='lm')
d.text((W-54,64),"ROADLIGHT WORLD  /  STYLIZED BRAND SYSTEM  /  v1",font=font_en(28),fill=(198,170,116),anchor='rm')
cols=4; cw=548; ch=640; gapx=26; gapy=26; x0=(W-(cols*cw+(cols-1)*gapx))//2; y0=160
for i,b in enumerate(BRANDS):
    cx=x0+(i%cols)*(cw+gapx); cy=y0+(i//cols)*(ch+gapy)
    p=b['palette']
    d.rounded_rectangle([cx,cy,cx+cw,cy+ch],radius=22,fill=(251,247,238),outline=(210,199,180),width=2)
    # icon
    icon=Image.open(os.path.join(ICON_DIR,b['slug']+'_icon.png')).convert('RGB').resize((214,214),Image.LANCZOS)
    sheet.paste(icon,(cx+26,cy+26))
    # names/category beside icon
    tx=cx+262
    d.text((tx,cy+36),b['name_cn'],font=font_cn(34),fill=(30,46,46))
    d.text((tx,cy+80),b['name_en'],font=font_en(23),fill=(133,99,55))
    meta1=b['category']
    meta2="EST. "+b['founded']+"  ·  "+b['location']
    yy_m=cy+112
    for ln in wrap_text(d,meta1,font_cn(18,False),cw-288)[:1]:
        d.text((tx,yy_m),ln,font=font_cn(18,False),fill=(84,92,88)); yy_m+=24
    for ln in wrap_text(d,meta2,font_cn(17,False),cw-288)[:2]:
        d.text((tx,yy_m),ln,font=font_cn(17,False),fill=(120,122,114)); yy_m+=22
    # products / story
    yy=cy+252
    d.line([(cx+26,yy-14),(cx+cw-26,yy-14)],fill=(224,214,196),width=2)
    d.text((cx+26,yy),"招牌酒款",font=font_cn(20),fill=(31,79,78))
    yy+=32
    for pr in b['products'][:2]:
        d.text((cx+26,yy),"· "+pr,font=font_cn(18,False),fill=(52,60,58)); yy+=27
    yy+=8
    d.text((cx+26,yy),"品牌故事",font=font_cn(20),fill=(31,79,78)); yy+=30
    for ln in wrap_text(d,b['story'],font_cn(18,False),cw-52)[:6]:
        d.text((cx+26,yy),ln,font=font_cn(18,False),fill=(62,68,64)); yy+=26
    # palette + icon desc
    py=cy+ch-92
    d.line([(cx+26,py-18),(cx+cw-26,py-18)],fill=(224,214,196),width=2)
    for k,col in enumerate(b['palette_order']):
        sx=cx+26+k*54
        d.rounded_rectangle([sx,py,sx+44,py+26],radius=6,fill=col,outline=(180,172,158),width=1)
        d.text((sx+22,py+40),col.upper(),font=font_en(14),fill=(104,102,94),anchor='mm')
    d.text((cx+280,py+8),"图标元素",font=font_cn(18),fill=(31,79,78))
    for k,ln in enumerate(wrap_text(d,b['icon_desc'],font_cn(16,False),cw-306)[:2]):
        d.text((cx+280,py+34+k*23),ln,font=font_cn(16,False),fill=(74,78,72))
# footer
d.text((54,H-42),"设计原则：扁平色块 + 强几何符号 + 线性细节；不使用小圆点、圆形徽章或复杂渐变。图标可直接用于瓶标正面，作为后续酒瓶标签系统的基础。",font=font_cn(20,False),fill=(90,88,78),anchor='lm')
sheet.save(os.path.join(SHEET_DIR,'brand_sheet.png'))
print('brands',len(BRANDS),'icons saved; sheet saved')
