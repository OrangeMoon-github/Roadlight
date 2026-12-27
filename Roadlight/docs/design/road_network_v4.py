#!/usr/bin/env python3
"""Curated terrain-aware road network v4 for Roadlight.
- Explicit town main-street gateways (road ribbons end inside the town pad on the main
  street; town decals continue the street to the pad edge), so no road can cross a town
  block or building.
- Primary ring highways only use main-street asphalt gateways; sealed roads use sealed
  widths; gravel roads branch from T-junctions on primary roads; walking trails start at
  town/road edges.
- Edge-slope-aware A* (25 m grid) with max-grade targets per road type, water/lake
  avoidance (short river bridges allowed), POI/camp/ruin clearance, and existing-road
  separation. Explicit T-junctions share exact node coordinates; all roads are split at
  junctions so crossing points are exactly the declared nodes.
Outputs docs/design/road_network_v4.json + /tmp/road_v4_preview.png.
"""
import json, math, os, heapq, time
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt, maximum_filter, gaussian_filter

HERE=os.path.dirname(os.path.abspath(__file__)); ROOT=os.path.abspath(os.path.join(HERE,'..','..'))
OUT=os.path.join(ROOT,'data','map')
META=json.load(open(os.path.join(OUT,'nz_south_world.json'),encoding='utf-8'))
GW=META['grid']['w']; GH=META['grid']['h']
MINX=META['world']['min_x']; MAXX=META['world']['max_x']
MINZ=META['world']['min_z']; MAXZ=META['world']['max_z']
WM=MAXX-MINX; HM=MAXZ-MINZ
SRC=np.frombuffer(open(os.path.join(OUT,'nz_south_height.bin'),'rb').read(),dtype='<f4').reshape(GH,GW).astype(np.float32)
WATER=np.array(Image.open(os.path.join(OUT,'nz_south_water.png')).convert('RGBA'))
SHORE=np.array(Image.open(os.path.join(OUT,'nz_south_shore.png')).convert('RGBA'),dtype=np.float32)/255.0
TARN=META['water']['tarn']
OLD_ROADS=json.load(open(os.path.join(HERE,'road_routes_v3.json'),encoding='utf-8'))

STEP=25.0
GX=int(math.ceil(WM/STEP)); GZ=int(math.ceil(HM/STEP)); N=GX*GZ

def h_at(wx,wz):
    ix=np.clip((wx-MINX)/WM*(GW-1),0,GW-1.001); iz=np.clip((wz-MINZ)/HM*(GH-1),0,GH-1.001)
    x0=ix.astype(np.int32); z0=iz.astype(np.int32); tx=ix-x0; tz=iz-z0
    a=SRC[z0,x0]*(1-tx)+SRC[z0,x0+1]*tx; b=SRC[z0+1,x0]*(1-tx)+SRC[z0+1,x0+1]*tx
    return (a*(1-tz)+b*tz).astype(np.float32)

xs=MINX+(np.arange(GX)+0.5)*STEP; zs=MINZ+(np.arange(GZ)+0.5)*STEP
XX,ZZ=np.meshgrid(xs,zs)
HG=h_at(XX,ZZ)
# water masks
forbidden=np.zeros((GZ,GX),dtype=bool)
_wix=np.clip((XX-MINX)/WM*(WATER.shape[1]-1),0,WATER.shape[1]-1).astype(int)
_wiz=np.clip((ZZ-MINZ)/HM*(WATER.shape[0]-1),0,WATER.shape[0]-1).astype(int)
for ch in range(4):
    forbidden |= WATER[...,ch][_wiz,_wix]>128
forbidden |= np.hypot(XX-float(TARN['x']),ZZ-float(TARN['z'])) < float(TARN.get('radius',112.0))+12.0
# river water from shore SDF channel A (0.5 shoreline)
shA=SHORE[...,3]
riv_ix=np.clip((XX-MINX)/WM*(SHORE.shape[1]-1),0,SHORE.shape[1]-1).astype(int)
riv_iz=np.clip((ZZ-MINZ)/HM*(SHORE.shape[0]-1),0,SHORE.shape[0]-1).astype(int)
river=shA[riv_iz,riv_ix]>0.50
river_near=(shA[riv_iz,riv_ix]>0.42)&(shA[riv_iz,riv_ix]<=0.50)

# obstacles: town rects (with main-street gateway corridors carved later), POIs
town_rects=[(float(t['x'])-180.0,float(t['z'])-150.0,float(t['x'])+180.0,float(t['z'])+150.0) for t in META['towns']]
obstacle_mask=np.zeros((GZ,GX),dtype=bool)
for x0,z0,x1,z1 in town_rects:
    obstacle_mask |= (XX>=x0)&(XX<=x1)&(ZZ>=z0)&(ZZ<=z1)
poi_circles=[]
for p in META['pois']:
    k=p.get('kind',''); px,pz=float(p['x']),float(p['z']); r=0.0
    if k=='camp': r=15.0
    elif k=='ruin': r=12.5
    elif k=='event': r=11.0
    elif k=='major' and p.get('id')=='glacier_pier': r=11.0
    elif k=='major' and p.get('id')=='rainforest_hut': r=10.0
    elif k=='major' and p.get('id')=='cloud_pass': r=8.0
    if r>0:
        poi_circles.append((px,pz,r,p.get('name','')))
        obstacle_mask |= np.hypot(XX-px,ZZ-pz)<r
