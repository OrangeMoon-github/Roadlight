#!/usr/bin/env python3
"""Bake the approved v2 design map into in-game assets:
- data/map/nz_south_height.bin  float32 world heights (m, row0 = north, 1600x1000)
- data/map/nz_south_albedo.png 1616x1000? macro terrain albedo (1600x1000)
- data/map/nz_south_water.png  RGBA masks: R sea, G lake Waka, B lake Glacier, A mist lake
- data/map/nz_south_world.json roads/towns/POIs/water/POI world coordinates
"""
import json, math, os, sys
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..'))
sys.path.insert(0, HERE)
import generate_map as g
import compose as c

OUT = os.path.join(ROOT, 'data', 'map')
os.makedirs(OUT, exist_ok=True)

ORIGIN_X, ORIGIN_Y = 6.36, 5.67
S = 1250.0  # meters per design unit (12.8 * 1250 = 16 km; 8 * 1250 = 10 km)
W, H = g.W, g.H
DESIGN_X, DESIGN_Y = g.KM_X, g.KM_Y
Z_STEP = 10.0 / S  # 10 m sample step in design units
BASE_H = 318.0  # design elevation (m) of Lakeside town pad / world origin
VS = 0.42       # vertical compression around BASE_H applied before roads/pads/world export

def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)

def design_to_world(dx, dy):
    return ((dx - ORIGIN_X) * S, -(dy - ORIGIN_Y) * S)

def world_to_design(wx, wz):
    return (ORIGIN_X + wx / S, ORIGIN_Y - wz / S)

def sample_h(h, xs, ys):
    # bilinear sample height at design coordinates
    xs = np.asarray(xs, dtype=np.float64); ys = np.asarray(ys, dtype=np.float64)
    ix = xs / DESIGN_X * (W - 1); iy = (1.0 - ys / DESIGN_Y) * (H - 1)
    ix = np.clip(ix, 0, W - 1.001); iy = np.clip(iy, 0, H - 1.001)
    x0 = np.floor(ix).astype(int); y0 = np.floor(iy).astype(int)
    fx = ix - x0; fy = iy - y0
    h00 = h[y0, x0]; h10 = h[y0, x0 + 1]; h01 = h[y0 + 1, x0]; h11 = h[y0 + 1, x0 + 1]
    return (h00 * (1 - fx) + h10 * fx) * (1 - fy) + (h01 * (1 - fx) + h11 * fx) * fy

def sample_mask(mask, xs, ys):
    xs = np.asarray(xs); ys = np.asarray(ys)
    ix = np.clip((xs / DESIGN_X * (W - 1)).astype(int), 0, W - 1)
    iy = np.clip(((1.0 - ys / DESIGN_Y) * (H - 1)).astype(int), 0, H - 1)
    return mask[iy, ix]

def resample_dense(pts, step_design=Z_STEP):
    dense = g.resample_polyline(pts, step_design)
    clean = [dense[0]]
    for p in dense[1:]:
        if math.hypot(p[0] - clean[-1][0], p[1] - clean[-1][1]) > step_design * 0.3:
            clean.append(p)
    if len(clean) > 1 and math.hypot(clean[-1][0] - dense[-1][0], clean[-1][1] - dense[-1][1]) < step_design * 0.05:
        clean[-1] = dense[-1]
    elif dense[-1] != clean[-1]:
        clean.append(dense[-1])
    return clean

