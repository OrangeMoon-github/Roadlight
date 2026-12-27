#!/usr/bin/env python3
"""Hand-painted flat backpack item icons (GTA6 equipment-card inspired) — v2 refined.
Fixes: highlights clipped to object silhouettes, smoother rounded ink outlines & curves, better icon proportions.
Style: rounded slate panel, soft coloured glow, dark ink outline, flat colour fills with hand-painted highlights &
shadows, bold condensed label strip. Render at 4x supersampling."""
import os, math, json
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageChops
ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT=os.path.join(ROOT,'assets/ui/items')
DOC=os.path.join(ROOT,'docs/previews/ui')
os.makedirs(OUT,exist_ok=True); os.makedirs(DOC,exist_ok=True)
F_EN='/System/Library/Fonts/Avenir Next Condensed.ttc'
F_CN='/System/Library/Fonts/Hiragino Sans GB.ttc'
ICON_DIR=os.path.join(ROOT,'assets/art/tavern_brands/icons')
BRANDS=json.load(open(os.path.join(ROOT,'assets/art/tavern_brands/brand_manifest.json')))['brands']
INK='#162128'; INK2='#0c1418'
def hex2rgb(h):
    if isinstance(h,tuple): return h
    h=h.lstrip('#'); return tuple(int(h[i:i+2],16) for i in (0,2,4))
def mix(c1,c2,t):
    a=hex2rgb(c1); b=hex2rgb(c2)
    return tuple(int(round(a[i]*(1-t)+b[i]*t)) for i in range(3))
def light(c,t): return mix(c,'#ffffff',t)
def dark(c,t): return mix(c,'#0b1418',t)
def rgba(c,a=255): return hex2rgb(c)+(a,)

CELL=160
class Card:
    def __init__(self,cols,rows,glow,label,glow_x=0.5,glow_y=0.58,glow_r=0.62):
        self.W=cols*CELL; self.H=rows*CELL
        self.S=4
        self.bar=50 if rows==1 else (60 if rows>=3 else 56)
        self.A=self.H-self.bar
        self.img=Image.new('RGBA',(self.W*self.S,self.H*self.S),(0,0,0,0))
        self.mask=Image.new('L',(self.W*self.S,self.H*self.S),0)
        self.md=ImageDraw.Draw(self.mask)
        self.draw_bg(glow,glow_x,glow_y,glow_r)
        self.d=ImageDraw.Draw(self.img)
        self.label=label
        self.draw_label()
    def P(self,pts): return [(x*self.S,y*self.S) for x,y in pts]
    def draw_bg(self,glow,gx,gy,gr):
        S=self.S; W=self.W*S; H=self.H*S
        mask=Image.new('L',(W,H),0); md=ImageDraw.Draw(mask)
        md.rounded_rectangle([0,0,W-1,H-1],radius=22*S,fill=255)
        grad=Image.new('RGBA',(W,H)); gd=ImageDraw.Draw(grad)
        top=hex2rgb('#3b4849'); bot=hex2rgb('#182326')
        for y in range(H):
            t=y/max(1,H-1)
            c=tuple(int(round(top[i]*(1-t)+bot[i]*t)) for i in range(3))+(255,)
            gd.line([(0,y),(W,y)],fill=c)
        wash=Image.new('RGBA',(W,H),(0,0,0,0)); wd=ImageDraw.Draw(wash)
        wd.ellipse([-W*0.25,-H*0.35,W*0.85,H*0.45],fill=(255,255,255,22))
        grad.alpha_composite(wash.filter(ImageFilter.GaussianBlur(W*0.12)))
        # coloured glow under object (kept soft & generous)
        gl=Image.new('RGBA',(W,H),(0,0,0,0)); gdd=ImageDraw.Draw(gl)
        cx=gx*W; cy=gy*H; rx=W*gr*0.52; ry=H*gr*0.34
        gdd.ellipse([cx-rx,cy-ry,cx+rx,cy+ry],fill=rgba(glow,150))
        gdd.ellipse([cx-rx*0.62,cy-ry*0.56,cx+rx*0.62,cy+ry*0.56],fill=rgba(light(glow,0.25),195))
        grad.alpha_composite(gl.filter(ImageFilter.GaussianBlur(W*0.085)))
        vg=Image.new('RGBA',(W,H),(0,0,0,0)); vd=ImageDraw.Draw(vg)
        vd.rectangle([0,H*0.64,W,H],fill=(8,14,16,92))
        grad.alpha_composite(vg.filter(ImageFilter.GaussianBlur(W*0.08)))
        self.img.paste(grad,(0,0),mask)
    def draw_label(self):
        S=self.S; W=self.W*S; H=self.H*S; bh=self.bar*S; y0=self.A*S
        bar=Image.new('RGBA',(W,bh),(0,0,0,0)); bd=ImageDraw.Draw(bar)
        for y in range(bh):
            bd.line([(0,y),(W,y)],fill=rgba(mix('#202c32','#131b20',y/max(1,bh-1))))
        bd.line([(0,0),(W,0)],fill=rgba('#617476',140),width=max(1,int(1.3*S)))
        fullmask=Image.new('L',(W,H),0); fd=ImageDraw.Draw(fullmask)
        fd.rounded_rectangle([0,0,W-1,H-1],radius=22*S,fill=255)
        self.img.paste(bar,(0,y0),fullmask.crop((0,y0,W,H)))
        d=self.d
        maxw=W-28*S
        sz=48 if bh>=54*S else 38
        if self.W>=400: sz=int(sz*1.18)
        f=ImageFont.truetype(F_EN,sz,index=8)
        while f.getlength(self.label)>maxw and sz>16:
            sz-=2; f=ImageFont.truetype(F_EN,sz,index=8)
        tw=f.getlength(self.label)
        tx=(W-tw)/2; ty=y0+(bh-sz*0.74)/2-sz*0.10
        d.text((tx+3*S,ty+3*S),self.label,font=f,fill=(6,10,12,220))
        d.text((tx,ty),self.label,font=f,fill=rgba('#f6f0df'))
    # ---------- drawing helpers ----------
    def _mark(self,drawfn):
        drawfn(self.md)
    def poly(self,pts,fill,outline=INK,ow=7):
        p=self.P(pts); self.d.polygon(p,fill=rgba(fill)); self.md.polygon(p,fill=255)
        if outline:
            w=max(1,int(round(ow*self.S)))
            self.d.line(p+[p[0]],fill=rgba(outline),width=w,joint='curve')
            for q in p:
                r=w/2
                self.d.ellipse([q[0]-r,q[1]-r,q[0]+r,q[1]+r],fill=rgba(outline))
    def ellipse(self,cx,cy,rx,ry,fill,outline=INK,ow=7):
        box=[(cx-rx)*self.S,(cy-ry)*self.S,(cx+rx)*self.S,(cy+ry)*self.S]
        self.d.ellipse(box,fill=rgba(fill)); self.md.ellipse(box,fill=255)
        if outline:
            self.d.ellipse(box,outline=rgba(outline),width=max(1,int(round(ow*self.S))))
    def rect(self,x,y,w,h,fill,radius=0,outline=INK,ow=7):
        box=[x*self.S,y*self.S,(x+w)*self.S,(y+h)*self.S]
        if radius>0:
            self.d.rounded_rectangle(box,radius=radius*self.S,fill=rgba(fill)); self.md.rounded_rectangle(box,radius=radius*self.S,fill=255)
            if outline:self.d.rounded_rectangle(box,radius=radius*self.S,outline=rgba(outline),width=max(1,int(round(ow*self.S))))
        else:
            self.d.rectangle(box,fill=rgba(fill)); self.md.rectangle(box,fill=255)
            if outline:self.d.rectangle(box,outline=rgba(outline),width=max(1,int(round(ow*self.S))))
    def line(self,pts,color,width=5,round_cap=True):
        p=self.P(pts); w=max(1,int(round(width*self.S)))
        self.d.line(p,fill=rgba(color),width=w,joint='curve')
        if round_cap:
            for q in (p[0],p[-1]):
                r=w/2; self.d.ellipse([q[0]-r,q[1]-r,q[0]+r,q[1]+r],fill=rgba(color))
    def arc(self,cx,cy,rx,ry,a0,a1,color,width=5):
        box=[(cx-rx)*self.S,(cy-ry)*self.S,(cx+rx)*self.S,(cy+ry)*self.S]
        self.d.arc(box,a0,a1,fill=rgba(color),width=max(1,int(round(width*self.S))))
    @staticmethod
    def spline(pts,n=18):
        # Catmull-Rom interpolation through control points for smooth hand-painted curves
        out=[]
        p=[pts[0]]+list(pts)+[pts[-1]]
        for i in range(1,len(p)-2):
            p0,p1,p2,p3=p[i-1],p[i],p[i+1],p[i+2]
            for j in range(n):
                t=j/n; t2=t*t; t3=t2*t
                x=0.5*((2*p1[0])+(-p0[0]+p2[0])*t+(2*p0[0]-5*p1[0]+4*p2[0]-p3[0])*t2+(-p0[0]+3*p1[0]-3*p2[0]+p3[0])*t3)
                y=0.5*((2*p1[1])+(-p0[1]+p2[1])*t+(2*p0[1]-5*p1[1]+4*p2[1]-p3[1])*t2+(-p0[1]+3*p1[1]-3*p2[1]+p3[1])*t3)
                out.append((x,y))
        out.append(pts[-1]); return out
    def curve(self,pts,color,width=5,round_cap=True): self.line(self.spline(pts),color,width,round_cap)
    def glow_fill(self,pts,color,alpha=120,blur=0):
        # soft coloured highlight/shading clipped to the object silhouette drawn so far
        layer=Image.new('RGBA',self.img.size,(0,0,0,0)); ld=ImageDraw.Draw(layer)
        ld.polygon(self.P(pts),fill=rgba(color,alpha))
        if blur>0: layer=layer.filter(ImageFilter.GaussianBlur(blur*self.S))
        a=ImageChops.multiply(layer.getchannel('A'),self.mask); layer.putalpha(a)
        self.img.alpha_composite(layer)
    def highlight(self,pts,alpha=120,blur=0):
        self.glow_fill(pts,'#ffffff',alpha,blur)
    def gloss(self,pts,alpha=170): self.highlight(pts,alpha,0)
    def shade(self,pts,alpha=90,color='#071216'): self.glow_fill(pts,color,alpha,0)
    def shadow(self,cx,cy,rx,ry,alpha=120,blur=5):
        layer=Image.new('RGBA',self.img.size,(0,0,0,0)); ld=ImageDraw.Draw(layer)
        ld.ellipse([(cx-rx)*self.S,(cy-ry)*self.S,(cx+rx)*self.S,(cy+ry)*self.S],fill=(4,9,11,alpha))
        if blur>0: layer=layer.filter(ImageFilter.GaussianBlur(blur*self.S))
        self.img.alpha_composite(layer)
    def save(self,path):
        out=self.img.resize((self.W,self.H),Image.LANCZOS).convert('RGBA')
        out.save(path); return out