# gateway definitions: pos (world), outward direction (unit), ghost end point for ribbon
GATES={
 'lakeside_s': {'pos':(0.0,87.5), 'out':(0.0,1.0), 'approach':36.0},
 'lakeside_n': {'pos':(0.0,-167.5), 'out':(0.0,-1.0), 'approach':36.0},
 'tussock_s': {'pos':(4075.0,1600.0), 'out':(0.0,1.0), 'approach':36.0},
 'tussock_ne': {'pos':(4121.0,1355.0), 'out':(0.821,-0.571), 'approach':64.0},
 'southfield_n': {'pos':(3577.0,5225.0), 'out':(0.0,-1.0), 'approach':36.0},
 'southfield_s': {'pos':(3579.0,5451.0), 'out':(0.0,1.0), 'approach':60.0},
}
gate_mask=np.zeros((GZ,GX),dtype=bool)
for gid,g in GATES.items():
    gx,gz=g['pos']; ox,oz=g['out']
    L=0.0
    while L<340.0:
        px=gx+ox*L; pz=gz+oz*L
        gate_mask |= np.hypot(XX-px,ZZ-pz)<11.0
        inside=False
        for x0,z0,x1,z1 in town_rects:
            if x0-2<=px<=x1+2 and z0-2<=pz<=z1+2: inside=True
        if not inside and L>90.0: break
        L+=5.0
BASE_OBSTACLE=obstacle_mask & ~gate_mask
forbidden_soft=forbidden

def old_road_world(name):
    for r in OLD_ROADS:
        if r['name']==name:
            return [((p[0]-6.36)*1250.0, -(p[1]-5.67)*1250.0) for p in r['pts']]
    return []

def world_to_grid(wx,wz):
    ix=int(np.clip(round((wx-MINX)/STEP-0.5),0,GX-1)); iz=int(np.clip(round((wz-MINZ)/STEP-0.5),0,GZ-1)); return (iz,ix)
def grid_to_world(iz,ix): return (MINX+(ix+0.5)*STEP, MINZ+(iz+0.5)*STEP)

def rasterize(pts, width_px=2):
    img=Image.new('L',(GX,GZ),0); d=ImageDraw.Draw(img)
    d.line([((x-MINX)/STEP-0.5,(z-MINZ)/STEP-0.5) for x,z in pts],fill=255,width=width_px,joint='curve')
    return np.array(img)>0

road_mask=np.zeros((GZ,GX),dtype=bool)

def resample(pts, step=12.0, keep_ends=True):
    a=np.array(pts,dtype=np.float64)
    if len(a)<2: return a
    seg=np.hypot(np.diff(a[:,0]),np.diff(a[:,1])); arc=np.concatenate([[0],np.cumsum(seg)])
    L=arc[-1]
    if L<1e-3: return a[:1]
    s=np.arange(0,L,step)
    if s[-1]<L-1e-6: s=np.append(s,L)
    xs_i=np.interp(s,arc,a[:,0]); zs_i=np.interp(s,arc,a[:,1])
    out=np.stack([xs_i,zs_i],axis=1)
    if keep_ends: out[0]=a[0]; out[-1]=a[-1]
    if len(out)>2 and np.hypot(out[-1,0]-out[-2,0],out[-1,1]-out[-2,1])<3.0:
        out=np.delete(out,-2,axis=0)
    if len(out)>2 and np.hypot(out[1,0]-out[0,0],out[1,1]-out[0,1])<3.0:
        out=np.delete(out,1,axis=0)
    return out

def smooth_resample(path_world, passes=2, final_pass=True):
    a=np.array(path_world,dtype=np.float64)
    if len(a)>3:
        for _ in range(passes):
            b=a.copy(); b[1:-1]=a[1:-1]*0.5+(a[:-2]+a[2:])*0.25; a=b
    a=resample([(x,z) for x,z in a],12.0)
    if final_pass and len(a)>3:
        b=a.copy(); b[1:-1]=a[1:-1]*0.6+(a[:-2]+a[2:])*0.2; a=b
    return a

def gate_at(pt):
    for gid,g in GATES.items():
        if math.hypot(pt[0]-g['pos'][0],pt[1]-g['pos'][1])<0.6:
            return (gid,g)
    return (None,None)
def linearize_gate_approaches(pts, start_info, end_info):
    # pts already starts at start+out*approach and ends at end+out*approach (routed between offsets).
    # Prepend/append straight extension segments from each gateway along its main-street axis.
    arr=[list(p) for p in pts]
    pre=[]; post=[]
    if start_info is not None:
        gid,g=start_info; gx,gz=g['pos']; ox,oz=g['out']; app=g['approach']
        pre=[[gx+ox*t,gz+oz*t] for t in np.arange(0.0,app-1e-6,5.0)]
    if end_info is not None:
        gid,g=end_info; gx,gz=g['pos']; ox,oz=g['out']; app=g['approach']
        post=[[gx+ox*t,gz+oz*t] for t in np.arange(app-5.0,-1e-6,-5.0)]
        if not post or math.hypot(post[-1][0]-gx,post[-1][1]-gz)>0.5:
            post.append([gx,gz])
    return pre+arr+post