def main():
    print('building design terrain...')
    h0, m, X, Y = g.build_terrain()
    water_any = m['sea'] | m['waka_water'] | m['glacier_water'] | m['tarn_mask'] | m['fiord_water'] | m['streams_mask']
    water_any = water_any | (m['river_g_d'] <= m['river_g_w'] * 1.25) | (m['river_w_d'] <= m['river_w_w'] * 1.25)
    # terrain macro albedo from unflattened design terrain
    terrain_img, _ = g.render_terrain(h0, m, X, Y)
    terrain_img.save(os.path.join(OUT, 'nz_south_albedo.png'))

    # water masks png
    wm = np.zeros((H, W, 4), dtype=np.uint8)
    wm[..., 0] = np.where(m['sea'], 255, 0)
    wm[..., 1] = np.where(m['waka_water'], 255, 0)
    wm[..., 2] = np.where(m['glacier_water'], 255, 0)
    wm[..., 3] = np.where(m['fiord_water'], 255, 0)  # mist lake
    Image.fromarray(wm, 'RGBA').save(os.path.join(OUT, 'nz_south_water.png'))

    # ---------------- elevation grid (design units), float64 ----------------
    def blur2d(a, r=2):
        k = np.ones(2 * r + 1) / (2 * r + 1)
        out = np.pad(a.astype(np.float64), ((0, 0), (r, r)), mode='edge')
        out = np.apply_along_axis(lambda m: np.convolve(m, k, mode='valid'), 1, out)
        out = np.pad(out, ((r, r), (0, 0)), mode='edge')
        out = np.apply_along_axis(lambda m: np.convolve(m, k, mode='valid'), 0, out)
        return out
    h = blur2d(h0, 3)
    # compress the whole design elevation field around the Lakeside pad height so
    # road profiles, town pads, water levels and exported world heights stay consistent
    h = BASE_H + (h - BASE_H) * VS
    h_nat = h.copy()   # untouched natural compressed terrain (for terrain-following roads)
    gx = np.linspace(0, DESIGN_X, W)
    gy = np.linspace(0, DESIGN_Y, H)      # row 0 = north y=8, row H-1 = south y=0
    GX, GY = np.meshgrid(gx, gy)
    # NOTE: gx/gy arrays: row index increases -> y decreases; build matching array
    gy_row = np.linspace(DESIGN_Y, 0.0, H)
    GX, GY = np.meshgrid(gx, gy_row)

    # ---------------- town pads ----------------
    town_defs = [
        {'id': 'lakeside', 'name': '湖湾镇', 'en': 'LAKESIDE', 'station': 0, 'cx': 6.38, 'cy': 5.70,
         'pad_cx': 6.368, 'pad_cy': 5.67, 'half_x': 220.0, 'half_y': 200.0, 'blend': 130.0,
         'sheet_x': 6.38, 'sheet_y': 5.70},
        {'id': 'tussock', 'name': '金草镇', 'en': 'TUSSOCK CREEK', 'station': 1, 'cx': 9.62, 'cy': 4.49,
         'pad_cx': 9.62, 'pad_cy': 4.49, 'half_x': 220.0, 'half_y': 200.0, 'blend': 130.0,
         'sheet_x': 9.62, 'sheet_y': 4.49},
        {'id': 'southfield', 'name': '南岸牧场', 'en': 'SOUTHFIELD', 'station': 2, 'cx': 9.22, 'cy': 1.39,
         'pad_cx': 9.22, 'pad_cy': 1.39, 'half_x': 220.0, 'half_y': 200.0, 'blend': 130.0,
         'sheet_x': 9.22, 'sheet_y': 1.39},
    ]
    hub_h = BASE_H
    for t in town_defs:
        if t['id'] == 'lakeside':
            t['pad_h'] = hub_h
        else:
            t['pad_h'] = float(sample_h(h, t['pad_cx'], t['pad_cy']))
    print('hub_h', hub_h, 'town heights', [(t['id'], round(t['pad_h'], 1)) for t in town_defs])

    def pad_weight(t, Xg, Yg):
        hx = t['half_x'] / S; hy = t['half_y'] / S; bl = t['blend'] / S
        # rounded rectangle distance approximation in design units
        dx = np.maximum(np.abs(Xg - t['pad_cx']) - hx, 0.0)
        dy = np.maximum(np.abs(Yg - t['pad_cy']) - hy, 0.0)
        d = np.sqrt(dx * dx + dy * dy)
        return 1.0 - smoothstep(0.0, bl, d)

    # ---------------- town pad flattening (before roads) ----------------
    for t in town_defs:
        w = pad_weight(t, GX, GY)
        sel = w > 0.002
        h[sel] = h[sel] * (1 - w[sel]) + t['pad_h'] * w[sel]

    # ---------------- roads: curated network v4 (two-pass profiles + horizontal roadbed) ----------------
    order = {'highway': 0, 'sealed': 1, 'gravel': 2, '4wd': 3, 'trail': 4}
    routes_v4=os.path.join(HERE,'road_network_v4.json')
    if os.path.exists(routes_v4):
        net=json.load(open(routes_v4,encoding='utf-8'))
        road_src=[]
        for r in net['roads']:
            pts=[(ORIGIN_X + float(w[0])/S, ORIGIN_Y - float(w[1])/S) for w in r['pts_world']]
            road_src.append({'name':r['name'],'kind':r['kind'],'pts':pts,'start':r.get('start',''),'end':r.get('end','')})
        junctions_src=net.get('junctions',[])
        print('using curated road network v4')
    else:
        road_src=[]
        for r in c.ROADS:
            road_src.append({'name':r['name'],'kind':r['kind'],'pts':r['pts'],'start':'','end':''})
        junctions_src=[]
    roads_sorted = sorted(road_src, key=lambda r: (order.get(r['kind'], 9), road_src.index(r)))
    HALF_R = {'highway': 6.2, 'sealed': 5.0, 'gravel': 4.0, '4wd': 3.2, 'trail': 0.0}
    BLEND_R = {'highway': 17.0, 'sealed': 14.0, 'gravel': 12.0, '4wd': 10.0, 'trail': 0.0}
    def box_smooth(v, win):
        k = np.ones(win) / win
        vv = np.pad(v, (win // 2, win // 2), mode='edge')
        return np.convolve(vv, k, mode='valid')[:len(v)]
    h_base = h.copy()   # pre-road terrain (town pads included) -> identical junction/gateway heights
    road_data = []
    for road in roads_sorted:
        kind = road['kind']
        dense = resample_dense(road['pts'], Z_STEP)
        xs = np.array([p[0] for p in dense]); ys = np.array([p[1] for p in dense])
        xs[0], ys[0] = road['pts'][0][0], road['pts'][0][1]
        xs[-1], ys[-1] = road['pts'][-1][0], road['pts'][-1][1]
        n = len(xs)
        if n < 2: continue
        hs_raw = sample_h(h_base, xs, ys)
        hs = hs_raw.copy()
        if kind != 'trail':
            hs = box_smooth(box_smooth(hs, 5), 5)
            hs[0] = hs_raw[0]; hs[-1] = hs_raw[-1]
        spans = []
        if kind != 'trail':
            inw = sample_mask(water_any, xs, ys)
            i = 0
            while i < n:
                if inw[i]:
                    j = i
                    while j + 1 < n and (inw[j + 1] or (j + 2 < n and inw[j + 2] and not inw[j + 1])):
                        j += 1
                    a = max(1, i - 2); b = min(n - 2, j + 2)
                    if spans and a <= spans[-1][1] + 2:
                        spans[-1] = (spans[-1][0], max(b, spans[-1][1]))
                    else:
                        spans.append((a, b))
                    i = j + 1
                else:
                    i += 1
        bridge_span = np.zeros(n, dtype=bool)
        for a, b in spans:
            ya = float(hs[a]); yb = float(hs[b])
            for k in range(a, b + 1):
                tt = (k - a) / max(b - a, 1)
                hs[k] = ya + (yb - ya) * tt + 0.9 * math.sin(math.pi * tt)
            bridge_span[a + 1:b] = True
        road_data.append({'kind':kind,'name':road['name'],'start':road.get('start',''),'end':road.get('end',''),
                          'xs':xs,'ys':ys,'hs':hs,'final_h':hs.copy(),'bridge_spans':spans,'bridge_span':bridge_span})
    # pass 2: level flat circular aprons around outside junctions first (target = pre-road terrain)
    h_pad=h_base.copy()
    for j in junctions_src:
        rad=float(j.get('radius',0.0))
        if rad<=0.0: continue
        jx=float(j['x']); jz=float(j['z'])
        dxj=ORIGIN_X+jx/S; dyj=ORIGIN_Y-jz/S
        target=float(sample_h(h_base,dxj,dyj))
        flat_d=(rad+1.2)/S; blend_d=12.0/S
        r_px=int(math.ceil((flat_d+blend_d)/DESIGN_X*(W-1)))+1
        ix=dxj/DESIGN_X*(W-1); iy=(DESIGN_Y-dyj)/DESIGN_Y*(H-1)
        ix0=max(0,int(math.floor(ix))-r_px); ix1=min(W-1,int(math.ceil(ix))+r_px)
        iy0=max(0,int(math.floor(iy))-r_px); iy1=min(H-1,int(math.ceil(iy))+r_px)
        subx=gx[ix0:ix1+1][None,:]; suby=gy_row[iy0:iy1+1][:,None]
        dist=np.hypot(subx-dxj,suby-dyj)
        t=np.clip((dist-flat_d)/blend_d,0.0,1.0); w=1.0-t*t*(3.0-2.0*t)
        sub=h_pad[iy0:iy1+1,ix0:ix1+1]
        sub[:]=sub*(1-w)+target*w
    # pass 3: grade horizontal roadbeds by exact nearest-segment projection (no sample overwrite bias):
    # for every grid node near a road, find the closest road segment, interpolate its profile
    # height at the projection point, and blend the terrain to it within half width + shoulder blend.
    best_dist=np.full((H,W),1e9,dtype=np.float32)
    best_y=np.zeros((H,W),dtype=np.float32)
    best_half=np.zeros((H,W),dtype=np.float32)
    best_blend=np.zeros((H,W),dtype=np.float32)
    for rd in road_data:
        kind=rd['kind']
        if kind=='trail': continue
        xs=rd['xs']; ys=rd['ys']; hs=rd['hs']; bridge_span=rd['bridge_span']; n=len(xs)
        half_d=HALF_R.get(kind,4.0)/S; blend_d=BLEND_R.get(kind,14.0)/S; reach=half_d+blend_d
        for k in range(n-1):
            if bridge_span[k] or bridge_span[k+1]: continue
            ax=xs[k]; ay=ys[k]; bx=xs[k+1]; by=ys[k+1]; ha=hs[k]; hb=hs[k+1]
            dx=bx-ax; dy=by-ay; L2=dx*dx+dy*dy
            if L2<1e-10: continue
            ix0=max(0,int(math.floor((min(ax,bx)-reach)/DESIGN_X*(W-1))))
            ix1=min(W-1,int(math.ceil((max(ax,bx)+reach)/DESIGN_X*(W-1))))
            iy0=max(0,int(math.floor((DESIGN_Y-(max(ay,by)+reach))/DESIGN_Y*(H-1))))
            iy1=min(H-1,int(math.ceil((DESIGN_Y-(min(ay,by)-reach))/DESIGN_Y*(H-1))))
            if ix1<ix0 or iy1<iy0: continue
            subx=gx[ix0:ix1+1][None,:]; suby=gy_row[iy0:iy1+1][:,None]
            t=((subx-ax)*dx+(suby-ay)*dy)/L2
            tc=np.clip(t,0.0,1.0)
            dist=np.hypot(subx-(ax+tc*dx),suby-(ay+tc*dy)).astype(np.float32)
            cur=best_dist[iy0:iy1+1,ix0:ix1+1]
            upd=(dist<reach)&(dist<cur)
            if not np.any(upd): continue
            cur[upd]=dist[upd]
            best_y[iy0:iy1+1,ix0:ix1+1][upd]=(ha+(hb-ha)*tc)[upd].astype(np.float32)
            best_half[iy0:iy1+1,ix0:ix1+1][upd]=half_d
            best_blend[iy0:iy1+1,ix0:ix1+1][upd]=blend_d
    near=best_dist<1e8
    if np.any(near):
        bd=best_dist[near]; bh=best_half[near]; bb=np.maximum(best_blend[near],1e-4)
        t=np.clip((bd-bh)/bb,0.0,1.0); w=1.0-t*t*(3.0-2.0*t)
        # never grade into lakes / sea / fiord / tarn; bridges are skipped above
        wm=np.zeros((H,W),dtype=np.float32)
        wm[near]=w
        wm[m['waka_water']|m['glacier_water']|m['fiord_water']|m['sea']]=0.0
        wm*= (~m.get('tarn_mask',np.zeros((H,W),dtype=bool))).astype(np.float32)
        sel=wm>0.004
        h[sel]=h_pad[sel]*(1.0-wm[sel])+best_y[sel]*wm[sel]
        # cells near roads but with zero water-weight keep h_pad (pad grading around junctions)
        dry=near&(~sel)
        h[dry]=h_pad[dry]
    for rd in road_data:
        rd['final_h']=rd['hs'].copy()
    for rd in road_data:
        xs=rd['xs']; ys=rd['ys']; hs=rd['hs']
        seg=np.hypot(np.diff(xs),np.diff(ys))*S
        grades=np.abs(np.diff(hs))/np.maximum(seg,0.05) if len(xs)>1 else np.array([0.0])
        print(f"  road {rd['name'][:24]:26s} {rd['kind']:7s} {rd.get('start','')[:16]:>16s}->{rd.get('end','')[:16]:<16s} n={len(xs):4d} len={seg.sum():6.0f}m maxgrade={grades.max()*100:4.1f}% bridges={len(rd['bridge_spans'])}")

    # ---------------- shift heights to world (Lakeside pad = 0) ----------------
    base = hub_h
    h_world = (h - base).astype(np.float32)
    # optional light smoothing? keep
    raw = h_world.astype('<f4').tobytes()
    with open(os.path.join(OUT, 'nz_south_height.bin'), 'wb') as f:
        f.write(raw)
    print('height bin saved', len(raw), 'bytes; world min/max', float(h_world.min()), float(h_world.max()))

    # ---------------- export world JSON ----------------
    def wpos(dx, dy):
        wx, wz = design_to_world(dx, dy)
        wy = float(sample_h(h, dx, dy) - base)
        return [round(wx, 3), round(wy, 3), round(wz, 3)]
    roads_json = []
    for rd in road_data:
        pts = []
        for k in range(len(rd['xs'])):
            wx, wz = design_to_world(rd['xs'][k], rd['ys'][k])
            wy = float(rd['final_h'][k] - base) + 0.06
            pts.append([round(wx, 2), round(wy, 3), round(wz, 2)])
        bridges=[]
        for a, b in rd.get('bridge_spans', []):
            bpts=[]
            for k in range(a, b + 1):
                wx, wz = design_to_world(rd['xs'][k], rd['ys'][k])
                wy = float(rd['final_h'][k] - base) + 0.06
                bpts.append([round(wx, 2), round(wy, 3), round(wz, 2)])
            bridges.append({'kind': rd['kind'], 'pts': bpts})
        entry={'kind': rd['kind'], 'name': rd['name'], 'start': rd.get('start',''), 'end': rd.get('end',''), 'pts': pts}
        if rd.get('bridge_spans'):
            entry['bridge_ranges'] = [[int(a), int(b)] for a, b in rd['bridge_spans']]
        if bridges: entry['bridges'] = bridges
        roads_json.append(entry)
    towns_json = []
    for t in town_defs:
        wx, wz = design_to_world(t['cx'], t['cy'])
        # local sheet (150,125) maps to main street origin; sheet center (160,125) = center; so origin main street = center.x -10m
        towns_json.append({
            'id': t['id'], 'name': t['name'], 'en': t['en'], 'station': t['station'],
            'x': round(wx, 3), 'z': round(wz, 3), 'y': round(t['pad_h'] - base, 3),
            'main_x': round(wx - 10.0, 3), 'main_z': round(wz, 3),
            'half_w': t['half_x'], 'half_d': t['half_y'],
            'design': [t['cx'], t['cy']],
        })
    # road junctions (T-junctions / intersections outside towns)
    junctions_json=[]
    for j in junctions_src:
        if float(j.get('radius',0.0))<=0.0: continue
        jx=float(j['x']); jz=float(j['z'])
        dx=ORIGIN_X+jx/S; dy=ORIGIN_Y-jz/S
        jy=float(sample_h(h_base,dx,dy)-base)
        junctions_json.append({'id':j['id'],'x':round(jx,3),'y':round(jy,3),'z':round(jz,3),'radius':float(j['radius']),'kind':j.get('kind','highway')})
    # POIs
    pois = []
    for p in c.POIS:
        wx, wy, wz = wpos(p['x'], p['y'])
        pois.append({'id': p['id'], 'name': p['name'], 'en': p.get('en', ''), 'sub': p.get('sub', ''),
                     'kind': 'major', 'icon': p.get('icon', ''), 'x': wx, 'y': wy, 'z': wz})
    for p in c.HALO_POIS:
        wx, wy, wz = wpos(p['x'], p['y'])
        pois.append({'id': p.get('en', p['name']).lower().replace(' ', '_'), 'name': p['name'], 'en': p.get('en', ''),
                     'sub': '', 'kind': p.get('kind', 'poi'), 'icon': p.get('icon') or '', 'x': wx, 'y': wy, 'z': wz})
    for p in c.EXPLORE_POIS:
        wx, wy, wz = wpos(p['x'], p['y'])
        pois.append({'id': p['kind'] + '_' + str(len(pois)), 'name': p['name'], 'en': '', 'sub': '',
                     'kind': p['kind'], 'icon': p['kind'], 'x': wx, 'y': wy, 'z': wz})
    for ev in c.EVENTS:
        wx, wy, wz = wpos(ev['x'], ev['y'])
        pois.append({'id': ev['id'].lower(), 'name': ev['name'], 'en': ev['id'], 'sub': ev.get('note', ''),
                     'kind': 'event', 'icon': 'event', 'x': wx, 'y': wy, 'z': wz})
    # water bodies (world coords + world levels relative base)
    def wl_pts(pts):
        return [[round(design_to_world(x, y)[0], 2), round(design_to_world(x, y)[1], 2)] for x, y in pts]
    def wlc(level):
        return BASE_H + (level - BASE_H) * VS
    water_json = {
        'sea_level': round(wlc(0.0) - base, 3),
        'lakes': [
            {'id': 'waka', 'name': '瓦卡湖', 'level': round(wlc(g.WAKA_LEVEL) - base, 3), 'pts': wl_pts(g.WAKA_PTS), 'widths': [w * S for w in g.WAKA_W],
             'color': '#3fb5b0', 'deep': '#0e6270'},
            {'id': 'glacier', 'name': '冰川湖', 'level': round(wlc(g.GLACIER_LEVEL) - base, 3), 'pts': wl_pts(g.GLACIER_PTS), 'widths': [w * S for w in g.GLACIER_W],
             'color': '#4bc2bd', 'deep': '#166f7e'},
            {'id': 'mist', 'name': '雾湖', 'level': round(wlc(g.MIST_LEVEL) - base, 3), 'pts': wl_pts(g.FIORD_PTS), 'widths': [w * S for w in g.FIORD_W],
             'branch': wl_pts(g.FIORD_BRANCH), 'branch_widths': [.09 * S, .075 * S, .055 * S],
             'color': '#3aa8b0', 'deep': '#0e5364'},
        ],
        'tarn': {'name': '镜湖', 'x': round(design_to_world(5.58, 6.58)[0], 2), 'z': round(design_to_world(5.58, 6.58)[1], 2), 'level': round(wlc(612.0) - base, 3), 'radius': 0.115 * S},
        'rivers': [
            {'id': 'glacier', 'pts': wl_pts(g.RIVER_GLACIER_PTS), 'widths': [max(.035 * S, 22.0) * 0.9 for _ in g.RIVER_GLACIER_PTS]},
            {'id': 'waka', 'pts': wl_pts(g.RIVER_WAKA_PTS), 'widths': [max(.035 * S, 22.0) * 0.9 for _ in g.RIVER_WAKA_PTS]},
        ],
    }
    # bounds in world
    x_min, z_max = design_to_world(0, 0)
    x_max, z_min = design_to_world(DESIGN_X, DESIGN_Y)
    meta = {
        'id': 'nz_south', 'version': 'game-v2.0', 'vertical_scale': VS,
        'grid': {'w': W, 'h': H, 'width_m': DESIGN_X * S, 'height_m': DESIGN_Y * S},
        'world': {'origin_design': [ORIGIN_X, ORIGIN_Y], 'base_elevation_m': round(base, 3),
                  'min_x': round(x_min, 2), 'max_x': round(x_max, 2), 'min_z': round(z_min, 2), 'max_z': round(z_max, 2)},
        'start': {'x': 0.0, 'y': 0.0, 'z': 0.0},
        'towns': towns_json, 'pois': pois, 'roads': roads_json, 'road_junctions': junctions_json, 'water': water_json,
        'height_file': 'nz_south_height.bin', 'albedo_file': 'nz_south_albedo.png', 'water_mask_file': 'nz_south_water.png',
        'reserved_for_later': ['fiord', 'north_island_volcano_geothermal', 'glacier_icefields', 'east_coast_vineyards', 'small_vehicles_folding_bike'],
    }
    with open(os.path.join(OUT, 'nz_south_world.json'), 'w', encoding='utf-8') as f:
        json.dump(meta, f, ensure_ascii=False, separators=(',', ':'))
    print('world json saved; roads', len(roads_json), 'pois', len(pois), 'towns', len(towns_json))
    # stats
    sizes = {f: os.path.getsize(os.path.join(OUT, f)) for f in os.listdir(OUT)}
    print(sizes)

if __name__ == '__main__':
    main()
