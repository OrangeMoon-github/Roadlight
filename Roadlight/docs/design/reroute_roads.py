#!/usr/bin/env python3
"""Terrain-aware road rerouting v3.
Reads the current game road polylines (world coords) and the baked heightfield, then
re-routes non-trail roads with a least-cost path that strongly avoids steep slopes and
water while staying near the designed corridor. Writes docs/design/road_routes_v3.json
in design coordinates for bake_game_map.py.
"""
import json, math, os, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt, gaussian_filter
from skimage.graph import route_through_array
from scipy.ndimage import maximum_filter

HERE=os.path.dirname(os.path.abspath(__file__)); ROOT=os.path.abspath(os.path.join(HERE,'..','..'))
OUT=os.path.join(ROOT,'data','map')
META=json.load(open(os.path.join(OUT,'nz_south_world.json'),encoding='utf-8'))
GW=META['grid']['w']; GH=META['grid']['h']
MINX=META['world']['min_x']; MAXX=META['world']['max_x']
MINZ=META['world']['min_z']; MAXZ=META['world']['max_z']
WM=MAXX-MINX; HM=MAXZ-MINZ
H=np.frombuffer(open(os.path.join(OUT,'nz_south_height.bin'),'rb').read(),dtype='<f4').reshape(GH,GW).astype(np.float32)
WATER=np.array(Image.open(os.path.join(OUT,'nz_south_water.png')).convert('RGBA'))
water_mask=(WATER[...,0]>128)|(WATER[...,1]>128)|(WATER[...,2]>128)|(WATER[...,3]>128)

# terrain grid for routing: 25 m cells covering the playable map
STEP=25.0
GX=int(math.ceil(WM/STEP)); GZ=int(math.ceil(HM/STEP))
def h_at(wx,wz):
    ix=np.clip((wx-MINX)/WM*(GW-1),0,GW-1.001); iz=np.clip((wz-MINZ)/HM*(GH-1),0,GH-1.001)
    x0=ix.astype(np.int32); z0=iz.astype(np.int32); tx=ix-x0; tz=iz-z0
    a=H[z0,x0]*(1-tx)+H[z0,x0+1]*tx; b=H[z0+1,x0]*(1-tx)+H[z0+1,x0+1]*tx
    return (a*(1-tz)+b*tz).astype(np.float32)
gx=MINX+(np.arange(GX)+0.5)*STEP; gz=MINZ+(np.arange(GZ)+0.5)*STEP
GXX,GZZ=np.meshgrid(gx,gz)
GHt=h_at(GXX,GZZ)
gy,gx_grad=np.gradient(GHt,STEP,STEP)
SLOPE=np.sqrt(gx_grad*gx_grad+gy*gy).astype(np.float32)
SLOPE=maximum_filter(np.clip(SLOPE,0,2.5),size=3)
# water mask sampled to routing grid (dilate a little)
wmask_grid=np.zeros((GZ,GX),dtype=bool)
wmask_grid= water_mask[np.clip(((GZZ-MINZ)/HM*(GH-1)).astype(int),0,GH-1), np.clip(((GXX-MINX)/WM*(GW-1)).astype(int),0,GW-1)]
# distance to water for forbidding water & shallow banks
water_cost=(distance_transform_edt(~wmask_grid)*STEP).astype(np.float32)

# town centers in world
TOWNS=[(float(t['x']),float(t['z'])) for t in META['towns']]
TOWN_MAIN=[(0.0 if t['id']=='lakeside' else float(t['main_x']), float(t['main_z'])) for t in META['towns']]

def world_to_grid(wx,wz):
    ix=int(np.clip((wx-MINX)/STEP,0,GX-1)); iz=int(np.clip((wz-MINZ)/STEP,0,GZ-1)); return (iz,ix)
def grid_to_world(iz,ix):
    return (MINX+(ix+0.5)*STEP, MINZ+(iz+0.5)*STEP)

def rasterize_polyline(pts):
    img=Image.new('L',(GX,GZ),0); d=ImageDraw.Draw(img)
    gp=[((wx-MINX)/STEP,(wz-MINZ)/STEP) for wx,wz in pts]
    d.line(gp,fill=255,width=6)
    return np.array(img)>0