# ---------------- existing items ----------------
def icon_oat_bar():
    c=Card(1,2,'#e7b55a','OAT BAR',glow_y=0.62)
    c.shadow(80,232,44,11,150,6)
    # slightly tilted wrapper
    c.poly([(38,72),(114,62),(126,186),(50,198)],'#d8944a',ow=8)
    c.poly([(42,80),(108,72),(120,168),(54,178)],'#e9aa56',None)
    c.shade([(94,68),(116,66),(126,186),(104,190)],85)
    c.poly([(50,186),(124,176),(126,190),(52,200)],'#b56f36',ow=6)
    c.poly([(48,58),(112,48),(112,82),(50,90)],'#9c6534',ow=7)
    for i in range(5):
        c.ellipse(60+i*10,69+i*1.1,3.4,2.6,'#e2b56b',INK,2)
    c.highlight([(48,88),(60,86),(66,176),(54,182)],105)
    c.gloss([(52,102),(58,101),(62,118),(56,120)],150)
    # center cream label band + wheat mark
    c.rect(48,122,66,32,'#5e3a22',radius=3,outline=INK,ow=4)
    c.poly([(74,148),(83,126),(94,148),(88,148),(83,136),(79,148)],'#f4d28c',None)
    c.highlight([(102,88),(113,86),(116,166),(106,170)],65)
    return c.save(os.path.join(OUT,'00.png'))

def icon_canned_veg():
    c=Card(2,2,'#80ceb3','CANNED VEG',glow_y=0.60)
    c.shadow(160,236,92,14,155,7)
    # larger can
    c.poly([(92,64),(228,64),(230,66),(230,224),(92,224)],'#c9d7ce',ow=8)
    c.shade([(94,64),(120,64),(120,224),(94,224)],70)
    c.shade([(204,64),(230,64),(230,224),(204,224)],0)
    c.poly([(196,64),(228,64),(230,224),(198,224)],'#eef4ea',None)
    # top/bottom rims
    c.ellipse(160,64,68,17,'#eef3e6',ow=8)
    c.ellipse(160,64,52,11,'#a9bdb4',ow=4)
    c.ellipse(160,64,34,7,'#c8d7ce',ow=3)
    c.highlight([(146,50),(190,54),(184,62),(146,60)],170)
    c.arc(160,224,69,16,0,180,'#8ea69c',6)
    # label band
    c.rect(96,104,128,78,'#3f8f7a',outline=None)
    c.rect(96,104,128,12,'#f1e4bd',outline=None)
    c.rect(96,170,128,12,'#2c6759',outline=None)
    c.highlight([(108,82),(126,78),(126,208),(108,212)],105)
    c.highlight([(212,84),(216,84),(216,150),(212,150)],150)
    # carrot & peas (bigger)
    c.poly([(118,156),(140,120),(154,128),(138,164)],'#ef8f47',INK,5)
    c.poly([(124,152),(128,142),(140,147),(138,160)],'#f7b26e',None)
    c.poly([(142,120),(160,136),(148,142)],'#6aa65a',INK,4)
    c.ellipse(176,138,13,13,'#a9d074',INK,5)
    c.ellipse(196,154,11,11,'#8dbb63',INK,5)
    c.ellipse(160,156,10,10,'#b9dc86',INK,4)
    c.highlight([(171,131),(177,130),(178,136),(172,137)],170)
    return c.save(os.path.join(OUT,'01.png'))