def astar(start, end, kind, corridor=None, name=''):
    t0=time.time()
    # if an endpoint is a town main-street gateway, route from/to a point offset outward along the
    # main street extension; the straight extension is inserted after routing so the ribbon meets
    # the town decal street collinearly (no grass wedge / sharp kink at the town edge).
    sg_id,sg=gate_at(start); eg_id,eg=gate_at(end)
    route_start=start; route_end=end
    if sg is not None:
        route_start=(start[0]+sg['out'][0]*sg['approach'], start[1]+sg['out'][1]*sg['approach'])
    if eg is not None:
        route_end=(end[0]+eg['out'][0]*eg['approach'], end[1]+eg['out'][1]*eg['approach'])
    lim={'highway':0.062,'sealed':0.070,'gravel':0.095,'4wd':0.125,'trail':0.185}.get(kind,0.12)
    # base cost array
    base=np.ones((GZ,GX),dtype=np.float32)
    base[BASE_OBSTACLE]=1e6
    base[forbidden_soft]=1e6
    base[river]=np.maximum(base[river],70.0)
    base[river_near]=np.maximum(base[river_near],11.0)
    # corridor preference
    if corridor is not None and len(corridor)>1:
        cm=rasterize(corridor,width_px=2)
        if np.any(cm):
            d=distance_transform_edt(~cm).astype(np.float32)*STEP
            cap=2.4 if kind in ('trail','gravel') else 1.7
            w=0.85 if kind in ('trail',) else 0.55
            base*= (1.0+np.clip((d-180.0)/380.0,0.0,cap)**2*w).astype(np.float32)
    # existing road separation
    if np.any(road_mask):
        d=distance_transform_edt(~road_mask).astype(np.float32)*STEP
        rad=10.0 if kind=='trail' else 18.0
        wgt=15.0 if kind=='trail' else 350.0
        pen=1.0+np.clip((rad-d)/rad,0.0,1.0)*wgt
        # exempt start/end neighbourhoods
        sd=np.hypot(XX-route_start[0],ZZ-route_start[1]); ed=np.hypot(XX-route_end[0],ZZ-route_end[1])
        ex_rad=24.0 if kind!='trail' else 20.0
        pen=np.where((sd<ex_rad)|(ed<ex_rad),1.0,pen)
        base*=pen.astype(np.float32)
    # make sure start/end cells are affordable
    siz, six=world_to_grid(*route_start); eiz, eix=world_to_grid(*route_end)
    base[siz,six]=min(base[siz,six],1.0)
    base[eiz,eix]=min(base[eiz,eix],1.0)
    # ensure start can leave through carved/outward or flat area even if near obstacle
    for iz in range(max(0,siz-1),min(GZ,siz+2)):
        for ix in range(max(0,six-1),min(GX,six+2)):
            if base[iz,ix]>1e5 and np.hypot(xs[ix]-route_start[0],zs[iz]-route_start[1])<STEP*1.5:
                base[iz,ix]=1.0
    for iz in range(max(0,eiz-1),min(GZ,eiz+2)):
        for ix in range(max(0,eix-1),min(GX,eix+2)):
            if base[iz,ix]>1e5 and np.hypot(xs[ix]-route_end[0],zs[iz]-route_end[1])<STEP*1.5:
                base[iz,ix]=1.0
    Hl=HG.reshape(-1).astype(np.float64).tolist(); Bl=base.reshape(-1).astype(np.float64).tolist()
    start_i=siz*GX+six; end_i=eiz*GX+eix
    g=[float('inf')]*N; g[start_i]=0.0
    came=[-1]*N
    h0=math.hypot(xs[six]-route_end[0],zs[siz]-route_end[1])
    heap=[(h0*1.12,0.0,start_i)]
    nb=[(-1,0,1.0),(1,0,1.0),(0,-1,1.0),(0,1,1.0),(-1,-1,1.4142),(1,-1,1.4142),(-1,1,1.4142),(1,1,1.4142)]
    visited=0
    while heap:
        f,gc,ci=heapq.heappop(heap)
        if gc>g[ci]+1e-9: continue
        if ci==end_i: break
        visited+=1
        cz=ci//GX; cx=ci-cz*GX; hc=Hl[ci]; bc=Bl[ci]
        if bc>5e5: continue
        for dz,dx,mult in nb:
            nz=cz+dz; nx=cx+dx
            if nz<0 or nz>=GZ or nx<0 or nx>=GX: continue
            ni=nz*GX+nx
            bn=Bl[ni]
            if bn>5e5: continue
            dist=STEP*mult
            grade=abs(Hl[ni]-hc)/dist
            s=grade/lim
            pen=1.0+11.0*s*s+900.0*max(0.0,s-1.0)**2
            if s>2.4: pen+=4000.0
            step=dist*pen*0.5*(bc+bn)
            ng=gc+step
            if ng<g[ni]-1e-9:
                g[ni]=ng; came[ni]=ci
                h=math.hypot(xs[nx]-route_end[0],zs[nz]-route_end[1])*1.12
                heapq.heappush(heap,(ng+h,ng,ni))
    if came[end_i]<0:
        print(f"  A* FAILED {name} {kind} visited={visited} t={time.time()-t0:.1f}s")
        return None
    # reconstruct
    path=[]; ci=end_i
    while ci>=0:
        cz=ci//GX; cx=ci-cz*GX; path.append((xs[cx],zs[cz])); ci=came[ci]
    path.reverse()
    path[0]=route_start; path[-1]=route_end
    accept={'highway':0.100,'sealed':0.122,'gravel':0.160,'4wd':0.190,'trail':0.275}.get(kind,0.16)
    best=None; sm=None
    sinfo=(sg_id,sg) if sg is not None else None
    einfo=(eg_id,eg) if eg is not None else None
    for passes in (2,1,0):
        cand=smooth_resample(path,passes=passes)
        cand=linearize_gate_approaches(cand,sinfo,einfo)
        mg,_=max_grade_path(cand)
        if best is None or mg<best[0]: best=(mg,cand)
        if mg<=accept:
            sm=cand; break
    if sm is None:
        sm=best[1]
    sm=np.array(sm,dtype=np.float64)
    plen=sum(math.hypot(sm[i+1,0]-sm[i,0],sm[i+1,1]-sm[i,1]) for i in range(len(sm)-1))
    print(f"  routed {name[:26]:28s} {kind:7s} gridpts={len(path):4d} -> {len(sm):4d} pts  len={plen/1000:5.2f}km maxg={best[0]*100 if sm is best[1] else max_grade_path(sm)[0]*100:4.1f}%  visited={visited:6d} {time.time()-t0:.1f}s")
    return [(float(x),float(z)) for x,z in sm]