def simplify_polyline(pts, step=10.0):
    # pts world [x,z]; resample at ~step metres
    a=np.array(pts,dtype=np.float64); seg=np.hypot(np.diff(a[:,0]),np.diff(a[:,1])); arc=np.concatenate([[0],np.cumsum(seg)])
    if arc[-1]<step: return a
    s=np.arange(0,arc[-1]+1e-6,step); xs=np.interp(s,arc,a[:,0]); zs=np.interp(s,arc,a[:,1])
    return np.stack([xs,zs],axis=1)

def smooth_path(pts, passes=2, anchor_idx=()):
    a=np.array(pts,dtype=np.float64)
    for _ in range(passes):
        b=a.copy()
        if len(a)>2:
            b[1:-1]=a[1:-1]*0.5+(a[:-2]+a[2:])*0.25
        a=b
    return a

# load road design data from current world json
roads_in=[]
for r in META['roads']:
    pts=[(float(p[0]),float(p[2])) for p in r['pts']]
    roads_in.append({'kind':r['kind'],'name':r['name'],'pts':pts})

# Build cost raster helper per corridor
def route_road(road):
    kind=road['kind']; pts=road['pts']
    orig_mask=rasterize_polyline(pts)
    if not np.any(orig_mask):
        return pts,'no-mask'
    dist_orig=distance_transform_edt(~orig_mask).astype(np.float32)*STEP
    # corridor penalty (stay near designed corridor, but allow detours of several hundred m to find gentle routes)
    corridor=(1.0+np.clip((dist_orig-520.0)/650.0,0.0,3.0)**2*1.6).astype(np.float32)
    # water very expensive (bridges later shortest span), lakes/sea forbidden
    wpen=np.where(water_cost<=1.0,25000.0,1.0+np.clip(140.0-water_cost,0,140)*80.0).astype(np.float32)
    max_slope={'highway':0.075,'sealed':0.085,'gravel':0.095,'4wd':0.115,'trail':0.24}.get(kind,0.12)
    maxf={'highway':1.0,'sealed':0.8,'gravel':0.65,'4wd':0.5,'trail':0.26}.get(kind,0.5)
    steep=np.clip(SLOPE/max_slope,0.0,6.0)
    slope_pen=1.0+maxf*(steep**3)*65.0+maxf*(np.clip(steep-1.0,0.0,5.0)**2)*500.0
    cost=(corridor*slope_pen*wpen).astype(np.float32)
    cost=np.clip(cost,0.2,1e6)
    # waypoints
    n=len(pts)
    waypts=[]
    start=pts[0]; end=pts[-1]
    # town crossings -> use main street anchor if road passes near town
    for ti,(tx,tz) in enumerate(TOWNS):
        d=[math.hypot(x-tx,z-tz) for x,z in pts]
        j=int(np.argmin(d))
        if d[j]<280.0:
            # exact main street anchor point (closest original sample to main street center line)
            mx,mz=TOWN_MAIN[ti]
            # pick original point closest to town center; blend towards main street anchor perpendicular
            px,pz=pts[j]
            # use original crossing point to keep road approach natural, but pin x to main street if close
            waypts.append((px,pz))
    tagged=[]
    for p in set(waypts):
        k=min(range(n), key=lambda k: (pts[k][0]-p[0])**2+(pts[k][1]-p[1])**2)
        tagged.append((k,p))
    tagged.sort()
    waypts=[p for k,p in tagged]
    a0=np.array(pts); seg0=np.hypot(np.diff(a0[:,0]),np.diff(a0[:,1])); L0=float(seg0.sum())
    loop = (math.hypot(start[0]-end[0],start[1]-end[1])<220.0) or (L0>2.2*max(math.hypot(start[0]-end[0],start[1]-end[1]),1.0) and L0>1500.0)
    seq=[start]+waypts+[end]
    if loop:
        # loops: add anchors at 25/50/75% arc, snapped to a gentle nearby cell
        a=np.array(pts); seg=np.hypot(np.diff(a[:,0]),np.diff(a[:,1])); arc=np.concatenate([[0],np.cumsum(seg)]); L=arc[-1]
        anchors=[]
        for frac in (0.20,0.40,0.60,0.80):
            s=frac*L; k=int(np.searchsorted(arc,s)); px,pz=a[min(k,n-1)]
            iz,ix=world_to_grid(px,pz)
            # search local window for node with low slope/cost nearest to original point
            best=None; bd=1e9; bestc=0
            for dz in range(-24,25,3):
                for dx in range(-24,25,3):
                    zz=iz+dz; xx=ix+dx
                    if zz<0 or zz>=GZ or xx<0 or xx>=GX: continue
                    dd=math.hypot(dz*STEP,dx*STEP)
                    if dd>600: continue
                    sc=SLOPE[zz,xx]
                    val=dd+sc*1400.0
                    if val<bd: bd=val; best=(zz,xx)
            if best: anchors.append(grid_to_world(*best))
        # insert anchors into correct order along path
        seq=[start]+anchors+[end]
    # route each leg with skimage route_through_array
    all_nodes=[]
    for li in range(len(seq)-1):
        a=seq[li]; b=seq[li+1]
        sa=world_to_grid(*a); sb=world_to_grid(*b)
        if sa==sb: continue
        # local cost? use global cost (route_through_array works with whole array; limit?) - it uses full array
        path,c=route_through_array(cost,sa,sb,fully_connected=True,geometric=True)
        path=[(int(iz),int(ix)) for iz,ix in path]
        if all_nodes: path=path[1:]
        all_nodes+=path
    if len(all_nodes)<2: return pts,'failed'
    wpts=[grid_to_world(iz,ix) for iz,ix in all_nodes]
    # snap first/last to exact original endpoints
    wpts[0]=start; wpts[-1]=end
    # smooth path, keep endpoints fixed
    arr=np.array(wpts,dtype=np.float64)
    for _ in range(3):
        b=arr.copy(); b[1:-1]=arr[1:-1]*0.45+(arr[:-2]+arr[2:])*0.275; arr=b
    arr[0]=start; arr[-1]=end
    # resample dense 20m + light smoothing
    dense=simplify_polyline([(x,z) for x,z in arr],20.0)
    dense=smooth_path(dense,1)
    dense[0]=start; dense[-1]=end
    return [(float(x),float(z)) for x,z in dense], f'ok(len={len(dense)})'