def icon_lunch_box():
    c=Card(3,2,'#f09764','LUNCH BOX',glow_y=0.62)
    c.shadow(240,246,168,13,165,8)
    # tall open lid behind
    c.poly([(98,74),(390,58),(414,126),(122,148)],'#7b4632',ow=8)
    c.poly([(112,82),(378,68),(394,118),(130,132)],'#9c6046',ow=4)
    c.poly([(118,86),(158,83),(166,112),(136,116)],'#e9b07e',None)
    c.highlight([(166,78),(346,68),(350,78),(174,96)],55)
    c.line([(126,138),(398,122)],'#5a3022',3)
    # deeper body
    c.poly([(74,140),(404,124),(390,230),(92,246)],'#c46a3e',ow=8)
    c.poly([(86,152),(392,137),(378,216),(102,230)],'#f3c28e',ow=4)
    c.shade([(86,152),(392,137),(392,148),(88,163)],68)
    # compartments
    c.poly([(100,162),(210,155),(206,214),(108,222)],'#fff4de',ow=4)
    c.highlight([(120,169),(178,165),(170,194),(126,198)],150)
    c.poly([(220,155),(300,150),(294,210),(216,216)],'#6fa15c',ow=4)
    c.ellipse(244,186,18,15,'#8fc06b',INK,4)
    c.ellipse(272,178,16,13,'#5b8e4f',INK,4)
    c.ellipse(260,200,14,11,'#a8cf72',INK,4)
    c.poly([(310,150),(380,145),(370,206),(304,212)],'#d9533e',ow=4)
    c.ellipse(344,178,25,21,'#f6ead0',INK,4)
    c.ellipse(344,178,13,11,'#f2b546',INK,3)
    c.ellipse(339,173,4,3,'#fff6dd',None)
    c.highlight([(329,166),(335,164),(337,171),(331,173)],150)
    # front face
    c.poly([(92,246),(390,230),(384,256),(94,270)],'#8a482e',ow=8)
    c.line([(136,254),(340,243)],'#f0b078',3)
    c.highlight([(90,144),(108,143),(118,236),(100,240)],65)
    # chopsticks resting at right
    c.line([(376,148),(426,86)],'#5a3524',5)
    c.line([(386,152),(436,92)],'#5a3524',5)
    c.line([(380,146),(424,90)],'#c98f5a',2)
    c.line([(390,150),(434,96)],'#c98f5a',2)
    return c.save(os.path.join(OUT,'02.png'))

def icon_medkit():
    c=Card(2,1,'#ee7674','MEDKIT',glow_y=0.56)
    c.shadow(160,118,92,11,150,5)
    # handle (behind bag)
    c.rect(122,14,76,30,'#b9463f',radius=10,ow=8)
    c.rect(134,22,52,18,'#2f3d40',radius=6,outline=None)
    c.line([(144,18),(176,17)],'#f58d7e',3)
    # bag body
    c.rect(52,40,216,68,'#d65049',radius=15,ow=8)
    c.poly([(68,52),(250,50),(250,68),(68,72)],'#f28a79',None)
    c.poly([(68,86),(252,82),(252,98),(68,102)],'#8f2f2e',None)
    c.highlight([(72,46),(114,44),(112,56),(76,58)],115)
    c.line([(230,48),(236,76)],'#ffd9c8',4)
    # cross
    c.rect(146,48,28,50,'#fff1db',radius=3,ow=4)
    c.rect(124,60,72,26,'#fff1db',radius=3,ow=4)
    c.highlight([(130,62),(140,62),(140,70),(130,70)],200)
    c.line([(72,82),(250,78)],'#7c2628',3)
    return c.save(os.path.join(OUT,'03.png'))

def icon_water():
    c=Card(1,3,'#73bee1','WATER',glow_y=0.60)
    c.shadow(80,414,48,12,150,6)
    # wider, shorter bottle with smooth shoulders
    bx=80
    c.poly([(38,152),(46,124),(56,112),(60,94),(60,78),(100,78),(100,94),(104,112),(114,124),(122,152),(122,386),(38,386)],'#a8dcf1',ow=8)
    c.poly([(45,186),(115,186),(115,378),(45,378)],'#4da6d1',None)
    c.poly([(45,186),(115,186),(115,200),(45,200)],'#7cc4e6',None)
    # cap
    c.rect(55,40,50,46,'#2f6f9c',radius=7,ow=8)
    c.line([(64,50),(64,78)],'#84c8e8',4)
    c.rect(53,82,54,8,'#20516f',radius=2,ow=4)
    c.highlight([(60,45),(72,43),(74,76),(62,78)],130)
    # label band
    c.rect(42,224,76,102,'#e9f4f2',radius=4,ow=5)
    c.rect(46,228,68,15,'#2f86b2',outline=None)
    c.rect(46,308,68,14,'#2f86b2',outline=None)
    c.poly([(80,255),(97,280),(97,295),(80,304),(63,295),(63,280)],'#3d9bc8',INK,4)
    c.poly([(74,272),(80,261),(85,272),(80,280)],'#bfe9fa',None)
    # highlights (auto-clipped)
    c.highlight([(46,128),(58,122),(60,356),(48,360)],115)
    c.line([(112,158),(112,216)],'#e8f8ff',4)
    c.line([(112,332),(112,376)],'#e8f8ff',3)
    return c.save(os.path.join(OUT,'04.png'))

