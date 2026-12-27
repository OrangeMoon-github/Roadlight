#!/usr/bin/env python3
"""Derived visual assets for the open-world map:
- high-res terrain normal map (from baked world heightfield)
- biome weight texture (lush pasture / tussock / rock-scree / snow)
- signed shore-mask texture for lakes and rivers (0.5 = waterline)
- river centerlines with water surface heights + lake bounding boxes -> world json
- high-resolution town ground textures (streets, plaza, fields, yards, gravel pads)
Run after bake_game_map.py: python3 docs/design/bake_environment.py
"""
import json, math, os
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, distance_transform_edt, zoom

HERE=os.path.dirname(os.path.abspath(__file__))
ROOT=os.path.abspath(os.path.join(HERE,'..','..'))
OUT=os.path.join(ROOT,'data','map')
META=json.load(open(os.path.join(OUT,'nz_south_world.json'),encoding='utf-8'))
GW=META['grid']['w']; GH=META['grid']['h']
MINX=META['world']['min_x']; MAXX=META['world']['max_x']
MINZ=META['world']['min_z']; MAXZ=META['world']['max_z']
WM=MAXX-MINX; HM=MAXZ-MINZ
HEIGHT=np.frombuffer(open(os.path.join(OUT,'nz_south_height.bin'),'rb').read(),dtype='<f4').reshape(GH,GW).astype(np.float64)
ALBEDO=np.array(Image.open(os.path.join(OUT,'nz_south_albedo.png')).convert('RGB'),dtype=np.float32)/255.0
WATER_MASK=np.array(Image.open(os.path.join(OUT,'nz_south_water.png')).convert('RGBA'))
LAKE_LEVELS={l['id']:float(l['level']) for l in META['water']['lakes']}
TARN=META['water']['tarn']
SEA_LEVEL=float(META['water']['sea_level'])

def smoothstep(a,b,x):
    t=np.clip((x-a)/(b-a),0.0,1.0)
    return t*t*(3.0-2.0*t)

def w2p(wx,wz):
    return ((wx-MINX)/WM*GW, (wz-MINZ)/HM*GH)
def p2w_xy(ix,iz):
    return MINX+(ix+0.5)/GW*WM, MINZ+(iz+0.5)/GH*HM

def height_at_world(x,z):
    fx=np.clip((x-MINX)/WM*(GW-1),0,GW-1.001); fz=np.clip((z-MINZ)/HM*(GH-1),0,GH-1.001)
    ix=fx.astype(int); iz=fz.astype(int); tx=fx-ix; tz=fz-iz
    return (HEIGHT[iz,ix]*(1-tx)+HEIGHT[iz,ix+1]*tx)*(1-tz)+(HEIGHT[iz+1,ix]*(1-tx)+HEIGHT[iz+1,ix+1]*tx)*tz

# ============================================================
# 1) normal map (world-space normal, x east / y up / z south)
# ============================================================
def bake_normal():
    dx=WM/(GW-1); dz=HM/(GH-1)
    # Sobel-ish central differences; light denoise to keep ridge crisp without pixel noise
    gy,gx=np.gradient(gaussian_filter(HEIGHT,0.55))
    nx=-gx/(dx/dx)  # dh/dx already per metre
    nz=-gy/(dz/dz)
    nx=-gx; nz=-gy
    # slight exaggeration for readable mid/far relief
    nx*=1.25; nz*=1.25
    ln=np.sqrt(nx*nx+1.0+nz*nz)
    n=np.stack([nx/ln,(1.0/ln),nz/ln],axis=-1)
    rgb=np.clip((n*0.5+0.5)*255.0,0,255).astype(np.uint8)
    Image.fromarray(rgb,'RGB').save(os.path.join(OUT,'nz_south_normal.png'))
    print('normal map saved')