results=[]; summary=[]
for road in roads_in:
    pts,status=route_road(road)
    results.append({'kind':road['kind'],'name':road['name'],'pts':pts})
    # quick stats world
    a=np.array(pts); hh=np.array([h_at(x,z) for x,z in a]); seg=np.hypot(np.diff(a[:,0]),np.diff(a[:,1])); g=np.abs(np.diff(hh))/np.maximum(seg,0.1)
    summary.append((road['name'],road['kind'],status,len(pts),round(float(seg.sum())),round(float(g.max()*100),1)))
    print(f"{road['name'][:24]:24s} {road['kind']:7s} {status:12s} pts={len(pts):4d} len={seg.sum()/1000:5.1f}km maxgrade={g.max()*100:5.1f}%")

# convert world -> design coords for bake_game_map
ORIGIN_X,ORIGIN_Y=6.36,5.67; S=1250.0
def w2d(wx,wz): return [round(ORIGIN_X+wx/S,5), round(ORIGIN_Y-wz/S,5)]
out=[]
for r in results:
    out.append({'kind':r['kind'],'name':r['name'],'pts':[w2d(x,z) for x,z in r['pts']]})
json.dump(out,open(os.path.join(HERE,'road_routes_v3.json'),'w'),ensure_ascii=False,separators=(',',':'))
print('saved road_routes_v3.json')

# preview overlay
prev=Image.open(os.path.join(OUT,'nz_south_map_ui.png')).convert('RGB')
d=ImageDraw.Draw(prev)
for r in results:
    pts=r['pts']; col=(255,230,80) if r['kind']=='highway' else ((255,150,80) if r['kind'] in ('sealed','gravel') else (200,200,255))
    xy=[((x-MINX)/WM*1760,(z-MINZ)/HM*1100) for x,z in pts]
    if len(xy)>1: d.line(xy,fill=col,width=3)
prev.resize((1280,800)).save('/tmp/reroute_preview.png')