def icon_gravity_gun():
    c=Card(2,2,'#69d8c0','GRAVITY GUN',glow_y=0.62)
    c.shadow(160,232,104,14,155,7)
    # grip
    c.poly([(84,150),(128,132),(158,230),(118,244)],'#d9a85f',ow=8)
    c.poly([(94,158),(112,152),(132,222),(116,228)],'#f1cd8a',None)
    c.line([(106,170),(121,220)],'#9b6d36',4)
    c.highlight([(90,158),(102,154),(114,176),(102,182)],110)
    # trigger guard
    c.curve([(138,166),(154,192),(180,186),(184,164)],'#22343a',8)
    c.curve([(144,168),(158,182),(174,178),(178,164)],'#69d8c0',4)
    # rear housing
    c.poly([(58,92),(164,62),(192,82),(180,154),(96,172),(48,148)],'#3f7b78',ow=8)
    c.poly([(68,98),(158,72),(174,88),(162,106),(84,126),(62,122)],'#6fb9ae',None)
    c.shade([(120,146),(180,132),(180,154),(96,172),(86,158)],85)
    # body
    c.poly([(174,72),(248,56),(280,80),(274,120),(190,140)],'#2f5d5e',ow=8)
    c.poly([(184,82),(244,68),(260,82),(252,102),(190,116)],'#4d938d',None)
    # emitter prongs
    c.poly([(274,60),(308,44),(326,58),(306,84),(282,86)],'#c7d8d1',ow=7)
    c.poly([(274,106),(308,102),(326,118),(306,144),(280,134)],'#c7d8d1',ow=7)
    c.poly([(300,76),(332,62),(344,82),(324,106),(300,114)],'#d7f3e9',ow=6)
    c.poly([(310,78),(332,70),(336,80),(318,92)],'#f0fff9',None)
    # glowing core
    c.ellipse(214,98,17,16,'#8ff7e2',INK,6)
    c.ellipse(214,98,9,9,'#e9fffb',None)
    c.highlight([(209,91),(217,89),(219,95),(211,98)],200)
    # coils
    for i in range(3):
        x=104+i*24
        c.curve([(x,86-i*4),(x+4,96-i*4),(x+8,106-i*4),(x+13,118-i*4)],'#a4e9d9',5)
        c.curve([(x+4,84-i*4),(x+8,94-i*4),(x+12,104-i*4),(x+17,116-i*4)],'#274a4c',3)
    # highlights
    c.gloss([(62,96),(112,82),(114,94),(68,108)],105)
    c.highlight([(138,80),(168,72),(168,84),(142,92)],75)
    c.line([(98,140),(156,126)],'#d6fff7',3)
    c.ellipse(338,86,9,8,'#b8fff2',None)
    c.highlight([(334,80),(342,82),(340,90),(332,88)],170)
    return c.save(os.path.join(OUT,'05.png'))

def icon_hammer():
    c=Card(1,2,'#ffc178','HAMMER',glow_y=0.60)
    c.shadow(80,230,42,11,150,5)
    # wooden handle
    c.poly([(62,74),(86,70),(110,224),(86,230)],'#b9783f',ow=8)
    c.poly([(66,84),(76,82),(98,214),(88,218)],'#dba260',None)
    c.curve([(72,98),(76,130),(82,162),(88,196)],'#f0c48a',4)
    c.poly([(84,194),(108,190),(110,224),(86,230)],'#384447',ow=6)
    c.line([(90,202),(98,220)],'#66777a',3)
    # steel head
    c.poly([(24,48),(122,34),(138,78),(110,88),(102,74),(44,84),(30,74)],'#c3d0d1',ow=8)
    c.poly([(32,54),(106,44),(108,56),(36,64)],'#edf5f4',None)
    c.shade([(56,70),(110,64),(122,82),(60,90)],70,'#526468')
    c.poly([(100,40),(136,50),(130,66),(106,58)],'#9fadb0',ow=5)
    c.highlight([(48,46),(92,40),(92,48),(50,54)],150)
    c.highlight([(36,32),(88,26),(86,34),(38,38)],60)
    return c.save(os.path.join(OUT,'06.png'))

def icon_welder():
    c=Card(2,1,'#f49360','WELDER',glow_y=0.56)
    c.shadow(160,122,96,9,150,5)
    # larger torch tank
    c.rect(34,36,124,60,'#d8ded6',radius=20,ow=8)
    c.rect(34,54,124,16,'#f49360',outline=None)
    c.ellipse(158,66,17,29,'#aebbb8',ow=7)
    c.highlight([(46,43),(120,43),(116,51),(46,51)],180)
    c.shade([(46,86),(142,86),(142,94),(46,94)],70,'#6c7f80')
    # torch body
    c.poly([(158,54),(246,42),(284,58),(274,80),(246,85),(158,88)],'#37464b',ow=8)
    c.poly([(170,58),(240,49),(258,60),(248,70),(172,75)],'#6b8084',None)
    c.highlight([(180,52),(232,45),(234,52),(182,60)],120)
    # nozzle
    c.poly([(274,48),(304,52),(322,64),(306,80),(272,78)],'#8f9ea0',ow=7)
    c.line([(286,62),(306,66)],'#e8f1ee',4)
    # trigger
    c.poly([(202,86),(232,82),(240,106),(216,109)],'#9c5a3b',ow=6)
    # blue flame (smooth teardrop)
    c.poly([(314,64),(330,44),(342,44),(338,62),(348,74),(336,86),(318,80)],'#7fd6ff',INK,5)
    c.poly([(318,65),(327,54),(334,54),(330,66),(336,73),(329,80),(320,76)],'#e8fbff',None)
    c.ellipse(330,62,6,8,'#ffffff',None)
    c.highlight([(154,58),(160,56),(160,82),(154,84)],85)
    return c.save(os.path.join(OUT,'07.png'))

def icon_wire_tool():
    c=Card(1,1,'#95cffa','WIRE TOOL',glow_y=0.56)
    c.shadow(80,116,38,7,140,4)
    # jaws
    c.poly([(34,28),(60,20),(88,62),(70,78)],'#cfd9da',ow=7)
    c.poly([(76,18),(104,22),(100,64),(80,72)],'#aab9be',ow=7)
    c.highlight([(44,28),(58,24),(74,54),(64,60)],150)
    c.line([(62,28),(76,52)],'#70858a',3)
    # handles crossed
    c.poly([(70,74),(92,68),(112,104),(90,110)],'#e3a14d',ow=7)
    c.poly([(58,68),(82,72),(66,110),(40,102)],'#2f79a8',ow=7)
    c.highlight([(48,78),(58,80),(46,98),(40,94)],120)
    c.highlight([(84,78),(90,78),(98,98),(90,100)],95)
    # crimp pivot
    c.rect(65,54,18,18,'#3a474c',radius=4,ow=4)
    # spark
    c.poly([(106,28),(114,44),(130,48),(117,58),(112,74),(102,60),(86,56),(100,46)],'#bfe9ff',INK,4)
    c.poly([(106,39),(111,49),(118,52),(111,56),(108,64),(103,54)],'#ffffff',None)
    return c.save(os.path.join(OUT,'08.png'))