# ============================================================
# 2) biome weights  RGBA = grass(lush) / tussock / rock-scree / snow
# ============================================================
def bake_biomes():
    R,G,B=ALBEDO[...,0],ALBEDO[...,1],ALBEDO[...,2]
    lum=R*0.299+G*0.587+B*0.114
    gy,gx=np.gradient(HEIGHT)
    slope=np.sqrt((gx/(WM/(GW-1)))**2+(gy/(HM/(GH-1)))**2)
    # world position fields
    xs=np.linspace(MINX,MAXX,GW); zs=np.linspace(MINZ,MAXZ,GH)
    X,Z=np.meshgrid(xs,zs)
    # deterministic organic noise fields (PIL bilinear filtered random fields)
    def noise_field(seed,scale_px):
        rng=np.random.default_rng(seed)
        gh=max(2,int(GH/scale_px)+2); gw=max(2,int(GW/scale_px)+2)
        g=rng.random((gh,gw)).astype(np.float32)
        lay=zoom(g,(GH/gh,GW/gw),order=3)[:GH,:GW]
        return lay
    n_mid=gaussian_filter(noise_field(301,140),8)
    n_small=gaussian_filter(noise_field(302,34),3)
    # albedo colour cues
    green_dom=G-(R*0.5+B*0.5)
    warm=R-B
    # snow: bright/cool alpine albedo + high world elevation
    snow_alb=smoothstep(0.58,0.82,lum)*smoothstep(-0.08,0.08,B-G*0.35)
    snow_h=smoothstep(300.0,520.0,HEIGHT+(n_mid-0.5)*170)
    snow=np.clip(snow_h*1.15+snow_alb*0.85,0,1)
    snow*=1.0 - smoothstep(0.72,1.45,slope)*0.65
    snow*=smoothstep(0.18,0.42,lum)
    # rock / scree: steep slopes, grey low-saturation, high alpine
    sat=np.clip((np.maximum(np.maximum(R,G),B)-np.minimum(np.minimum(R,G),B))/(np.maximum(lum,0.05)),0,1)
    grey=1.0-sat
    rock=(smoothstep(0.60,1.10,slope)*0.85+smoothstep(0.45,0.75,grey)*0.50+smoothstep(300.0,470.0,HEIGHT)*0.35)
    rock*=smoothstep(0.16,0.34,grey+0.08*smoothstep(180.0,360.0,HEIGHT))
    rock*= (1.0-snow*0.85)
    # tussock: warm golden/olive dry albedo in east basin / high dry slopes
    tuss_alb=smoothstep(-0.01,0.10,R-G)+smoothstep(0.16,0.32,warm)*0.7
    east=smoothstep(600.0,2200.0,X+(n_mid-0.5)*900.0)*smoothstep(-500.0,600.0,Z+(n_small-0.5)*600.0)
    tuss=np.clip(tuss_alb*0.9+east*0.35,0,1)
    tuss*= (1.0-rock*0.9)*(1.0-snow)
    # grass = remaining lowland / forest
    grass=np.clip(1.0-rock-tuss-snow,0.0,1.0)
    # add organic boundary perturbation before blur
    w=np.stack([grass,tuss,rock,snow],axis=-1)
    w+= (n_small[...,None]-0.5)*np.array([0.14,0.16,0.10,0.06],dtype=np.float32)
    w=np.clip(w,0,1)
    # keep snow pure white on peaks even if neighbour perturbation
    s=w.sum(axis=-1,keepdims=True); s=np.where(s<1e-4,1e-4,s)
    w/=s
    for c in range(4):
        w[...,c]=gaussian_filter(w[...,c],1.6)
    s=w.sum(axis=-1,keepdims=True); s=np.where(s<1e-4,1e-4,s); w/=s
    rr=np.clip(w*255,0,255).astype(np.uint8)
    Image.fromarray(rr,'RGBA').save(os.path.join(OUT,'nz_south_biomes.png'))
    prev=np.stack([np.clip(w[...,0]+w[...,3],0,1)*1.0, np.clip(w[...,0]+w[...,1]*0.85+w[...,3]*0.9,0,1), np.clip(w[...,0]*0.5+w[...,1]*0.55+w[...,2]*0.8+w[...,3]*0.95,0,1)],axis=-1)
    Image.fromarray((np.clip(prev,0,1)*255).astype(np.uint8),'RGB').save('/tmp/biomes_preview.png')
    print('biomes saved')