# ---------------- plan primary routes ----------------
edges=[]; junctions={}
def add_junction(jid,x,z,r,kind):
    junctions[jid]={'id':jid,'x':round(float(x),3),'z':round(float(z),3),'radius':r,'kind':kind}

def max_grade_path(pts):
    hh=[float(h_at(np.array([p[0]]),np.array([p[1]]))[0]) for p in pts]
    mg=0.0; idx=0
    for i in range(1,len(pts)):
        d=math.hypot(pts[i][0]-pts[i-1][0],pts[i][1]-pts[i-1][1])
        if d>0.1:
            gr=abs(hh[i]-hh[i-1])/d
            if gr>mg:mg=gr; idx=i
    return mg, idx
print('Primary routes...')
lake_full=astar(GATES['lakeside_s']['pos'], GATES['southfield_n']['pos'], 'highway', None, 'LAKE HIGHWAY')
assert lake_full is not None
# arc parametrization
def arc_len(pts):
    seg=[0.0]
    for i in range(1,len(pts)): seg.append(seg[-1]+math.hypot(pts[i][0]-pts[i-1][0],pts[i][1]-pts[i-1][1]))
    return seg
def point_at_arc(pts,arc,s):
    if s<=0:return pts[0]
    if s>=arc[-1]:return pts[-1]
    for i in range(1,len(arc)):
        if arc[i]>=s:
            t=(s-arc[i-1])/max(arc[i]-arc[i-1],1e-6); return (pts[i-1][0]+(pts[i][0]-pts[i-1][0])*t, pts[i-1][1]+(pts[i][1]-pts[i-1][1])*t)
    return pts[-1]
def closest_on_path(pts, target):
    best=None;bd=1e18
    for p in pts:
        d=(p[0]-target[0])**2+(p[1]-target[1])**2
        if d<bd:bd=d;best=p
    return best
la=arc_len(lake_full); L=la[-1]
J_B=point_at_arc(lake_full,la,480.0)
# J_R near old south junction / south-east of lake; choose point on path nearest (1775,3900)? old junction (1775,4212)
J_R=closest_on_path(lake_full,(1775.0,4050.0))
J_S=point_at_arc(lake_full,la,L-420.0)
for jid,jpt,rad,kind in [('j_b',J_B,9.5,'highway'),('j_r',J_R,9.5,'highway'),('j_s',J_S,9.5,'highway')]:
    add_junction(jid,jpt[0],jpt[1],rad,kind)
# helper to split path at ordered world points on it (by projection index along original polyline)
def split_path_at(pts, nodes):
    # nodes: list of (node_id, (x,z)); split ordered by nearest arc position
    ar=arc_len(pts)
    pos=[]
    for nid,(nx,nz) in nodes:
        bd=1e18; bi=0
        for i,p in enumerate(pts):
            d=(p[0]-nx)**2+(p[1]-nz)**2
            if d<bd: bd=d;bi=i
        pos.append((ar[bi],nid,(nx,nz),bi))
    pos.sort(key=lambda z:z[0])
    out=[]; prev_i=0; prev_node=None
    for k,(s,nid,pt,bi) in enumerate(pos):
        seg=pts[prev_i:bi+1]
        if len(seg)<2: seg=[pt,pt]
        seg[0]=pts[prev_i] if prev_node is None else prev_node[1]
        seg[-1]=pt
        if prev_node is not None: out.append((prev_node[0],nid,seg))
        prev_node=(nid,pt);prev_i=bi
    # last to end
    seg=pts[prev_i:]+[]
    seg[0]=prev_node[1]; seg[-1]=pts[-1]
    out.append((prev_node[0],'southfield_n',seg))
    return out