def icon_recipe_book():
    c=Card(1,1,'#eee4ba','RECIPE BOOK',glow_y=0.56)
    c.shadow(80,116,40,7,140,4)
    # back pages
    c.poly([(118,26),(132,32),(136,98),(126,102)],'#fff8e6',ow=6)
    c.line([(124,40),(130,90)],'#b9a57b',2)
    # cover
    c.poly([(28,34),(112,22),(126,94),(46,110)],'#d9ba72',ow=8)
    c.poly([(38,40),(104,30),(114,86),(52,98)],'#f4e6bd',ow=4)
    c.poly([(46,44),(100,36),(105,58),(51,67)],'#2f7a6b',None)
    c.poly([(54,76),(102,69),(104,82),(56,90)],'#c07f45',None)
    c.highlight([(36,42),(44,40),(52,96),(46,98)],110)
    # wheat emblem
    c.curve([(76,44),(75,50),(74,58),(73,66)],'#f6db96',4)
    for i in range(3):
        c.curve([(74,48+i*4),(71,46+i*4),(68,45+i*4)],'#f6db96',3)
        c.curve([(75,48+i*4),(78,46+i*4),(81,45+i*4)],'#f6db96',3)
    # bookmark
    c.poly([(94,92),(108,90),(110,114),(101,107),(92,116)],'#d15a4d',ow=4)
    c.highlight([(98,94),(103,93),(103,104),(98,104)],120)
    return c.save(os.path.join(OUT,'09.png'))

def icon_oat_soup():
    c=Card(2,1,'#f4c473','OAT SOUP',glow_y=0.52)
    cx,cy=136,68; rx,ry=82,35
    c.shadow(cx,cy+ry*.75,rx*.98,10,130,5)
    # bowl
    c.poly([(cx-rx,cy),(cx+rx,cy),(cx+rx*.82,cy+ry),(cx-rx*.82,cy+ry)],'#e3d6b6',ow=7)
    c.shade([(cx+rx*.55,cy),(cx+rx,cy),(cx+rx*.82,cy+ry),(cx+rx*.52,cy+ry)],65,'#8a7d62')
    c.ellipse(cx,cy,rx,ry*.44,'#f0dca8',INK,5)
    c.curve([(cx-36,cy+2),(cx-16,cy+12),(cx+14,cy+12),(cx+34,cy+2)],'#fff3cf',4)
    c.ellipse(cx-22,cy-2,9,5,'#e2bd7d',INK,3)
    c.ellipse(cx+18,cy+5,8,5,'#d9ae6a',INK,3)
    c.ellipse(cx+2,cy-4,7,4,'#eed093',INK,3)
    c.highlight([(cx-rx*.82,cy+ry*.35),(cx-rx*.72,cy+ry*.82),(cx-rx*.58,cy+ry*.82),(cx-rx*.68,cy+ry*.38)],100)
    # spoon
    c.curve([(204,54),(220,44),(238,34),(252,26)],'#b7c3c5',6)
    c.ellipse(252,24,13,9,'#d7e0e0',INK,4)
    c.highlight([(244,20),(254,19),(254,24),(246,25)],170)
    # smooth steam
    c.curve([(102,42),(94,30),(106,22),(98,10)],'#fff4d7',4)
    c.curve([(136,38),(128,26),(140,18),(132,8)],'#fff4d7',4)
    c.curve([(170,42),(162,30),(174,22),(166,10)],'#fff4d7',4)
    return c.save(os.path.join(OUT,'10.png'))

def icon_veg_stew():
    c=Card(2,1,'#8cdb91','VEG STEW',glow_y=0.52)
    cx,cy=158,68; rx,ry=86,36
    c.shadow(cx,cy+ry*.75,rx*.98,10,130,5)
    c.poly([(cx-rx,cy),(cx+rx,cy),(cx+rx*.82,cy+ry),(cx-rx*.82,cy+ry)],'#6f8a65',ow=7)
    c.shade([(cx+rx*.55,cy),(cx+rx,cy),(cx+rx*.82,cy+ry),(cx+rx*.52,cy+ry)],65,'#3a4f3d')
    c.ellipse(cx,cy,rx,ry*.44,'#a8663a',INK,5)
    c.curve([(cx-42,cy-4),(cx-14,cy+8),(cx+16,cy+8),(cx+42,cy-4)],'#c98b5a',3)
    for x,y,col in [(cx-34,cy-4,'#e38a45'),(cx-12,cy+6,'#84b65c'),(cx+12,cy-6,'#e3b45f'),(cx+32,cy+4,'#7aa354'),(cx+2,cy-2,'#d9753f')]:
        c.ellipse(x,y,11,7,col,INK,3)
    c.highlight([(cx-rx*.82,cy+ry*.35),(cx-rx*.72,cy+ry*.82),(cx-rx*.58,cy+ry*.82),(cx-rx*.68,cy+ry*.38)],95)
    c.curve([(120,40),(112,28),(124,20),(116,8)],'#fff4d7',4)
    c.curve([(164,36),(156,24),(168,16),(160,6)],'#fff4d7',4)
    return c.save(os.path.join(OUT,'11.png'))

def icon_hash():
    c=Card(2,1,'#d99572','HASH',glow_y=0.54)
    c.shadow(138,116,86,8,140,4)
    # pan body & rim
    c.poly([(48,56),(226,56),(210,104),(64,104)],'#3d494c',ow=7)
    c.ellipse(137,56,89,20,'#f0c37d',INK,5)
    c.ellipse(137,58,74,14,'#e2a35a',None)
    c.highlight([(72,90),(96,96),(100,100),(66,100)],75)
    # hash pieces + egg
    for x,y,col in [(94,60,'#c7743e'),(118,68,'#8caf5b'),(150,62,'#b85f37'),(184,66,'#e6c076'),(86,52,'#d88b4a')]:
        c.ellipse(x,y,11,6,col,INK,3)
    c.ellipse(146,62,26,13,'#fff3da',INK,4)
    c.ellipse(146,62,10,7,'#f4b63f',INK,3)
    c.highlight([(138,57),(146,55),(148,60),(140,62)],180)
    # pan handle smooth
    c.poly([(224,60),(298,44),(302,62),(226,82)],'#2f393d',ow=7)
    c.line([(240,66),(286,55)],'#6b7b7e',4)
    # steam
    c.curve([(112,38),(104,26),(116,18),(108,8)],'#fff1d3',4)
    c.curve([(168,34),(160,22),(172,14),(164,6)],'#fff1d3',4)
    return c.save(os.path.join(OUT,'12.png'))

def icon_warm_oat():
    c=Card(1,1,'#e7ba67','WARM OAT',glow_y=0.56)
    c.shadow(80,118,40,7,140,4)
    # handle behind mug (smooth thick ring)
    hp=[(102,62),(122,64),(130,78),(126,94),(108,104)]
    c.curve(hp,'#5c4630',15,False)
    c.curve(hp,'#e0d2b6',8,False)
    # mug body
    c.poly([(42,50),(102,50),(98,108),(46,108)],'#d8cbb0',ow=7)
    c.poly([(50,58),(66,58),(68,98),(56,100)],'#f4ecd6',None)
    c.shade([(86,58),(102,50),(98,108),(84,108)],75,'#90846f')
    c.poly([(50,102),(98,102),(100,114),(48,114)],'#a59882',ow=5)
    c.ellipse(72,50,30,9,'#a86a3d',INK,5)
    c.ellipse(72,50,20,5,'#d49a5f',None)
    c.ellipse(64,49,5,2.4,'#f1d59b',INK,2)
    c.ellipse(81,51,5,2.4,'#f1d59b',INK,2)
    # smooth steam
    c.curve([(62,38),(54,28),(66,20),(58,8)],'#fff4d7',4)
    c.curve([(84,36),(76,26),(88,18),(80,8)],'#fff4d7',4)
    return c.save(os.path.join(OUT,'13.png'))