# ============================================================
# 3) water masks, signed shore texture, river centerlines
# ============================================================
def bake_water():
    sea=WATER_MASK[...,0]>128
    waka=WATER_MASK[...,1]>128
    glacier=WATER_MASK[...,2]>128
    mist=WATER_MASK[...,3]>128
    # tarn from metadata circle; use its actual carved valley floor height
    tx,tz=TARN['x'],TARN['z']; tr=float(TARN['radius'])
    TARN['level']=round(float(height_at_world(tx,tz))+0.62,3)
    if tr>130.0:
        tr=round(tr*0.78,2)
        TARN['radius']=tr
    ix,iz=w2p(tx,tz); cy,cx=iz,ix
    yy,xx=np.mgrid[0:GH,0:GW]
    wx=MINX+(xx+0.5)/GW*WM; wz=MINZ+(yy+0.5)/GH*HM
    tarn=(np.hypot(wx-tx,wz-tz)<tr*0.94)
    pxm_x=WM/GW; pxm_z=HM/GH; pxm=(pxm_x+pxm_z)*0.5
    BAND=90.0
    def sdf_field(mask,band=BAND):
        # smooth the binary lake mask before computing distance so the SDF rim has no
        # 10 m pixel staircase; the water shader only uses it as a broad region clip and
        # lets the actual terrain height contour define the visible shoreline.
        soft=gaussian_filter(mask.astype(np.float32),2.2)>0.5
        inside=distance_transform_edt(soft).astype(np.float32)*pxm
        outside=distance_transform_edt(~soft).astype(np.float32)*pxm
        sdf=inside-outside # >0 inside water, <0 on land
        v=np.clip(0.5+sdf/(2.0*band),0.0,1.0)
        v=gaussian_filter(v,1.0).astype(np.float32)
        return v,sdf
    vw,sw=sdf_field(waka); vg,sg=sdf_field(glacier); vm,sm=sdf_field(mist)
    # river channel mask from distance to river centerlines (we compute dense lines below first)
    # --- dense rivers with surface heights from baked heightfield ---
    rivers_out=[]
    for r in META['water']['rivers']:
        if 'ys' in r and 'flow' in r and 'half_width' in r:
            rivers_out.append(r)
            continue
        pts=np.array(r['pts'],dtype=np.float64)
        # smooth/resample coarse control points using Catmull-Rom-ish hermite via scipy? simple dense linear + gaussian smoothing
        seg=np.hypot(np.diff(pts[:,0]),np.diff(pts[:,1])); arc=np.concatenate([[0.0],np.cumsum(seg)])
        s=np.arange(0.0,arc[-1]+1.0,10.0)
        xs=np.interp(s,arc,pts[:,0]); zs=np.interp(s,arc,pts[:,1])
        # smooth the centerline for natural bends (gaussian)
        xs=gaussian_filter(xs,2.2); zs=gaussian_filter(zs,2.2)
        hs=height_at_world(xs,zs)
        # water surface ~ 0.67 m above carved riverbed; median removes tiny noise, then smooth
        ys=gaussian_filter(hs+0.62,3.0)
        # keep gently downstream (non increasing where source is high): tiny smoothing already handles
        flow=np.array([xs[-1]-xs[0],zs[-1]-zs[0]]); fl=np.hypot(*flow); flow=flow/max(fl,1e-6)
        # channel widths vary like the design channel
        print('river',r['id'],'len',round(arc[-1]),'y',round(float(ys[0]),1),'->',round(float(ys[-1]),1))
        rivers_out.append({
            'id':r['id'],
            'pts':[[round(float(xs[i]),2),round(float(zs[i]),2)] for i in range(len(xs))],
            'ys':[round(float(ys[i]),3) for i in range(len(xs))],
            'half_width':max(90.0,float(r['widths'][0])*2.6),
            'flow':[round(float(flow[0]),4),round(float(flow[1]),4)],
        })
    # river sdf from dense centerlines
    from scipy.spatial import cKDTree
    samples=[]; widths=[]
    for r in rivers_out:
        p=np.array(r['pts'],dtype=np.float64)
        # sample at 20m with channel half-width estimated from carved channel (62.5 m * .9~1.05)
        s=np.arange(0,len(p),2)
        samples.append(p[s]); widths.append(np.full(len(s),62.0))
    samp=np.concatenate(samples,axis=0); wid=np.concatenate(widths)
    tree=cKDTree(samp)
    grid_pts=np.stack([wx.ravel(),wz.ravel()],axis=-1)
    dist,idx=tree.query(grid_pts,workers=-1)
    dist=dist.reshape(GH,GW); wloc=wid[idx].reshape(GH,GW)
    sdf_r=wloc-dist
    vr=np.clip(0.5+sdf_r/(2.0*BAND),0.0,1.0).astype(np.float32)
    # tarn sdf for terrain shore detection (use as max of lake band? we keep shore texture 4 ch waka/glacier/mist/river)
    shore=np.stack([vw,vg,vm,vr],axis=-1)
    Image.fromarray(np.clip(shore*255,0,255).astype(np.uint8),'RGBA').save(os.path.join(OUT,'nz_south_shore.png'))
    # preview
    prev=np.stack([np.clip(vw+vr*0.4,0,1),np.clip(vg+vr*0.4,0,1),np.clip(vm,0,1)],axis=-1)
    Image.fromarray((prev*255).astype(np.uint8),'RGB').save('/tmp/shore_preview.png')
    # lake bboxes (world, padded)
    bboxes={}
    for name,mask,pad in [('waka',waka,140.0),('glacier',glacier,140.0),('mist',mist,140.0)]:
        ys,xs_=np.where(mask)
        x0=MINX+(xs_.min()/GW)*WM-pad; x1=MINX+(xs_.max()/GW)*WM+pad
        z0=MINZ+(ys.min()/GH)*HM-pad; z1=MINZ+(ys.max()/GH)*HM+pad
        bboxes[name]=[round(float(x0),1),round(float(x1),1),round(float(z0),1),round(float(z1),1)]
    for l in META['water']['lakes']:
        if l['id'] in bboxes: l['bbox']=bboxes[l['id']]
    # tarn bbox
    TARN['plane_radius']=round(tr*3.0,1)
    META['water']['rivers']=rivers_out
    META['shore_file']='nz_south_shore.png'
    META['normal_file']='nz_south_normal.png'
    META['biomes_file']='nz_south_biomes.png'
    # extract lake levels here for shader use (unchanged values)
    print('shore + rivers saved',bboxes)