# lake segments: lakeside_s -> j_b -> j_r -> j_s -> southfield_n
lake_nodes=[('j_b',J_B),('j_r',J_R),('j_s',J_S)]
last_i=0; prev_node=('lakeside_s',GATES['lakeside_s']['pos']); prev_pt=GATES['lakeside_s']['pos']
# build ordered splits manually
def make_segments(pts, start_node, start_pt, mid_nodes, end_node, end_pt):
    ar=arc_len(pts); out=[]; prev_idx=0; prev_nid=start_node; prev_p=start_pt; prev_s=0.0
    for nid,pt in mid_nodes:
        # find index nearest by arc (search from prev_idx onward)
        bd=1e18;bi=prev_idx
        for i in range(prev_idx,len(pts)):
            d=(pts[i][0]-pt[0])**2+(pts[i][1]-pt[1])**2
            if d<bd:bd=d;bi=i
        seg=pts[prev_idx:bi+1]
        seg[0]=prev_p; seg[-1]=pt
        out.append((prev_nid,nid,seg))
        prev_idx=bi;prev_nid=nid;prev_p=pt
    seg=pts[prev_idx:]
    seg[0]=prev_p;seg[-1]=end_pt
    out.append((prev_nid,end_node,seg))
    return out
segs=make_segments(lake_full,'lakeside_s',GATES['lakeside_s']['pos'],lake_nodes,'southfield_n',GATES['southfield_n']['pos'])
for a,b,pts in segs: edges.append({'name':'湖岸公路 LAKE HIGHWAY','kind':'highway','start':a,'end':b,'pts':pts})

# Basin Highway: j_b -> Tussock NE
# determine outward direction at Tussock NE for approach: route ends at gateway
basin_full=astar(J_B, GATES['tussock_ne']['pos'], 'highway', None, 'BASIN HIGHWAY')
assert basin_full is not None
# choose J_W (Wind Ridge junction) on basin path roughly nearest to (4900,500)
ba=arc_len(basin_full); BL=ba[-1]
J_W=point_at_arc(basin_full,ba,max(250.0, min(BL-350.0, BL*0.58)))
add_junction('j_w',J_W[0],J_W[1],9.5,'highway')
bsegs=make_segments(basin_full,'j_b',J_B,[('j_w',J_W)],'tussock_ne',GATES['tussock_ne']['pos'])
for a,b,pts in bsegs: edges.append({'name':'盆地公路 BASIN HIGHWAY','kind':'highway','start':a,'end':b,'pts':pts})
# commit primary road masks before branches
for e in edges: road_mask |= rasterize(e['pts'],width_px=2)

# pick parking spots helper
def gentle_point_near(px,pz,radii=(16,19,23,28,34),angles=None):
    if angles is None: angles=[i*math.pi/12 for i in range(24)]
    best=None;bscore=1e18
    for R in radii:
        for a in angles:
            x=px+math.cos(a)*R; z=pz+math.sin(a)*R
            # inside forbidden water/town/obstacle? reject
            iz,ix=world_to_grid(x,z)
            if iz<0 or iz>=GZ or ix<0 or ix>=GX: continue
            if forbidden_soft[iz,ix] or BASE_OBSTACLE[iz,ix]: continue
            # fine bilinear local slope around the parking spot (8 m baseline)
            def HH(aa,bb): return float(h_at(np.array([aa]),np.array([bb]))[0])
            gx=(HH(x+5,z)-HH(x-5,z))/10.0; gz=(HH(x,z+5)-HH(x,z-5))/10.0
            g=math.hypot(gx,gz)
            score=g*3000.0+(R-radii[0])*0.5
            if score<bscore: bscore=score; best=(x,z)
    if best is None: best=(px+radii[0],pz)
    return best

rain_camp=[p for p in META['pois'] if p.get('id')=='rainforest_hut'][0] # placeholder
rain_camp=[p for p in META['pois'] if '雨林入口营地' in p.get('name','') or p.get('name')=='雨林入口营地']
if not rain_camp:
    rain_camp=[p for p in META['pois'] if p.get('kind')=='camp' and abs(float(p['x'])+3637.5)<50][0]
rain_camp=rain_camp[0]
rain_end=gentle_point_near(float(rain_camp['x']),float(rain_camp['z']),radii=(17,21,26,32))
add_junction('rainforest_parking',rain_end[0],rain_end[1],0.0,'none')