# ---------------- drinks 14..29 ----------------
DRINKS=[
 (14,'beer','#8f4b20','#d08a2c','#c99a4a','#efe7d3','#e09a4a','afterglow','AMBER ALE','#e09a4a'),
 (15,'round','#8f4b20','#dfa63e','#c99a4a','#efe7d3','#e09a4a','afterglow','SUNDOWN WHEAT','#e09a4a'),
 (16,'beer','#2f5e3c','#dcb550','#c9a24a','#efe7d3','#2e7772','lakeside','MIST LAGER','#5fb5a7'),
 (17,'round','#27585a','#dca63a','#c9a24a','#efe7d3','#2e7772','lakeside','DOCKSIDE WHEAT','#5fb5a7'),
 (18,'wine','#234d37','#5c1f27','#b88c45','#efe3cc','#b4543c','redrock','CABERNET','#c0614a'),
 (19,'wine','#55242b','#4b171f','#b88c45','#5a2328','#d9a45b','redrock','SLOPE SHIRAZ','#b4543c'),
 (20,'clear','#c3d0c9','#ddd3a3','#c7a54f','#efece0','#5f897c','mistlake','CHENIN BLANC','#8fb0a0'),
 (21,'wine','#bccbc4','#ddd3a3','#c7a54f','#2b4741','#c9b77a','mistlake','SPARKLING','#8fb0a0'),
 (22,'flask','#2f5e3c','#c9d8cc','#b68a4a','#1e3b30','#c17a45','pineiron','FIR GIN','#c17a45'),
 (23,'round','#27585a','#b96a2a','#b68a4a','#efe5cf','#c17a45','pineiron','PINE SMOKE','#c17a45'),
 (24,'spirit','#213740','#5a2c16','#b68a4a','#1b303c','#b68a4a','olddock','AGED RUM','#b68a4a'),
 (25,'round','#8f4b20','#bb6a1f','#b68a4a','#e6dac3','#b68a4a','olddock','HARBOR WHISKY','#b68a4a'),
 (26,'slim','#8f4b20','#8a3f17','#c79a52','#2a2622','#c79a52','milepost','NO.7 RYE','#c79a52'),
 (27,'spirit','#bccbc4','#a85a1c','#c79a52','#eee3ce','#c79a52','milepost','BOURBON','#c79a52'),
 (28,'round','#8f4b20','#dca63a','#c79a52','#f2e7c9','#d9a441','beacon','WILDFLOWER MEAD','#d9a441'),
 (29,'flask','#bccbc4','#d9a13a','#b68a4a','#352a1f','#d9a441','beacon','BEACON CIDER','#d9a441'),
]
SHAPE_DIM={'wine':(1,3),'beer':(1,2),'flask':(1,2),'clear':(1,3),'slim':(1,2),'round':(1,2),'spirit':(1,3)}
def draw_brand_mark(c,cx,cy,size,slug):
    im=Image.open(os.path.join(ICON_DIR,slug+'_mark.png')).convert('RGBA')
    im=im.crop(im.getbbox())
    mw=size*c.S; mh=mw*im.height/im.width
    if mh>size*c.S: mh=size*c.S; mw=mh*im.width/im.height
    im=im.resize((max(1,int(mw)),max(1,int(mh))),Image.LANCZOS)
    c.img.alpha_composite(im,(int(cx*c.S-mw/2),int(cy*c.S-mh/2)))