# ============================================================
# 4) town ground textures
# ============================================================
TOWN_SIZE_W=360.0; TOWN_SIZE_D=300.0
TEX_W=2048; TEX_H=1707

def make_noise(h,w,seed,cell=120.0,octaves=4):
    rng=np.random.default_rng(seed)
    total=np.zeros((h,w),dtype=np.float32); norm=0.0; amp=1.0; cp=cell
    for o in range(octaves):
        gh=max(2,int(h/cp)+2); gw=max(2,int(w/cp)+2)
        g=rng.random((gh,gw)).astype(np.float32)
        lay=zoom(g,(h/gh,w/gw),order=3)[:h,:w]
        total+=lay*amp; norm+=amp; amp*=0.5; cp=max(2.0,cp*0.48)
    return total/norm

def town_texture(town, towns_index):
    W,H=TEX_W,TEX_H
    ss=2; W2,H2=W*ss,H*ss
    ax=0.0 if town['id']=='lakeside' else float(town['main_x'])
    cx,cz=float(town['x']),float(town['z']); main_z=float(town['main_z'])
    x0=cx-TOWN_SIZE_W/2; x1=cx+TOWN_SIZE_W/2; z0=cz-TOWN_SIZE_D/2; z1=cz+TOWN_SIZE_D/2
    def px(lx,ly,scale=1.0):
        wx=ax+(lx-150.0); wz=main_z-(ly-125.0)
        u=(wx-x0)/TOWN_SIZE_W*W
        v=(wz-z0)/TOWN_SIZE_D*H
        return (u*scale,v*scale)
    def new_mask():
        return Image.new('L',(W2,H2),0)
    def to_f(mask):
        return np.asarray(mask.resize((W,H),Image.Resampling.LANCZOS),dtype=np.float32)/255.0
    def draw_poly(mask,pts,val=255):
        d=ImageDraw.Draw(mask)
        d.polygon([px(p[0],p[1],ss) for p in pts],fill=val)
    def draw_rect(mask,lx0,ly0,lx1,ly1,val=255):
        p0=px(lx0,ly1,ss); p1=px(lx1,ly0,ss) # y north -> top
        xa,ya=min(p0[0],p1[0]),min(p0[1],p1[1]); xb,yb=max(p0[0],p1[0]),max(p0[1],p1[1])
        ImageDraw.Draw(mask).rectangle([xa,ya,xb,yb],fill=val)
    def draw_line(mask,pts,w_m,val=255):
        d=ImageDraw.Draw(mask)
        ppx=[px(p[0],p[1],ss) for p in pts]
        wpx=max(1,int(round(w_m/TOWN_SIZE_W*W*ss)))
        d.line(ppx,fill=val,width=wpx,joint='curve')
        r=wpx/2.0
        for q in ppx:
            d.ellipse([q[0]-r,q[1]-r,q[0]+r,q[1]+r],fill=val)
    def draw_circle(mask,lx,ly,r_m,val=255):
        p=px(lx,ly,ss); rp=r_m/TOWN_SIZE_W*W*ss
        ImageDraw.Draw(mask).ellipse([p[0]-rp,p[1]-rp,p[0]+rp,p[1]+rp],fill=val)

    tid=town['id']
    # ---------- geometry masks ----------
    asphalt=new_mask(); gravel=new_mask(); path=new_mask(); plaza_o=new_mask(); plaza_i=new_mask()
    rvpad=new_mask(); rvline=new_mask(); fields=new_mask(); field_b=new_mask(); soil=new_mask(); apron=new_mask(); camp=new_mask()
    # streets from TownBuilder definitions
    STREETS={
      'lakeside':[
        ([[150,-25],[150,0],[151,60],[150,120],[151,180],[150,255],[150,275]],9.0,'asphalt'),
        ([[150,188],[190,188],[232,192],[262,176]],6.0,'gravel'),
        ([[150,146],[160,146]],3.0,'path'),
        ([[150,132],[178,132],[224,136],[244,132],[244,94]],2.2,'path'),
        ([[188,146],[208,140],[226,136],[252,132],[264,130],[276,124]],2.2,'path'),
        ([[150,150],[126,150],[113,150]],5.0,'gravel'),
        ([[157.2,88.0],[159.8,88.0]],3.2,'path'),
        ([[157.2,166.2],[164.4,166.2]],3.2,'path'),
      ],
      'tussock':[
        ([[150,-25],[150,0],[145,40],[150,80],[150,120],[150,165],[151,200],[160,220],[196,245],[239.2,275]],9.0,'asphalt'),
        ([[-30,122],[15,122],[60,122],[105,122],[150,120],[195,122],[235,124],[292,118],[305,112],[330,110]],6.2,'gravel'),
        ([[82,122],[78,148],[76,174],[84,188]],4.4,'path'),
        ([[304,0],[305,45],[307,92],[308,145],[309,196],[310,222]],3.0,'path'),
      ],
      'southfield':[
        ([[152,275],[152,250],[150,214],[150,180],[150,150],[150,112],[148,78],[148,48],[154,24],[154,-25]],9.0,'asphalt'),
        ([[-30,130],[10,130],[62,132],[95,132],[150,130],[200,130],[238,128],[330,128]],6.2,'gravel'),
        ([[150,88],[190,84],[240,78],[242,40],[214,26],[170,26],[148,30],[146,44],[150,58]],4.0,'path'),
        ([[238,128],[254,118],[256,104],[244,96]],4.2,'path'),
      ],
    }
    BUILDS={
      'lakeside':[(195,196,242,232),(163,156,176,179),(158.5,76,171.5,101),(108,170,141,197),(190,102,218,124),(108,88,140,110),(82,138,108,162)],
      'tussock':[(184,148,238,188),(160,78,196,108),(222,66,278,106),(88,132,128,162),(102,84,132,110)],
      'southfield':[(190,140,246,178),(82,162,140,202),(166,94,196,120),(162,34,200,56),(206,46,234,68),(64,70,102,96),(204,196,230,216)],
    }
    for pts,w,kind in STREETS[tid]:
        if kind=='asphalt': draw_line(asphalt,pts,w)
        elif kind=='gravel': draw_line(gravel,pts,w)
        else: draw_line(path,pts,w)
    # plaza (lakeside)
    if tid=='lakeside':
        draw_rect(plaza_o,160,136,188,154)
        draw_rect(plaza_i,163.5,139,184.5,151)
    # RV pads + white bay lines
    CAMP_PADS={'lakeside':(244,64),'tussock':(38,146),'southfield':(258,104)}
    if tid=='lakeside':
        p=(172,63); draw_rect(rvpad,p[0]-15,p[1]-11,p[0]+15,p[1]+11)
        for i in range(5):
            lx=p[0]-12+i*6; draw_line(rvline,[[lx,p[1]-9.5],[lx,p[1]+9.5]],.22)
        draw_circle(camp,278,100,32); draw_circle(camp,182,76,18)
    elif tid=='tussock':
        p=(174,55); draw_rect(rvpad,p[0]-15,p[1]-11,p[0]+15,p[1]+11)
        for i in range(5):
            lx=p[0]-12+i*6; draw_line(rvline,[[lx,p[1]-9.5],[lx,p[1]+9.5]],.22)
        draw_circle(camp,60,132,26)
        draw_line(path,[[88,122],[76,132],[62,140],[44,132]],1.2)
        # orchard soil band east (rows tree rows x238..296, y126..167)
        for r in range(7):
            ly=126+r*6.8
            draw_line(soil,[[234,ly],[300,ly]],2.0)
    elif tid=='southfield':
        p=(131,70); draw_rect(rvpad,p[0]-13,p[1]-11,p[0]+13,p[1]+11)
        for i in range(4):
            lx=p[0]-9+i*6; draw_line(rvline,[[lx,p[1]-9.5],[lx,p[1]+9.5]],.22)
        draw_circle(camp,284,142,30)
        draw_line(path,[[238,132],[252,128],[266,136],[280,144]],1.2)
        # field plots south-east & south-west
        for k in range(4):
            lx=184+k*30; draw_rect(field_b,lx-12,226-10,lx+12,226+10)
        for k in range(3):
            lx=40+k*22; draw_rect(fields,lx-9,226-11,lx+9,226+11)
    # camp RV pads (2x2 layout, 11 x 5 m each)
    cox,coy=CAMP_PADS[tid]
    for r in range(2):
        for c in range(2):
            lx=cox+c*24.5; ly=coy+r*16.0
            draw_rect(rvpad,lx-5.5,ly-2.5,lx+5.5,ly+2.5)
            for sx in (-4.6,4.6):
                draw_line(rvline,[[lx+sx,ly-2.15],[lx+sx,ly+2.15]],.20)
    # building aprons (ragged later via noise)
    for (bx0,by0,bx1,by1) in BUILDS[tid]:
        draw_rect(apron,bx0-2.4,by0-2.4,bx1+2.4,by1+2.4)
    # ---------- masks to arrays ----------
    masks={
      'asphalt':to_f(asphalt),'gravel':to_f(gravel),'path':to_f(path),
      'plaza_o':to_f(plaza_o),'plaza_i':to_f(plaza_i),'rvpad':to_f(rvpad),'rvline':to_f(rvline),
      'fields':to_f(fields),'field_b':to_f(field_b),'soil':to_f(soil),'apron':to_f(apron),'camp':to_f(camp),
    }
    for k in ['asphalt','gravel','path','plaza_o','plaza_i','rvpad','rvline','fields','field_b','soil','apron','camp']:
        if k in ('rvline',): masks[k]=np.clip(gaussian_filter(masks[k],0.5),0,1)
        else: masks[k]=np.clip(gaussian_filter(masks[k],1.0),0,1)
    # noise fields
    sc=W/1200.0
    n_big=make_noise(H,W,101+towns_index*17,210*sc,4)
    n_med=make_noise(H,W,102+towns_index*17,64*sc,4)
    n_small=make_noise(H,W,103+towns_index*17,14*sc,3)
    n_fine=make_noise(H,W,104+towns_index*17,4*sc,2)
    n_grit=make_noise(H,W,105+towns_index*17,1.6*sc,1)
    # pixel grid world/local coords for border feather
    u=(np.arange(W)+0.5)/W; v=(np.arange(H)+0.5)/H
    U,V=np.meshgrid(u,v)
    edge_m=np.minimum(np.minimum(U,1-U)*TOWN_SIZE_W,np.minimum(V,1-V)*TOWN_SIZE_D)
    feather=smoothstep(1.5,9.0,edge_m+(n_med-0.5)*3.0+(n_small-0.5)*2.0)
    # ---------- base natural ground ----------
    if tid=='lakeside':
        c1=np.array([0.37,0.48,0.26]); c2=np.array([0.46,0.56,0.31]); dry=np.array([0.51,0.50,0.33]); dirt=np.array([0.45,0.41,0.30])
        base=c1[None,None,:]*(1-n_big[...,None])+c2[None,None,:]*n_big[...,None]
        base=base*(1-0.35*(n_med[...,None]))+dry[None,None,:]*(0.35*n_med[...,None])
        # wild grass mottling & darker damp patches
        patch=smoothstep(0.48,0.72,n_small)*0.35
        base=base*(1-patch[...,None])+dirt[None,None,:]*patch[...,None]
    elif tid=='tussock':
        c1=np.array([0.58,0.51,0.32]); c2=np.array([0.69,0.61,0.39]); olive=np.array([0.48,0.49,0.29]); dirt=np.array([0.50,0.42,0.28])
        base=c1[None,None,:]*(1-n_big[...,None])+c2[None,None,:]*n_big[...,None]
        base=base*(1-0.45*n_med[...,None])+olive[None,None,:]*(0.45*n_med[...,None])
        patch=smoothstep(0.5,0.75,n_small)*0.4
        base=base*(1-patch[...,None])+dirt[None,None,:]*patch[...,None]
    else:
        c1=np.array([0.38,0.52,0.29]); c2=np.array([0.49,0.62,0.36]); lime=np.array([0.55,0.63,0.35]); dirt=np.array([0.44,0.42,0.32])
        base=c1[None,None,:]*(1-n_big[...,None])+c2[None,None,:]*n_big[...,None]
        base=base*(1-0.35*n_med[...,None])+lime[None,None,:]*(0.35*n_med[...,None])
        patch=smoothstep(0.5,0.76,n_small)*0.3
        base=base*(1-patch[...,None])+dirt[None,None,:]*patch[...,None]
    # grass streak/grain variation
    sc=W/1200.0
    streak=make_noise(H,W,220+towns_index,3.0*sc,2)
    base*=0.84+0.30*n_fine[...,None]
    base*=0.92+0.16*(streak[...,None]-0.5)
    # add golden / clover subtle flecks
    fleck=n_grit-0.5
    base+=fleck[...,None]*np.array([0.10,0.09,0.06])
    # ---------- layer helper that adds ragged edges ----------
    def ragged(m,amount=0.16,noise=None):
        nz=n_small if noise is None else noise
        return smoothstep(0.30,0.70,m*(1.0)+(nz-0.5)*amount+ (m-0.5)*0.2 +0.0) if False else np.clip((m-0.5+nz*0.0)*0+ (m + (nz-0.5)*amount*1.8),0,1)
    # soil/gravel material
    pebble=n_grit
    soil_col=np.array([0.52,0.46,0.35])[None,None,:]*(0.82+0.34*n_small[...,None])+ (pebble[...,None]-0.5)*0.16
    gravel_col=(np.array([0.55,0.52,0.44])[None,None,:]*(0.80+0.34*n_small[...,None])+(pebble[...,None]-0.5)*0.20)
    # fields
    if tid=='southfield':
        furrow=np.sin((V*TOWN_SIZE_D)*2.2 + n_small*2.0)*0.5+0.5
        f1=np.array([0.54,0.66,0.38]); f2=np.array([0.64,0.72,0.42]); f3=np.array([0.48,0.62,0.36]);
        fm=masks['fields']*0.92; fb=masks['field_b']*0.92
        col_a=f1[None,None,:]*(1-n_med[...,None])+f2[None,None,:]*n_med[...,None]
        col_b=f3[None,None,:]*(1-n_big[...,None])+f2[None,None,:]*n_big[...,None]
        col_a*=0.86+0.22*furrow[...,None]*(0.5+0.5*n_fine[...,None])+0.10*n_grit[...,None]
        col_b*=0.86+0.20*furrow[...,None]*(0.5+0.5*n_small[...,None])+0.10*n_grit[...,None]
        # ragged field edges
        col_a=col_a*(0.9+0.2*n_fine[...,None]); col_b=col_b*(0.9+0.2*n_fine[...,None])
        mb=np.clip(fb+(n_small-0.5)*0.12,0,1)
        base=base*(1-mb[...,None]*0.9)+col_b*mb[...,None]*0.9
        ma=np.clip(fm+(n_small-0.5)*0.12,0,1)
        base=base*(1-ma[...,None]*0.92)+col_a*ma[...,None]*0.92
    # orchard soil rows (tussock)
    if tid=='tussock':
        sm=np.clip(masks['soil']+(n_small-0.5)*0.22,0,1)
        sm*=0.85
        rowcol=np.array([0.52,0.44,0.32])[None,None,:]*(0.82+0.36*n_fine[...,None])+(n_grit[...,None]-0.5)*0.12
        base=base*(1-sm[...,None])+rowcol*sm[...,None]
    # camp ground (dirt/grass mix)
    if tid in ('lakeside','tussock','southfield'):
        cm=np.clip(masks['camp']+(n_med-0.5)*0.35,0,1)*0.52
        campcol=np.array([0.56,0.53,0.39])[None,None,:]*(0.82+0.3*n_small[...,None])+(n_grit[...,None]-0.5)*0.1
        base=base*(1-cm[...,None])+campcol*cm[...,None]
    # building aprons (gravel/dirt)
    am=np.clip(masks['apron']*0.92+(n_small-0.5)*0.30,0,1)
    am=np.where(am>0.2,am,am*0.5)
    aproncol=gravel_col*np.array([0.94,0.92,0.86])[None,None,:]
    base=base*(1-am[...,None]*0.92)+aproncol*am[...,None]*0.92
    # paths / gravel roads
    pm=np.clip(masks['path']+(n_small-0.5)*0.14,0,1)
    pathcol=np.array([0.61,0.54,0.40])[None,None,:]*(0.80+0.38*n_small[...,None])+(n_grit[...,None]-0.5)*0.16
    # dusty edges
    base=base*(1-pm[...,None]*0.9)+pathcol*pm[...,None]*0.9
    gm=np.clip(masks['gravel']+(n_small-0.5)*0.10,0,1)
    gcol=np.array([0.64,0.53,0.37])[None,None,:]*(0.80+0.34*n_med[...,None])+(n_grit[...,None]-0.5)*0.18
    # wheel ruts hint: darker strips every ~2.2m across? approximate with noise stripes along x/y
    gcol*=0.92+0.14*n_small[...,None]
    base=base*(1-gm[...,None]*0.94)+gcol*gm[...,None]*0.94
    # plaza
    if tid=='lakeside':
        po=np.clip(masks['plaza_o']+(n_small-0.5)*0.06,0,1)
        pi=np.clip(masks['plaza_i']+(n_small-0.5)*0.05,0,1)
        # stone paver grid in local coords
        LXP,LYP=np.meshgrid(np.linspace(0,360,W),np.linspace(0,300,H))
        # need actual world local coords to align grid with sheet; approximate grid in pixels ~1.1m
        pgrid=np.abs(np.sin(LXP/360.0*TOWN_SIZE_W*1.15*3.14159))*np.abs(np.sin(LYP/300.0*TOWN_SIZE_D*1.15*3.14159))
        pcol_o=np.array([0.73,0.67,0.55])[None,None,:]*(0.86+0.24*n_med[...,None])+(n_grit[...,None]-0.5)*0.10
        pcol_i=np.array([0.66,0.60,0.47])[None,None,:]*(0.82+0.22*(pgrid[...,None]*0.5+0.5)*n_small[...,None])+(n_fine[...,None]-0.5)*0.08
        base=base*(1-po[...,None]*0.95)+pcol_o*po[...,None]*0.95
        base=base*(1-pi[...,None]*0.95)+pcol_i*pi[...,None]*0.95
    # RV pads and bay lines
    rv=np.clip(masks['rvpad']+(n_small-0.5)*0.07,0,1)
    rvcol=np.array([0.56,0.57,0.52])[None,None,:]*(0.80+0.28*n_med[...,None])+(n_grit[...,None]-0.5)*0.18
    rvcol*=0.90+0.18*n_fine[...,None]
    base=base*(1-rv[...,None]*0.95)+rvcol*rv[...,None]*0.95
    ln=masks['rvline']
    base=base*(1-ln[...,None]*0.9)+np.array([0.92,0.89,0.79])[None,None,:]*ln[...,None]*0.9
    # asphalt streets (last, over aprons/paths)
    asm=np.clip(masks['asphalt']+(n_small-0.5)*0.035,0,1)
    ascol=np.array([0.265,0.285,0.295])[None,None,:]*(0.80+0.32*n_small[...,None])+(n_fine[...,None]-0.5)*0.10+(n_grit[...,None]-0.5)*0.06
    # subtle worn wheel paths + dusty edges
    # distance-ish edge via blur
    blur=gaussian_filter(masks['asphalt'],7.0)
    edge=np.clip((masks['asphalt']-blur)*2.2,0,1)
    ascol=ascol*(1.0-0.10*edge[...,None])+np.array([0.36,0.34,0.28])[None,None,:]*(edge[...,None]*0.25)
    # white edge lines + dashed centre for main street: use straightness; instead draw white line masks from STREETS for asphalt
    as_white=new_mask()
    for pts,w,kind in STREETS[tid]:
        if kind=='asphalt':
            # edge lines along polyline offset perpendicular; small simple offset
            for off in (-w*0.40, w*0.40):
                shifted=[]
                for i,p in enumerate(pts):
                    pa=pts[max(0,i-1)]; pb=pts[min(len(pts)-1,i+1)]
                    dx=pb[0]-pa[0]; dy=pb[1]-pa[1]; l=math.hypot(dx,dy) or 1.0
                    shifted.append([p[0]-dy/l*off,p[1]+dx/l*off])
                draw_line(as_white,shifted,0.16)
            # dashed centre
            for i in range(len(pts)-1):
                a=pts[i]; b=pts[i+1]; seglen=math.hypot(b[0]-a[0],b[1]-a[1])
                nsteps=max(1,int(seglen/8.0))
                for j in range(nsteps):
                    if (i*17+j)%2==0: continue
                    t0=j/nsteps; t1=min(1.0,(j+0.55)/nsteps)
                    draw_line(as_white,[[a[0]+(b[0]-a[0])*t0,a[1]+(b[1]-a[1])*t0],[a[0]+(b[0]-a[0])*t1,a[1]+(b[1]-a[1])*t1]],0.14)
    wm_=np.clip(gaussian_filter(to_f(as_white),0.6),0,1)
    # worn paint
    wm_*=0.55+0.35*n_med
    base=base*(1-asm[...,None]*0.97)+ascol*asm[...,None]*0.97
    base=base*(1-wm_[...,None]*0.75)+np.array([0.82,0.82,0.74])[None,None,:]*wm_[...,None]*0.75
    # ---------- finalize RGBA ----------
    # crisp high-frequency grain (streets/gravel/grass) so close-ups don't look blurry
    sp=gaussian_filter(np.random.default_rng(770+towns_index).normal(0,1.0,(H,W)).astype(np.float32),0.45)
    sp2=gaussian_filter(np.random.default_rng(771+towns_index).normal(0,1.0,(H,W)).astype(np.float32),1.1)
    amp=0.055+0.12*asm+0.10*gm+0.07*rv+0.08*pm+0.05*masks['path']
    base*=1.0+(sp*amp+sp2*(amp*0.55))[...,None]
    cov=np.maximum.reduce([masks['asphalt'],masks['gravel'],masks['path'],masks['plaza_o'],masks['plaza_i'],
                           masks['rvpad'],masks['rvline'],masks['fields']*0.94,masks['field_b']*0.94,
                           masks['soil']*0.88,masks['apron']*0.96,masks['camp']*0.55])
    cov=gaussian_filter(cov,0.8)
    alpha=np.clip(feather*np.clip(cov*1.12,0.0,1.0),0.0,1.0).astype(np.float32)
    rgba=np.dstack([np.clip(base,0,1),alpha])
    img=Image.fromarray((rgba*255.0).astype(np.uint8),'RGBA')
    fname='town_%s_ground.png'%tid
    img.save(os.path.join(OUT,fname))
    town['ground_file']=fname
    print('town texture saved',fname,'size',img.size)

def bake_towns():
    for i,t in enumerate(META['towns']):
        town_texture(t,i)

def main():
    bake_normal()
    bake_biomes()
    bake_water()
    bake_towns()
    # update terrain file metadata
    META['normal_file']='nz_south_normal.png'
    META['biomes_file']='nz_south_biomes.png'
    META['shore_file']='nz_south_shore.png'
    META['version']='game-v2.1'
    with open(os.path.join(OUT,'nz_south_world.json'),'w',encoding='utf-8') as f:
        json.dump(META,f,ensure_ascii=False,separators=(',',':'))
    print('world json updated')

if __name__=='__main__':
    main()