# South Loop (sealed): Tussock S -> J_S, corridor old East Hills/South Loop
corridor_eh=old_road_world('东丘环线 EAST HILLS LOOP') or old_road_world('南岸环线 SOUTH LOOP')
south=astar(GATES['tussock_s']['pos'], J_S, 'sealed', corridor_eh, 'SOUTH LOOP')
assert south is not None
edges.append({'name':'南岸环线 SOUTH LOOP','kind':'sealed','start':'tussock_s','end':'j_s','pts':south})
road_mask |= rasterize(south,width_px=2)

# Ferry Road (sealed): Southfield S -> South Ferry
ferry_poi=[p for p in META['pois'] if p.get('id')=='south_ferry' or p.get('name')=='南岸渡口'][0]
ferry_pt=(float(ferry_poi['x']),float(ferry_poi['z']))
ferry=astar(GATES['southfield_s']['pos'], ferry_pt, 'sealed', old_road_world('渡口公路 FERRY RD'), 'FERRY RD')
assert ferry is not None
_mgf,_=max_grade_path(ferry)
if _mgf>0.122:
    print('  ferry corridor grade %.1f%% -> retry without corridor'%(_mgf*100))
    f2=astar(GATES['southfield_s']['pos'], ferry_pt, 'sealed', None, 'FERRY RD(no corridor)')
    if f2 is not None and max_grade_path(f2)[0]<_mgf:
        ferry=f2
edges.append({'name':'渡口公路 FERRY RD','kind':'sealed','start':'southfield_s','end':'south_ferry','pts':ferry})
road_mask |= rasterize(ferry,width_px=2)

# Glacier Valley Road (sealed): Lakeside N -> 湖谷营地 parking (gentle valley road; tarn trail continues)
camp_poi=None
for p in META['pois']:
    if p.get('kind')=='camp' and abs(float(p['x'])+262.5)<80 and abs(float(p['z'])+1350)<80:
        camp_poi=p; break
if camp_poi is None:
    camp_poi=[p for p in META['pois'] if p.get('kind')=='camp' and float(p['z'])<-1000][0]
camp_px,camp_pz=float(camp_poi['x']),float(camp_poi['z'])
valley_end=gentle_point_near(camp_px,camp_pz,radii=(15,18,22))
add_junction('glacier_valley_parking',valley_end[0],valley_end[1],0.0,'none')
valley=astar(GATES['lakeside_n']['pos'], valley_end, 'sealed', None, 'GLACIER VALLEY RD')
vkind='sealed'
if valley is not None:
    mg,_=max_grade_path(valley)
    if mg>0.135:
        v2=astar(GATES['lakeside_n']['pos'], valley_end, 'gravel', None, 'GLACIER VALLEY RD(gravel)')
        if v2 is not None:
            mg2,_=max_grade_path(v2)
            if mg2<mg: valley=v2; vkind='gravel'
    edges.append({'name':'湖谷公路 GLACIER VALLEY RD','kind':vkind,'start':'lakeside_n','end':'glacier_valley_parking','pts':valley})
    road_mask |= rasterize(valley,width_px=2)

# Rainforest Road (gravel): J_R -> Rainforest Entrance Camp parking
corridor_rain=[p for p in old_road_world('雨林碎石路 RAINFOREST RD') if p[0]>-4250.0]
rain=astar(J_R, rain_end, 'gravel', corridor_rain, 'RAINFOREST RD')
if rain is None:
    rain=astar(J_R, rain_end, 'gravel', None, 'RAINFOREST RD(no corridor)')
assert rain is not None
mg,_=max_grade_path(rain)
# remote rainforest access is a 4WD dirt track; it was routed with the tighter gravel
# slope target, so its grade is comfortably gentle for 4WD as well.
rkind='4wd'
edges.append({'name':'雨林越野路 RAINFOREST TRACK','kind':'4wd','start':'j_r','end':'rainforest_parking','pts':rain})
road_mask |= rasterize(rain,width_px=2)

# Wind Ridge Road (gravel): J_W -> Wind Farm POI
wind=[p for p in META['pois'] if p.get('name')=='风脊风电场' or p.get('kind')=='wind'][0]
wind_pt=(float(wind['x']),float(wind['z']))
windr=astar(J_W, wind_pt, 'gravel', None, 'WIND RIDGE RD')
assert windr is not None
mg,_=max_grade_path(windr)
if mg>0.20:
    print('  wind ridge grade %.1f%% -> try 4wd'%(mg*100))
    g2=astar(J_W, wind_pt, '4wd', None, 'WIND RIDGE RD(4wd)')
    if g2 is not None: windr=g2; edges.append({'name':'风脊越野路 WIND RIDGE RD','kind':'4wd','start':'j_w','end':'wind_farm','pts':windr})
    else: edges.append({'name':'风脊碎石路 WIND RIDGE RD','kind':'gravel','start':'j_w','end':'wind_farm','pts':windr})
else:
    edges.append({'name':'风脊碎石路 WIND RIDGE RD','kind':'gravel','start':'j_w','end':'wind_farm','pts':windr})
road_mask |= rasterize(windr,width_px=2)