def icon_drink(spec):
    kind,shape,glass,liquid,metal,label_bg,label_accent,slug,lbl,glow=spec
    cols,rows=SHAPE_DIM[shape]
    c=Card(cols,rows,glow,lbl,glow_y=0.58,glow_r=0.58)
    W=c.W; A=c.A; cx=W/2
    base_y=A-(34 if rows==3 else 26)
    bw=98 if rows==3 else 84
    bh=min(A-128,288) if rows==3 else min(A-84,178)
    top=base_y-bh
    c.shadow(cx,base_y+3,bw*.68,11,150,6)
    def P(x,y): return (cx+x*bw, base_y-y*bh)
    ow=8
    def smooth_bottle(profile):
        pts=[]
        for i in range(len(profile)):
            pts.append(profile[i])
        # profile already ordered clockwise/bottom-left->...; use as polygon
        return pts
    if shape=='wine':
        prof=[P(-.44,0),P(.44,0),P(.51,.035),P(.51,.48),P(.48,.57),P(.36,.65),P(.20,.73),P(.14,.80),P(.14,.93),P(.20,.955),P(.20,1.0),P(-.20,1.0),P(-.20,.955),P(-.14,.93),P(-.14,.80),P(-.20,.73),P(-.36,.65),P(-.48,.57),P(-.51,.48),P(-.51,.035)]
        c.poly(prof,glass,ow=ow)
        c.poly([P(-.43,.08),P(.43,.08),P(.43,.50),P(-.43,.50)],liquid,None)
        c.poly([P(-.43,.50),P(.43,.50),P(.42,.53),P(-.42,.53)],light(liquid,.25),None)
        # glass gloss (clipped to body before label)
        c.gloss([P(-.44,.46),P(-.36,.50),P(-.38,.14),P(-.45,.12)],125)
        c.gloss([P(.38,.46),P(.46,.44),P(.45,.13),P(.38,.14)],55)
        # label
        c.poly([P(-.37,.17),P(.37,.17),P(.37,.49),P(-.37,.49)],label_bg,INK,5)
        c.rect(cx-bw*.33,base_y-bh*.475,bw*.66,4,label_accent,outline=None)
        c.rect(cx-bw*.33,base_y-bh*.20,bw*.66,4,label_accent,outline=None)
        draw_brand_mark(c,cx,base_y-bh*.365,bw*.40,slug)
        # foil + cork
        c.poly([P(-.19,.84),P(.19,.84),P(.19,.94),P(-.19,.94)],metal,INK,4)
        c.poly([P(-.15,.94),P(.15,.94),P(.15,1.03),P(-.15,1.03)],'#b98a55',INK,4)
        c.line([(cx-bw*.11,base_y-bh*.975),(cx-bw*.11,base_y-bh*.89)],'#f3d79b',3)
    elif shape=='beer':
        prof=[P(-.43,0),P(.43,0),P(.50,.09),P(.50,.48),P(.45,.59),P(.30,.69),P(.16,.75),P(.14,.82),P(.14,.93),P(.19,.96),P(.19,1.0),P(-.19,1.0),P(-.19,.96),P(-.14,.93),P(-.14,.82),P(-.16,.75),P(-.30,.69),P(-.45,.59),P(-.50,.48),P(-.50,.09)]
        c.poly(prof,glass,ow=ow)
        c.poly([P(-.42,.09),P(.42,.09),P(.44,.49),P(-.44,.49)],liquid,None)
        c.poly([P(-.42,.49),P(.42,.49),P(.40,.53),P(-.40,.53)],light(liquid,.28),None)
        c.gloss([P(-.43,.46),P(-.35,.50),P(-.37,.14),P(-.44,.12)],125)
        c.poly([P(-.35,.16),P(.35,.16),P(.35,.50),P(-.35,.50)],label_bg,INK,5)
        c.rect(cx-bw*.31,base_y-bh*.48,bw*.62,4,label_accent,outline=None)
        c.rect(cx-bw*.31,base_y-bh*.205,bw*.62,4,label_accent,outline=None)
        draw_brand_mark(c,cx,base_y-bh*.37,bw*.38,slug)
        c.poly([P(-.17,.86),P(.17,.86),P(.17,.96),P(-.17,.96)],metal,INK,4)
        c.poly([P(-.14,.99),P(.14,.99),P(.10,1.045),P(-.10,1.045)],metal,INK,4)
        c.line([(cx-bw*.10,base_y-bh*.995),(cx-bw*.10,base_y-bh*.875)],'#f3d79b',3)
    elif shape=='flask':
        prof=[P(-.37,0),P(.37,0),P(.50,.09),P(.54,.28),P(.48,.49),P(.30,.62),P(.18,.68),P(.15,.76),P(.15,.90),P(.19,.94),P(.19,1.0),P(-.19,1.0),P(-.19,.94),P(-.15,.90),P(-.15,.76),P(-.18,.68),P(-.30,.62),P(-.48,.49),P(-.54,.28),P(-.50,.09)]
        c.poly(prof,glass,ow=ow)
        c.poly([P(-.44,.09),P(.44,.09),P(.48,.28),P(.42,.46),P(-.42,.46),P(-.48,.28)],liquid,None)
        c.poly([P(-.42,.44),P(.42,.44),P(.40,.48),P(-.40,.48)],light(liquid,.22),None)
        c.gloss([P(-.46,.42),P(-.38,.44),P(-.36,.14),P(-.44,.12)],125)
        c.poly([P(-.40,.13),P(.40,.13),P(.38,.42),P(-.38,.42)],label_bg,INK,5)
        c.rect(cx-bw*.36,base_y-bh*.40,bw*.72,3.5,label_accent,outline=None)
        c.rect(cx-bw*.36,base_y-bh*.17,bw*.72,3.5,label_accent,outline=None)
        draw_brand_mark(c,cx,base_y-bh*.285,bw*.38,slug)
        c.rect(cx-bw*.16,base_y-bh*.81,bw*.32,bh*.026,metal,radius=2,ow=3)
        c.poly([P(-.14,.93),P(.14,.93),P(.14,1.02),P(-.14,1.02)],'#b98a55',INK,4)
    elif shape=='clear':
        prof=[P(-.42,0),P(.42,0),P(.49,.035),P(.49,.46),P(.46,.55),P(.35,.63),P(.20,.71),P(.14,.78),P(.14,.92),P(.19,.95),P(.19,1.0),P(-.19,1.0),P(-.19,.95),P(-.14,.92),P(-.14,.78),P(-.20,.71),P(-.35,.63),P(-.46,.55),P(-.49,.46),P(-.49,.035)]
        c.poly(prof,glass,ow=ow)
        c.poly([P(-.42,.08),P(.42,.08),P(.42,.48),P(-.42,.48)],liquid,None)
        c.poly([P(-.42,.48),P(.42,.48),P(.40,.52),P(-.40,.52)],'#f4efd5',None)
        c.gloss([P(-.43,.45),P(-.35,.48),P(-.37,.14),P(-.44,.12)],125)
        c.poly([P(-.36,.15),P(.36,.15),P(.36,.46),P(-.36,.46)],label_bg,INK,5)
        c.rect(cx-bw*.32,base_y-bh*.445,bw*.64,4,label_accent,outline=None)
        c.rect(cx-bw*.32,base_y-bh*.195,bw*.64,4,label_accent,outline=None)
        draw_brand_mark(c,cx,base_y-bh*.335,bw*.38,slug)
        c.poly([P(-.17,.84),P(.17,.84),P(.17,.94),P(-.17,.94)],metal,INK,4)
        c.poly([P(-.14,.95),P(.14,.95),P(.14,1.03),P(-.14,1.03)],metal,INK,4)
        c.line([(cx-bw*.10,base_y-bh*.985),(cx-bw*.10,base_y-bh*.875)],'#f3d79b',3)
    elif shape=='slim':
        prof=[P(-.37,0),P(.37,0),P(.44,.08),P(.44,.50),P(.38,.60),P(.22,.70),P(.15,.78),P(.14,.86),P(.14,.94),P(.19,.97),P(.19,1.0),P(-.19,1.0),P(-.19,.97),P(-.14,.94),P(-.14,.86),P(-.15,.78),P(-.22,.70),P(-.38,.60),P(-.44,.50),P(-.44,.08)]
        c.poly(prof,glass,ow=ow)
        c.poly([P(-.35,.09),P(.35,.09),P(.36,.52),P(-.36,.52)],liquid,None)
        c.poly([P(-.35,.52),P(.35,.52),P(.34,.55),P(-.34,.55)],light(liquid,.25),None)
        c.gloss([P(-.38,.49),P(-.31,.51),P(-.33,.14),P(-.40,.12)],125)
        c.poly([P(-.31,.16),P(.31,.16),P(.31,.50),P(-.31,.50)],label_bg,INK,5)
        c.rect(cx-bw*.27,base_y-bh*.475,bw*.54,3.5,label_accent,outline=None)
        c.rect(cx-bw*.27,base_y-bh*.19,bw*.54,3.5,label_accent,outline=None)
        draw_brand_mark(c,cx,base_y-bh*.36,bw*.34,slug)
        c.poly([P(-.17,.85),P(.17,.85),P(.17,.95),P(-.17,.95)],metal,INK,4)
        c.poly([P(-.14,.96),P(.14,.96),P(.14,1.03),P(-.14,1.03)],'#b98a55',INK,4)
    elif shape=='round':
        prof=[P(-.43,0),P(.43,0),P(.51,.08),P(.51,.42),P(.46,.54),P(.28,.65),P(.16,.72),P(.14,.80),P(.14,.92),P(.19,.95),P(.19,1.0),P(-.19,1.0),P(-.19,.95),P(-.14,.92),P(-.14,.80),P(-.16,.72),P(-.28,.65),P(-.46,.54),P(-.51,.42),P(-.51,.08)]
        c.poly(prof,glass,ow=ow)
        c.poly([P(-.43,.09),P(.43,.09),P(.45,.43),P(.40,.52),P(-.40,.52),P(-.45,.43)],liquid,None)
        c.poly([P(-.43,.47),P(.43,.47),P(.40,.52),P(-.40,.52)],light(liquid,.22),None)
        c.gloss([P(-.44,.45),P(-.36,.48),P(-.38,.14),P(-.45,.12)],125)
        c.poly([P(-.37,.14),P(.37,.14),P(.35,.47),P(-.35,.47)],label_bg,INK,5)
        c.rect(cx-bw*.32,base_y-bh*.42,bw*.64,4,label_accent,outline=None)
        c.rect(cx-bw*.32,base_y-bh*.185,bw*.64,4,label_accent,outline=None)
        draw_brand_mark(c,cx,base_y-bh*.30,bw*.38,slug)
        c.poly([P(-.17,.78),P(.17,.78),P(.17,.90),P(-.17,.90)],metal,INK,4)
        c.poly([P(-.14,.91),P(.14,.91),P(.12,.99),P(-.12,.99)],'#b98a55',INK,4)
    elif shape=='spirit':
        body_top=base_y-bh*.58
        # body (square shoulders slightly rounded)
        c.poly([(cx-bw*.44,base_y),(cx-bw*.46,body_top+8),(cx-bw*.40,body_top),(cx+bw*.40,body_top),(cx+bw*.46,body_top+8),(cx+bw*.44,base_y)],glass,ow=ow)
        c.poly([(cx-bw*.35,body_top+bh*.22),(cx+bw*.35,body_top+bh*.22),(cx+bw*.36,body_top+bh*.50),(cx-bw*.36,body_top+bh*.50)],liquid,None)
        c.line([(cx-bw*.34,body_top+bh*.22),(cx+bw*.34,body_top+bh*.22)],light(liquid,.25),4)
        c.gloss([(cx-bw*.42,body_top+bh*.10),(cx-bw*.34,body_top+bh*.14),(cx-bw*.34,body_top+bh*.52),(cx-bw*.42,body_top+bh*.46)],120)
        # shoulder + neck
        c.poly([(cx-bw*.32,body_top+3),(cx+bw*.32,body_top+3),(cx+bw*.13,body_top-bh*.10),(cx-bw*.13,body_top-bh*.10)],glass,ow=ow-1)
        c.gloss([(cx-bw*.25,body_top),(cx-bw*.14,body_top),(cx-bw*.10,body_top-bh*.08),(cx-bw*.19,body_top-bh*.08)],90)
        c.rect(cx-bw*.13,body_top-bh*.28,bw*.26,bh*.20,glass,outline=INK,ow=6)
        c.rect(cx-bw*.15,body_top-bh*.33,bw*.30,bh*.048,metal,radius=3,ow=4)
        c.rect(cx-bw*.12,body_top-bh*.375,bw*.24,bh*.045,'#b98a55',radius=2,ow=4)
        # label
        c.rect(cx-bw*.30,body_top+bh*.13,bw*.60,bh*.31,label_bg,radius=3,ow=5)
        c.rect(cx-bw*.28,body_top+bh*.39,bw*.56,3.5,label_accent,outline=None)
        c.rect(cx-bw*.28,body_top+bh*.16,bw*.56,3.5,label_accent,outline=None)
        draw_brand_mark(c,cx,body_top+bh*.275,bw*.30,slug)
    return c.save(os.path.join(OUT,'%02d.png'%kind))

ICON_FUNCS=[icon_oat_bar,icon_canned_veg,icon_lunch_box,icon_medkit,icon_water,icon_gravity_gun,icon_hammer,icon_welder,icon_wire_tool,icon_recipe_book,icon_oat_soup,icon_veg_stew,icon_hash,icon_warm_oat]
icons=[]
for k,fn in enumerate(ICON_FUNCS):
    im=fn(); icons.append((k,fn.__name__,im))
for spec in DRINKS:
    im=icon_drink(spec); icons.append((spec[0],spec[8],im))
print('icons',len(icons))
# contact sheet
cols=6; rows=(len(icons)+cols-1)//cols; cw=255; ch=300; gap=18; head=96
SW=cols*cw+(cols+1)*gap; SH=head+rows*ch+(rows+1)*gap
sheet=Image.new('RGB',(SW,SH),(22,31,35)); sd=ImageDraw.Draw(sheet)
sd.rectangle([0,0,SW,head],fill=(15,22,26))
sd.text((44,head//2),"ROADLIGHT · 背包物品手绘图标",font=ImageFont.truetype(F_CN,32,index=2),fill=(246,240,223),anchor='lm')
sd.text((SW-44,head//2),"HAND-PAINTED ITEM ICONS  /  30 ITEMS",font=ImageFont.truetype(F_EN,28,index=2),fill=(137,190,180),anchor='rm')
f_cn=ImageFont.truetype(F_CN,22,index=2)
names=["燕麦棒","蔬菜罐头","旅行便当","急救包","饮用水","重力枪","小锤","维修焊枪","接线器","野营食谱","燕麦浓汤","蔬菜炖饭","杂烩","热麦饮",
"余晖琥珀艾尔","蜂蜜小麦啤酒","湖湾晨雾拉格","码头小麦啤","红岩赤霞珠","坡地设拉子","雾湖白诗南","晨雾起泡","冷杉金酒","松烟利口酒","桶陈朗姆","港湾威士忌","7号黑麦威士忌","公路波本","荆条花蜂蜜酒","灯塔山苹果酒"]
for i,(k,slug,im) in enumerate(icons):
    cx=gap+(i%cols)*(cw+gap); cy=head+gap+(i//cols)*(ch+gap)
    sd.rounded_rectangle([cx,cy,cx+cw,cy+ch],radius=14,fill=(31,42,47),outline=(58,74,78),width=2)
    s=min(190/im.width,205/im.height); tw=int(im.width*s); th=int(im.height*s)
    th_im=im.convert('RGB').resize((tw,th),Image.LANCZOS)
    sheet.paste(th_im,(cx+(cw-tw)//2,cy+16+(205-th)//2))
    sd.text((cx+18,cy+236),f"{k:02d}  {names[i]}",font=f_cn,fill=(238,231,214))
    sd.text((cx+18,cy+266),slug.upper(),font=ImageFont.truetype(F_EN,22,index=0),fill=(137,190,180))
sheet.save(os.path.join(DOC,'backpack_items_sheet.png'))
json.dump({'format':'roadlight.items.icons.v2','cell':CELL,'items':[{'kind':k,'file':'%02d.png'%k,'name':names[k]} for k,_,_ in icons]},open(os.path.join(OUT,'manifest.json'),'w'),indent=1,ensure_ascii=False)
print('sheet saved',sheet.size)