# Trails
print('Trails...')
# tarn shore endpoint: outside tarn water circle, toward the camp/valley side (east/southeast of tarn)
tcx,tcz=float(TARN['x']),float(TARN['z']); trd=float(TARN.get('radius',112.0))
dir_to_camp=((camp_px-tcx),(camp_pz-tcz)); dl=math.hypot(*dir_to_camp); dir_to_camp=(dir_to_camp[0]/dl,dir_to_camp[1]/dl)
tarn_end=None; best_score=1e18
for ang in np.linspace(-0.9,0.9,19):
    ca,sa=math.cos(ang),math.sin(ang)
    dx=dir_to_camp[0]*ca-dir_to_camp[1]*sa; dz=dir_to_camp[0]*sa+dir_to_camp[1]*ca
    for extra in (16.0,22.0,30.0):
        px=tcx+dx*(trd+extra); pz=tcz+dz*(trd+extra)
        iz,ix=world_to_grid(px,pz)
        if forbidden_soft[iz,ix] or BASE_OBSTACLE[iz,ix]: continue
        sc=abs(extra-18.0)*0.2+abs(ang)*6.0
        if sc<best_score: best_score=sc; tarn_end=(px,pz)
if tarn_end is None: tarn_end=(tcx+dir_to_camp[0]*(trd+22.0), tcz+dir_to_camp[1]*(trd+22.0))
add_junction('tarn_shore',tarn_end[0],tarn_end[1],0.0,'none')
trail_specs=[
 ('湖西步道 LAKE WEST TRACK','trail_start',(-165.0,-37.5),'trail_end',(825.0,4337.5),'湖西步道 LAKE WEST TRACK'),
 ('牧场河岸步道 PASTURE RIVER TRACK','trail_start',(3420.0,5505.0),'trail_end',(3225.0,6237.5),'牧场河岸步道 PASTURE RIVER TRACK'),
 ('山脊观景步道 RIDGE VIEW TRACK','wind_farm',wind_pt,'ridge_view',(5875.0,-1012.5),'山脊观景步道 RIDGE VIEW TRACK'),
 ('镜湖步道 TARN TRACK','glacier_valley_parking',valley_end,'tarn_shore',tarn_end,None),
]
for name,sid,st,eid,en,corr_name in trail_specs:
    corr=old_road_world(corr_name) if corr_name else None
    tr=astar(st,en,'trail',corr,name)
    if tr is None:
        tr=astar(st,en,'trail',None,name)
    assert tr is not None, name
    edges.append({'name':name,'kind':'trail','start':sid,'end':eid,'pts':tr})

# ---------------- validation ----------------
print('Validation...')
def in_gate_corridor(px,pz):
    for g in GATES.values():
        gx,gz=g['pos']; ox,oz=g['out']
        dx=px-gx; dz=pz-gz
        along=dx*ox+dz*oz; perp=abs(dx*oz-dz*ox)
        if along>=-3.0 and perp<=15.0: return True
    return False
TOWN_BUILDINGS={
 'lakeside':[(195,196,242,232),(192,155,228,182),(108,170,141,197),(190,102,218,124),(108,88,140,110),(82,138,108,162)],
 'tussock':[(184,148,238,188),(160,78,196,108),(222,66,278,106),(88,132,128,162),(102,84,132,110)],
 'southfield':[(190,140,246,178),(82,162,140,202),(166,94,196,120),(162,34,200,56),(206,46,234,68),(64,70,102,96),(204,196,230,216)],
}
def lp_world(t,lx,ly):
    ax=0.0 if t['id']=='lakeside' else float(t['main_x'])
    return (ax+(lx-150.0), float(t['main_z'])-(ly-125.0))
BUILDING_RECTS=[]
for t in META['towns']:
    for (x0,y0,x1,y1) in TOWN_BUILDINGS[t['id']]:
        # local x right (+world x), local y south -> world z? lp: z=main_z-(ly-125) => ly larger -> z smaller; y0..y1 maps z1? use min/max
        ax0,az0=lp_world(t,x0,y0); ax1,az1=lp_world(t,x1,y1)
        BUILDING_RECTS.append((t['id'],min(ax0,ax1)-2.2,min(az0,az1)-2.2,max(ax0,ax1)+2.2,max(az0,az1)+2.2))
TOWN_PROPS=[ # fuel pumps / silos / old rail platform / ruins / signs positions approx (world/local), radius
]
for t in META['towns']:
    # fuel pumps (silos/large props)
    if t['id']=='lakeside':
        for lx,ly,r in [(162,181,2.4)]: TOWN_PROPS.append((t['id'],*lp_world(t,lx,ly),r))
    elif t['id']=='tussock':
        for lx,ly,r in [(137,91,2.4),(288,88,2.1),(301,88,2.1),(255,111,5.5),(238,237,0)]: TOWN_PROPS.append((t['id'],*lp_world(t,lx,ly),r))
    elif t['id']=='southfield':
        for lx,ly,r in [(160,184,2.2),(173,184,2.2),(83,83,5.5)]: TOWN_PROPS.append((t['id'],*lp_world(t,lx,ly),r))
def in_town_rect(px,pz,margin=2.0):
    for tid,x0,z0,x1,z1 in BUILDING_RECTS:
        if x0-margin<=px<=x1+margin and z0-margin<=pz<=z1+margin:
            if in_gate_corridor(px,pz): return False
            return True
    for tid,x,z,r in TOWN_PROPS:
        if r>0 and math.hypot(px-x,pz-z)<r:
            if in_gate_corridor(px,pz): return False
            return True
    return False
def point_obstacle(px,pz):
    if in_gate_corridor(px,pz): return None
    for x,z,r,name in poi_circles:
        if math.hypot(px-x,pz-z)<r-1.5: return name
    return None
report=[]
for e in edges:
    pts=e['pts']; kind=e['kind']; mg,mi=max_grade_path(pts)
    bad_town=sum(1 for p in pts if in_town_rect(p[0],p[1]))
    bad_poi=[]; bad_forb=0
    for p in pts:
        iz,ix=world_to_grid(p[0],p[1])
        if forbidden_soft[iz,ix]: bad_forb+=1
        ob=point_obstacle(p[0],p[1])
        if ob and not (e['start'].endswith('_parking') or e['end'].endswith('_parking')):
            bad_poi.append(ob)
    lim={'highway':0.10,'sealed':0.15,'gravel':0.17,'4wd':0.20,'trail':0.30}.get(kind,0.15)
    status='OK' if (mg<=lim+1e-3 and bad_town==0 and bad_forb==0 and not bad_poi) else 'CHECK'
    print(f"  {e['name'][:26]:28s} {kind:7s} {e['start']:>18s}->{e['end']:<18s} pts={len(pts):4d} len={sum(math.hypot(pts[i+1][0]-pts[i][0],pts[i+1][1]-pts[i][1]) for i in range(len(pts)-1))/1000:5.2f}km maxgrade={mg*100:5.1f}% townpts={bad_town} forb={bad_forb} poi={sorted(set(bad_poi))[:2]} [{status}]")
    report.append({'name':e['name'],'kind':kind,'max_grade':round(mg*100,1),'status':status})

# pairwise segment intersections (excluding shared junction endpoints)
def seg_int(a,b,c,d):
    def cr(o,p,q): return (p[0]-o[0])*(q[1]-o[1])-(p[1]-o[1])*(q[0]-o[0])
    d1=cr(a,b,c);d2=cr(a,b,d);d3=cr(c,d,a);d4=cr(c,d,b)
    return ((d1>0)!=(d2>0)) and ((d3>0)!=(d4>0))
# simpler: rasterize each edge and check overlap proximity excluding endpoints
crossings=[]
for i in range(len(edges)):
    for j in range(i+1,len(edges)):
        ei,ej=edges[i],edges[j]
        # skip shared junction ids or endpoints very close (road->trail at same POI)
        if {ei['start'],ei['end']} & {ej['start'],ej['end']}: continue
        def near_end(a,b): return math.hypot(a[0]-b[0],a[1]-b[1])<40.0
        if near_end(ei['pts'][0],ej['pts'][0]) or near_end(ei['pts'][0],ej['pts'][-1]) or near_end(ei['pts'][-1],ej['pts'][0]) or near_end(ei['pts'][-1],ej['pts'][-1]): continue
        if ei['kind']=='trail' or ej['kind']=='trail': pass
        pi=ei['pts'][::3]; pj=ej['pts'][::3]
        hit=False
        for a in range(len(pi)-1):
            for b in range(len(pj)-1):
                if seg_int(pi[a],pi[a+1],pj[b],pj[b+1]): hit=True;break
            if hit: break
        if hit: crossings.append((ei['name'],ej['name']))
print('crossings(no shared node):',crossings)

# ---------------- output JSON ----------------
def w2d(wx,wz): return [round(6.36+wx/1250.0,5), round(5.67-wz/1250.0,5)]
out={
  'junctions':[junctions[k] for k in junctions],
  'roads':[{'name':e['name'],'kind':e['kind'],'start':e['start'],'end':e['end'],'pts_world':[[round(x,3),round(z,3)] for x,z in e['pts']],'pts_design':[w2d(x,z) for x,z in e['pts']]} for e in edges],
  'report':report,
}
json.dump(out,open(os.path.join(HERE,'road_network_v4.json'),'w'),ensure_ascii=False,indent=1)
print('saved road_network_v4.json roads',len(edges),'junctions',len(junctions))

# preview
prev=Image.open(os.path.join(OUT,'nz_south_map_ui.png')).convert('RGB'); d=ImageDraw.Draw(prev)
cols={'highway':(255,215,70),'sealed':(255,140,70),'gravel':(150,210,140),'4wd':(180,130,90),'trail':(235,235,255)}
for e in edges:
    xy=[((x-MINX)/WM*1760,(z-MINZ)/HM*1100) for x,z in e['pts']]
    d.line(xy,fill=cols.get(e['kind'],(255,255,255)),width=4 if e['kind'] in ('highway','sealed') else (3 if e['kind']=='gravel' else 2))
for j in junctions.values():
    x=(j['x']-MINX)/WM*1760; y=(j['z']-MINZ)/HM*1100
    if j['radius']>0: d.ellipse([x-7,y-7,x+7,y+7],outline=(255,255,255),width=2)
prev.resize((1280,800)).save('/tmp/road_v4_preview.png')
