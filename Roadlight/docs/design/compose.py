#!/usr/bin/env python3
"""Compose the annotated design sheet, raw heightmap and metadata JSON."""
import json, math, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageEnhance, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import generate_map as g
import annotate_map as a

OUT = os.path.dirname(os.path.abspath(__file__))
MAP_X, MAP_Y, MAP_W, MAP_H = a.MAP_X, a.MAP_Y, a.MAP_W, a.MAP_H
ACT = 1.25  # design units -> actual km (16 x 10 km open block)
ACT_X, ACT_Y = 16.0, 10.0

# ---------------- design content ----------------
ROADS = [
    {'kind': 'highway', 'name': '湖岸公路 LAKE HIGHWAY', 'pts': [
        (6.02, 6.99), (5.62, 6.94), (5.28, 7.12), (5.08, 7.17),
        (5.26, 6.74), (5.34, 6.34), (5.18, 5.98), (5.65, 6.06), (6.12, 5.96), (6.36, 5.67),
        (6.55, 5.20), (6.94, 4.80), (7.18, 4.32), (7.04, 3.86), (6.74, 3.40), (6.88, 3.02),
        (7.34, 2.62), (7.78, 2.30), (8.15, 2.18), (8.55, 1.95), (8.88, 1.66), (9.15, 1.52)]},
    {'kind': 'highway', 'name': '盆地公路 BASIN ROAD', 'pts': [
        (7.78, 2.30), (8.34, 2.42), (8.78, 2.86), (9.04, 3.40), (9.22, 3.98),
        (9.44, 4.56), (9.54, 5.10), (9.50, 5.66), (9.46, 5.96), (9.42, 6.20),
        (9.10, 6.50), (8.45, 6.64), (7.72, 6.60), (7.02, 6.76), (6.42, 6.94), (6.02, 6.99)]},
    {'kind': 'highway', 'name': '云脊山口公路 PASS ROAD', 'pts': [
        (6.46, 8.00), (6.45, 7.72), (6.45, 7.34), (6.22, 7.12), (6.02, 6.99)]},
    {'kind': 'sealed', 'name': '南岸环线 SOUTH LOOP', 'pts': [
        (7.78, 2.30), (8.15, 2.18), (8.55, 1.95), (8.88, 1.66), (9.15, 1.52),
        (9.15, 2.08), (9.02, 2.72), (9.02, 3.32), (9.20, 3.92), (9.44, 4.56)]},
    {'kind': 'sealed', 'name': '渡口公路 FERRY RD', 'pts': [
        (9.15, 1.52), (9.55, 1.22), (10.05, 0.98), (10.62, 0.84), (10.98, 0.78)]},
    {'kind': 'gravel', 'name': '雨林碎石路 RAINFOREST RD', 'pts': [
        (7.78, 2.30), (7.52, 2.23), (7.20, 2.15), (6.92, 2.20), (6.30, 2.30), (5.68, 2.44),
        (5.05, 2.56), (4.42, 2.64), (3.80, 2.70), (3.22, 2.75), (2.76, 2.84),
        (2.50, 2.88), (2.30, 2.90), (2.22, 2.92)]},
    {'kind': 'gravel', 'name': '风脊环线 WIND RIDGE LOOP', 'pts': [
        (9.10, 6.50), (9.62, 6.56), (10.12, 6.48), (10.44, 6.42), (10.72, 6.16),
        (10.68, 5.72), (10.42, 5.48), (10.08, 5.66), (9.72, 5.98), (9.42, 6.20)]},
    {'kind': 'gravel', 'name': '东丘环线 EAST HILLS LOOP', 'pts': [
        (9.44, 4.56), (10.02, 4.12), (10.32, 3.58), (10.22, 3.02), (10.32, 2.54),
        (10.02, 2.04), (9.55, 1.74), (9.15, 1.52)]},
    {'kind': '4wd', 'name': '冰川观景支线 GLACIER LOOKOUT', 'pts': [
        (5.08, 7.17), (4.86, 7.32), (4.62, 7.42)]},
    {'kind': 'trail', 'name': '镜湖步道 TARN TRACK', 'pts': [
        (6.02, 6.99), (5.84, 6.84), (5.74, 6.68), (5.69, 6.63)]},
    {'kind': 'trail', 'name': '瀑布步道 WATERFALL TRACK', 'pts': [
        (3.22, 2.75), (3.08, 3.25), (2.88, 3.82), (2.70, 4.28)]},
    {'kind': 'trail', 'name': '湖西步道 LAKE WEST TRACK', 'pts': [
        (6.36, 5.67), (5.92, 5.98), (5.50, 5.88), (5.38, 5.42), (5.52, 4.98), (5.72, 4.58),
        (5.94, 4.12), (5.88, 3.66), (5.78, 3.25), (6.02, 2.82), (6.55, 2.48), (7.02, 2.20)]},
    {'kind': 'trail', 'name': '雾湖观景步道 MIST LAKE TRACK', 'pts': [
        (2.22, 2.92), (2.16, 2.78), (2.05, 2.62)]},
    {'kind': 'trail', 'name': '山脊观景步道 RIDGE VIEW TRACK', 'pts': [
        (10.72, 6.16), (10.92, 6.30), (11.06, 6.48)]},
    {'kind': 'trail', 'name': '牧场河岸步道 PASTURE RIVER TRACK', 'pts': [
        (9.15, 1.52), (9.28, 1.18), (9.10, 0.88), (8.94, 0.68)]},
]

TOWNS = [
    {'name': '湖湾镇', 'en': 'LAKESIDE', 'x': 6.38, 'y': 5.70, 'sub': '回收站 01 · 主车库 / 码头', 'variant': 'station', 'label_km': (6.52, 5.84)},
    {'name': '金草镇', 'en': 'TUSSOCK CREEK', 'x': 9.62, 'y': 4.49, 'sub': '回收站 02 · 补给 / 工坊', 'variant': 'station', 'label_km': (9.68, 4.30)},
    {'name': '南岸牧场', 'en': 'SOUTHFIELD', 'x': 9.22, 'y': 1.39, 'sub': '回收站 03 · 牧场 / 渡口', 'variant': 'station', 'label_km': (8.12, 1.68)},
]

POIS = [
    {'id': 'glacier_pier', 'name': '冰川码头', 'en': 'GLACIER PIER', 'x': 5.08, 'y': 7.17, 'icon': 'jetty',
     'label_km': (2.72, 7.54), 'variant': 'light', 'sub': '冰川湖 / 船屋'},
    {'id': 'rainforest_hut', 'name': '雨林哨所', 'en': 'RAINFOREST HUT', 'x': 2.22, 'y': 2.92, 'icon': 'hut',
     'label_km': (1.28, 3.16), 'variant': 'light', 'sub': '雨林入口 · 仅步行 / 雾湖步道'},
    {'id': 'south_ferry', 'name': '南岸渡口', 'en': 'SOUTH FERRY', 'x': 10.98, 'y': 0.78, 'icon': 'jetty',
     'label_km': (9.86, 0.88), 'variant': 'gate', 'sub': '后续地图 · 剧情解锁'},
    {'id': 'cloud_pass', 'name': '云脊垭口', 'en': 'CLOUD PASS', 'x': 6.46, 'y': 7.76, 'icon': 'lock',
     'label_km': (6.72, 7.30), 'variant': 'gate', 'sub': '北岛方向 · 剧情解锁'},
]

HALO_POIS = [
    {'name': '雪冠峰 2,240 m', 'en': 'SNOWCREST', 'x': 5.20, 'y': 7.36, 'icon': 'peak', 'label_dx': 50, 'label_dy': -12, 'kind': 'peak'},
    {'name': '冰川观景台', 'x': 4.62, 'y': 7.42, 'icon': 'view', 'label_dx': -22, 'label_dy': 34, 'kind': 'view'},
    {'name': '镜湖 612 m', 'en': 'ALPINE TARN', 'x': 5.58, 'y': 6.58, 'icon': None, 'label_dx': -22, 'label_dy': 32, 'kind': 'water'},
    {'name': '瀑布谷', 'en': 'WATERFALL GULLY', 'x': 2.70, 'y': 4.28, 'icon': 'waterfall', 'label_dx': 28, 'label_dy': 12, 'kind': 'water'},
    {'name': '旧采金船', 'en': 'DREDGE RUIN', 'x': 10.58, 'y': 5.44, 'icon': 'ruin', 'label_dx': 24, 'label_dy': 24, 'kind': 'ruin'},
    {'name': '风脊风电场', 'en': 'WIND RIDGE', 'x': 10.62, 'y': 6.15, 'icon': 'wind', 'label_dx': -20, 'label_dy': -34, 'kind': 'wind'},
    {'name': '金草河桥', 'en': 'RIVER BRIDGE', 'x': 9.50, 'y': 5.68, 'icon': 'bridge', 'label_dx': 22, 'label_dy': -12, 'kind': 'bridge'},
    {'name': '瓦卡河桥', 'en': 'WAKA BRIDGE', 'x': 7.50, 'y': 2.23, 'icon': 'bridge', 'label_dx': -78, 'label_dy': 10, 'kind': 'bridge'},
]

EXPLORE_POIS = [
    {'kind': 'camp', 'name': '湖湾湖畔营地', 'x': 7.35, 'y': 5.98, 'dx': 14, 'dy': -4, 'anchor': 'lm'},
    {'kind': 'camp', 'name': '湖谷营地', 'x': 6.15, 'y': 6.75, 'dx': 12, 'dy': 15, 'anchor': 'lm'},
    {'kind': 'camp', 'name': '金草溪营地', 'x': 8.75, 'y': 4.82, 'dx': -14, 'dy': -14, 'anchor': 'rm'},
    {'kind': 'camp', 'name': '南岸牧场营地', 'x': 8.25, 'y': 1.30, 'dx': -14, 'dy': 20, 'anchor': 'rm'},
    {'kind': 'camp', 'name': '雨林入口营地', 'x': 3.45, 'y': 2.52, 'dx': 12, 'dy': 18, 'anchor': 'lm'},
    {'kind': 'ruin', 'name': '旧伐木场', 'x': 3.35, 'y': 5.65, 'dx': 12, 'dy': -2, 'anchor': 'lm'},
    {'kind': 'ruin', 'name': '矿工木屋', 'x': 2.95, 'y': 3.95, 'dx': 12, 'dy': 16, 'anchor': 'lm'},
    {'kind': 'ruin', 'name': '旧牧羊站', 'x': 6.85, 'y': 1.45, 'dx': 0, 'dy': 22, 'anchor': 'lm'},
    {'kind': 'ruin', 'name': '旧公路旅馆', 'x': 8.25, 'y': 2.95, 'dx': 12, 'dy': -2, 'anchor': 'lm'},
    {'kind': 'ruin', 'name': '塌方矿洞', 'x': 10.15, 'y': 6.62, 'dx': 12, 'dy': -6, 'anchor': 'lm'},
    {'kind': 'ruin', 'name': '淘金尾矿', 'x': 10.55, 'y': 3.30, 'dx': 12, 'dy': 18, 'anchor': 'lm'},
]
EVENTS = [
    {'id': 'E01', 'name': '抛锚房车', 'x': 7.85, 'y': 5.15, 'note': '路边故障 / 零件交易'},
    {'id': 'E02', 'name': '碎石路陷坑', 'x': 4.95, 'y': 2.75, 'note': '越野救援'},
    {'id': 'E03', 'name': '风脊气象站', 'x': 10.15, 'y': 6.82, 'note': '风暴 / 信号'},
    {'id': 'E04', 'name': '东丘牧场主', 'x': 9.72, 'y': 2.18, 'note': '交易 / 委托'},
    {'id': 'E05', 'name': '南岸渡口传闻', 'x': 6.72, 'y': 1.76, 'note': '剧情线索'},
    {'id': 'E06', 'name': '雾湖钓鱼人', 'x': 5.90, 'y': 6.25, 'note': '稀有物资 / 钓鱼'},
    {'id': 'E07', 'name': '盆地旧油桶', 'x': 8.85, 'y': 5.42, 'note': '燃料 / 爆炸风险'},
    {'id': 'E08', 'name': '镜湖野营者', 'x': 5.92, 'y': 6.68, 'note': '露营 / 交换'},
    {'id': 'E09', 'name': '渡口仓库', 'x': 10.92, 'y': 1.42, 'note': '潜行 / 搜刮'},
    {'id': 'E10', 'name': '雨林迷路徒步者', 'x': 1.72, 'y': 3.95, 'note': '救援 / 路线提示'},
]

WATER_LABELS = [
    {'text': '瓦卡湖', 'en': 'LAKE WAKA', 'x': 6.55, 'y': 4.05, 'angle': -68, 'size': 30},
    {'text': '冰川湖', 'en': 'LAKE GLACIER', 'x': 3.82, 'y': 6.62, 'angle': 48, 'size': 27},
    {'text': '塔斯曼海', 'en': 'TASMAN SEA', 'x': 0.78, 'y': 5.25, 'angle': -82, 'size': 21},
    {'text': '雾湖', 'en': 'MIST LAKE 410 m', 'x': 1.55, 'y': 2.58, 'angle': 42, 'size': 24},
]

REGIONS = [
    {'text': '南阿尔卑斯雪岭', 'en': 'SOUTHERN ALPS', 'x': 1.42, 'y': 6.60, 'angle': 67, 'color': (250, 247, 235), 'stroke': (22, 34, 30), 'size': 38},
    {'text': '原生山毛榉雨林', 'en': 'NATIVE RAINFOREST', 'x': 3.05, 'y': 4.02, 'angle': 76, 'color': (248, 244, 228), 'stroke': (18, 34, 26), 'size': 24},
    {'text': '冰川湖谷', 'en': 'GLACIAL LAKES', 'x': 4.78, 'y': 5.53, 'angle': 0, 'color': (32, 46, 38), 'stroke': (246, 242, 226), 'size': 31},
    {'text': '金色草甸盆地', 'en': 'TUSSOCK BASIN', 'x': 9.28, 'y': 3.02, 'angle': 0, 'color': (52, 42, 24), 'stroke': (248, 240, 218), 'size': 31},
    {'text': '南岸牧场', 'en': 'SOUTH PASTURE', 'x': 5.95, 'y': 1.12, 'angle': 0, 'color': (28, 48, 34), 'stroke': (246, 240, 224), 'size': 32},
    {'text': '云脊高地', 'en': 'CLOUD RIDGE', 'x': 7.55, 'y': 7.60, 'angle': 0, 'color': (244, 238, 224), 'stroke': (22, 32, 28), 'size': 23},
]

ROAD_LABELS = [
    {'text': '湖岸公路  LAKE RD', 'x': 6.92, 'y': 4.96, 'angle': -69},
    {'text': '云脊山口公路  PASS RD', 'x': 6.53, 'y': 7.53, 'angle': -77},
    {'text': '盆地公路  BASIN RD', 'x': 9.12, 'y': 3.74, 'angle': -77},
    {'text': '南岸环线  SOUTH LOOP', 'x': 7.95, 'y': 1.42, 'angle': -36},
    {'text': '雨林碎石路  RAINFOREST RD', 'x': 4.62, 'y': 2.58, 'angle': 8},
    {'text': '东丘环线  EAST HILLS', 'x': 10.18, 'y': 3.32, 'angle': -82},
    {'text': '湖西步道', 'x': 5.68, 'y': 3.40, 'angle': -83},
]

# ---------------- helpers ----------------
def km_px(x, y):
    return (MAP_X + x / g.KM_X * MAP_W, MAP_Y + (1.0 - y / g.KM_Y) * MAP_H)

def km_local(x, y):
    return (x / g.KM_X * MAP_W, (1.0 - y / g.KM_Y) * MAP_H)

def water_mask_full(h, m):
    w = m['sea'] | m['waka_water'] | m['glacier_water'] | m['tarn_mask'] | m['fiord_water'] | m['streams_mask']
    w = w | (m['river_g_d'] <= m['river_g_w'] * 1.15) | (m['river_w_d'] <= m['river_w_w'] * 1.15)
    return w

def elev_color(v):
    stops = [
        (0, (120, 158, 112)), (220, (148, 179, 110)), (420, (176, 184, 120)),
        (650, (186, 171, 120)), (900, (173, 158, 128)), (1200, (145, 140, 133)),
        (1500, (171, 176, 179)), (1800, (209, 219, 224)), (2100, (235, 242, 245)),
    ]
    if v <= stops[0][0]: return stops[0][1]
    for i in range(len(stops) - 1):
        a, ca = stops[i]; b, cb = stops[i + 1]
        if v <= b:
            t = (v - a) / (b - a)
            return tuple(int(ca[k] * (1 - t) + cb[k] * t) for k in range(3))
    return stops[-1][1]

def halo_text(layer, xy, text, font, fill, stroke=(20, 30, 26), sw=3, anchor='lm'):
    d = ImageDraw.Draw(layer)
    d.text(xy, text, font=font, fill=a.rgba(fill), stroke_width=sw, stroke_fill=a.rgba(stroke), anchor=anchor)

def build_profile_img(h, m, width, height):
    img = Image.new('RGB', (width, height), a.CARD)
    d = ImageDraw.Draw(img)
    # chart plot area
    left, top, right, bottom = 62, 26, width - 24, height - 42
    ymax = 2300.0
    x0km, x1km = 0.44, 15.56
    # grid horizontal
    for ev in (0, 500, 1000, 1500, 2000):
        yy = bottom - (ev / ymax) * (bottom - top)
        d.line((left, yy, right, yy), fill=(255, 255, 255, 26), width=1)
        d.text((left - 10, yy - 1), str(ev), font=a.F('din', 15), fill=a.rgba(a.MUTED), anchor='rm')
    # sample profile at design y=4.60 (actual 5.75 km)
    row = int((1 - 4.60 / g.KM_Y) * g.H)
    xs_km = np.linspace(x0km, x1km, 420) / ACT
    cols = np.clip((xs_km / g.KM_X * g.W).astype(int), 0, g.W - 1)
    hs = h[row, cols].astype(float)
    wat = m['waka_water'][row, cols] | m['sea'][row, cols] | (m['river_g_d'][row, cols] <= m['river_g_w'][row, cols] * 1.15)
    pts = []
    xa_design = np.linspace(x0km, x1km, 420) / ACT
    for k, xk in enumerate(xs_km):
        xa = xa_design[k]
        xx = left + (xa - x0km) / (x1km - x0km) * (right - left)
        yy = bottom - max(0.0, min(ymax, hs[k])) / ymax * (bottom - top)
        pts.append((xx, yy))
    # fill columns with elevation colour (hypsometric)
    for k in range(len(xs_km) - 1):
        xx0, yy0 = pts[k]; xx1, yy1 = pts[k + 1]
        col = elev_color((hs[k] + hs[k + 1]) * .5)
        if wat[k] or wat[k + 1]:
            col = (76, 160, 170)
        d.polygon([(xx0, bottom), (xx0, yy0), (xx1, yy1), (xx1, bottom)], fill=col + (255,))
    # redraw crisp top line
    d.line(pts, fill=a.rgba((248, 243, 229)), width=2)
    # zero / axis
    d.line((left, bottom, right, bottom), fill=a.rgba(a.MUTED), width=1)
    # x ticks
    for xk in (2, 4, 6, 8, 10, 12, 14):
        xx = left + (xk - x0km) / (x1km - x0km) * (right - left)
        d.line((xx, bottom, xx, bottom + 5), fill=a.rgba(a.MUTED), width=1)
        d.text((xx, bottom + 8), str(xk), font=a.F('din', 14), fill=a.rgba(a.MUTED), anchor='ma')
    d.text((right, bottom + 24), 'km', font=a.F('din', 14), fill=a.rgba(a.MUTED), anchor='ra')
    # labels on profile
    def x_at(km):
        return left + (km - x0km) / (x1km - x0km) * (right - left)
    def h_at(km):
        c = int(np.clip((km / ACT) / g.KM_X * g.W, 0, g.W - 1))
        return float(h[row, c])
    # annotate features
    for km, text, dx, dy, col in [
        (3.19, '南阿尔卑斯', 0, -16, a.CREAM),
        (8.48, '瓦卡湖 300 m', 0, -20, (150, 225, 228)),
        (12.44, '金色草甸', 0, -20, a.CREAM),
        (14.44, '东海岸', 0, -16, a.CREAM),
    ]:
        xx = x_at(km); yy = bottom - max(0.0, min(ymax, h_at(km))) / ymax * (bottom - top)
        d.text((xx + dx, yy + dy), text, font=a.F('cjk', 14), fill=a.rgba(col), anchor='mm', stroke_width=2, stroke_fill=a.rgba(a.CARD))
    # A / A'
    d.text((left - 4, top - 12), 'A', font=a.F('din', 16), fill=a.rgba(a.AMBER))
    d.text((right + 4, top - 12), "A'", font=a.F('din', 16), fill=a.rgba(a.AMBER), anchor='ra')
    return img

def draw_legend(overlay, draw):
    # overlay is sheet RGBA; legend drawn by caller directly onto sheet via draw
    pass

def main():
    print('terrain build...')
    h, m, X, Y = g.build_terrain()
    print('terrain render...')
    terrain_img, info = g.render_terrain(h, m, X, Y)
    water = water_mask_full(h, m)
    # validate roads against water / compute metadata
    for road in ROADS:
        pts = g.resample_polyline(road['pts'], 0.06)
        wet_pts = 0
        for x, y in pts:
            ix = int(np.clip(x / g.KM_X * g.W, 0, g.W - 1)); iy = int(np.clip((1 - y / g.KM_Y) * g.H, 0, g.H - 1))
            if water[iy, ix]: wet_pts += 1
        if wet_pts > 0:
            print('WARN road in water', road['name'], wet_pts, '/', len(pts))
    # map base resize + enhance
    map_base = terrain_img.resize((MAP_W, MAP_H), Image.Resampling.LANCZOS)
    map_base = ImageEnhance.Color(map_base).enhance(1.05)
    map_base = ImageEnhance.Contrast(map_base).enhance(1.03)
    # overlay (contours, braids, roads, grid, A-A')
    overlay_map = a.make_overlay(h, m, ROADS, water)
    map_rgba = map_base.convert('RGBA')
    map_rgba.alpha_composite(overlay_map)
    map_rgb = map_rgba.convert('RGB')
    # sheet canvas
    sheet = Image.new('RGBA', (a.SHEET_W, a.SHEET_H), a.rgba(a.DARK))
    d = ImageDraw.Draw(sheet)
    # subtle vertical gradient / footer band
    for yy in range(0, a.SHEET_H, 4):
        t = yy / a.SHEET_H
        col = (int(18 + 5 * t), int(31 + 6 * t), int(28 + 6 * t))
        d.rectangle((0, yy, a.SHEET_W, yy + 4), fill=col + (255,))
    # header
    d.rectangle((0, 0, a.SHEET_W, 128), fill=(15, 26, 23, 255))
    d.line((a.MAP_X, 128, a.MAP_X + MAP_W + 60, 128), fill=a.rgba((50, 72, 64)), width=2)
    # sun/horizon mark
    mx0, my0 = 72, 62
    d.arc((mx0 - 24, my0 - 30, mx0 + 24, my0 + 18), 200, 340, fill=a.rgba(a.AMBER), width=4)
    d.line((mx0 - 30, my0 + 4, mx0 + 30, my0 + 4), fill=a.rgba(a.CREAM), width=3)
    d.line((mx0 - 16, my0 + 15, mx0 + 2, my0 + 1), fill=a.rgba(a.CREAM), width=3)
    d.line((mx0 - 2, my0 + 15, mx0 + 16, my0 + 1), fill=a.rgba((120, 140, 132)), width=2)
    d.text((118, 34), 'ROADLIGHT  /  余晖公路  /  WORLD DESIGN 02', font=a.F('hei', 21), fill=a.rgba(a.AMBER))
    d.text((118, 62), '南岛 · 湖岭', font=a.F('song', 54), fill=a.rgba(a.CREAM))
    d.text((452, 82), 'TE WAIPOUNAMU — SOUTHERN LAKES & TUSSOCK COUNTRY', font=a.F('avenir', 22), fill=a.rgba(a.MUTED))
    # header stats right
    stats = [('16.0 × 10.0', 'KM  开放地图块'), ('~ 160', 'KM²  可探索面积'), ('2,240', 'M  最高峰'), ('5 + 3', '区域 / 环线支线')]
    bx = 1910; bw = 208
    for i, (big, small) in enumerate(stats):
        x = bx + i * (bw + 8)
        d.rounded_rectangle((x, 30, x + bw - 8, 102), radius=8, fill=(23, 39, 35, 255), outline=a.rgba((48, 70, 62)), width=1)
        d.text((x + 16, 36), big, font=a.F('din', 34), fill=a.rgba(a.CREAM))
        d.text((x + 16, 77), small, font=a.F('cjk', 14), fill=a.rgba(a.MUTED))
    # map frame & paste
    d.rounded_rectangle((MAP_X - 10, MAP_Y - 10, MAP_X + MAP_W + 10, MAP_Y + MAP_H + 10), radius=10, fill=a.rgba(a.PAPER))
    sheet.paste(map_rgb, (MAP_X, MAP_Y))
    d = ImageDraw.Draw(sheet)
    d.rectangle((MAP_X, MAP_Y, MAP_X + MAP_W, MAP_Y + MAP_H), outline=a.rgba((20, 33, 29)), width=3)
    # coordinate ticks outside map
    for gx in range(0, 17):
        xx = MAP_X + gx / 16.0 * MAP_W
        d.line((xx, MAP_Y + MAP_H + 10, xx, MAP_Y + MAP_H + 18), fill=a.rgba(a.MUTED), width=1)
        if gx < 16 and (gx % 2 == 0):
            d.text((xx + MAP_W / 16.0 / 2, MAP_Y + MAP_H + 26), str(gx + 1), font=a.F('din', 13), fill=a.rgba(a.MUTED), anchor='ma')
    d.text((MAP_X + 4, MAP_Y + MAP_H + 26), 'KM  /  E →', font=a.F('din', 14), fill=a.rgba(a.MUTED))
    for gy in range(1, 10):
        yy = MAP_Y + (10 - gy) / 10.0 * MAP_H
        d.line((MAP_X - 18, yy, MAP_X - 10, yy), fill=a.rgba(a.MUTED), width=1)
        if gy % 2 == 0:
            d.text((MAP_X - 24, yy), str(gy), font=a.F('din', 14), fill=a.rgba(a.MUTED), anchor='rm')
    d.text((MAP_X - 34, MAP_Y - 14), 'N', font=a.F('din', 17), fill=a.rgba(a.AMBER), anchor='mm')
    d.line((MAP_X - 34, MAP_Y + 8, MAP_X - 34, MAP_Y - 6), fill=a.rgba(a.AMBER), width=2)
    d.polygon([(MAP_X - 34, MAP_Y - 20), (MAP_X - 40, MAP_Y - 4), (MAP_X - 34, MAP_Y - 9), (MAP_X - 28, MAP_Y - 4)], fill=a.rgba(a.AMBER))
    # sheet-level annotation overlay (labels/icons)
    lab = Image.new('RGBA', (a.SHEET_W, a.SHEET_H), (0, 0, 0, 0))
    ld = ImageDraw.Draw(lab)
    # region labels (spaced, some rotated)
    for rg in REGIONS:
        cx, cy = km_px(rg['x'], rg['y'])
        # split CN and EN with spacing; draw via rotated sprite for angle support
        cn = rg['text']
        en = rg.get('en', '')
        f_cn = a.F('song' if abs(rg['angle']) > 5 else 'cjk', rg['size'])
        # draw as two sprites placed on a temp layer then rotated together
        sp1 = a.text_sprite(cn, f_cn, rg['color'], stroke_width=3, stroke_fill=rg['stroke'])
        sp2 = a.text_sprite(' '.join(en), a.F('din', 14), rg['color'], stroke_width=2, stroke_fill=rg['stroke'])
        tmp = Image.new('RGBA', (max(sp1.width, sp2.width) + 20, sp1.height + sp2.height + 2), (0, 0, 0, 0))
        tmp.alpha_composite(sp1, ((tmp.width - sp1.width) // 2, 0))
        tmp.alpha_composite(sp2, ((tmp.width - sp2.width) // 2, sp1.height - 2))
        if rg['angle']:
            tmp = tmp.rotate(rg['angle'], resample=Image.Resampling.BICUBIC, expand=True)
        lab.alpha_composite(tmp, (int(cx - tmp.width / 2), int(cy - tmp.height / 2)))
    # water labels
    for wl in WATER_LABELS:
        cx, cy = km_px(wl['x'], wl['y'])
        sp1 = a.text_sprite(wl['text'], a.F('song' if wl['size'] >= 25 else 'cjk', wl['size']), (233, 249, 248), stroke_width=3, stroke_fill=(14, 55, 66))
        sp2 = a.text_sprite(' '.join(wl.get('en', '')), a.F('din', 13), (205, 238, 238), stroke_width=2, stroke_fill=(14, 55, 66))
        tmp = Image.new('RGBA', (max(sp1.width, sp2.width) + 10, sp1.height + sp2.height + 2), (0, 0, 0, 0))
        tmp.alpha_composite(sp1, ((tmp.width - sp1.width) // 2, 0))
        tmp.alpha_composite(sp2, ((tmp.width - sp2.width) // 2, sp1.height - 2))
        if wl.get('angle'):
            tmp = tmp.rotate(-wl['angle'] if False else wl['angle'], resample=Image.Resampling.BICUBIC, expand=True)
        lab.alpha_composite(tmp, (int(cx - tmp.width / 2), int(cy - tmp.height / 2)))
    # road labels rotated along tangent
    for rl in ROAD_LABELS:
        cx, cy = km_px(rl['x'], rl['y'])
        sp = a.text_sprite(rl['text'], a.F('cjk', 13), (255, 244, 225), stroke_width=3, stroke_fill=(38, 31, 23))
        sp = sp.rotate(rl['angle'], resample=Image.Resampling.BICUBIC, expand=True)
        lab.alpha_composite(sp, (int(cx - sp.width / 2), int(cy - sp.height / 2)))
    # small halo POIs (icons + labels)
    for p in HALO_POIS:
        cx, cy = km_px(p['x'], p['y'])
        if p.get('icon'):
            a.draw_icon(ld, p['icon'], (cx, cy), 9, a.INK)
        # label offset anchored around marker
        lx = cx + p.get('label_dx', 14); ly = cy + p.get('label_dy', -16)
        kind = p.get('kind', '')
        col = (250, 244, 230) if kind in ('peak', 'ruin', 'wind', 'view') else (244, 248, 248)
        stroke = (20, 32, 27) if kind != 'water' else (16, 58, 68)
        halo_text(lab, (lx, ly), p['name'], a.F('cjk', 17), col, stroke=stroke, sw=3, anchor='lm')
        if p.get('en'):
            halo_text(lab, (lx, ly + 19), ' '.join(p['en']), a.F('din', 11), col, stroke=stroke, sw=2, anchor='lm')
    # towns & stations
    for t in TOWNS:
        cx, cy = km_px(t['x'], t['y'])
        # marker: larger cream circle + terracotta center + recycle badge
        ld.ellipse((cx - 13, cy - 13, cx + 13, cy + 13), fill=a.rgba(a.CREAM, 245), outline=a.rgba(a.INK), width=3)
        ld.ellipse((cx - 5, cy - 5, cx + 5, cy + 5), fill=a.rgba(a.TERRA))
        a.draw_icon(ld, 'station', (cx + 13, cy + 13), 8, a.CREAM)
        lx, ly = km_px(*t['label_km'])
        title = t['name'] + '  ' + t['en']
        bbox = a.pill(lab, (lx, ly), title, t['sub'], icon='town', variant='station', font_size=19)
        # connector line from marker to label
        ax = min(max(cx, bbox[0]), bbox[2]); ay = min(max(cy, bbox[1]), bbox[3])
        ld.line((cx, cy, ax, ay), fill=a.rgba(a.CREAM, 230), width=2)
    # major POI pills
    for p in POIS:
        cx, cy = km_px(p['x'], p['y'])
        # marker diamond/pin
        ld.ellipse((cx - 8, cy - 8, cx + 8, cy + 8), fill=a.rgba(a.CREAM), outline=a.rgba(a.INK), width=2)
        a.draw_icon(ld, p['icon'], (cx, cy), 6, a.INK)
        lx, ly = km_px(*p['label_km'])
        bbox = a.pill(lab, (lx, ly), p['name'] + '  ' + p['en'], p['sub'], icon=p['icon'], variant=p['variant'], font_size=18)
        ax = min(max(cx, bbox[0]), bbox[2]); ay = min(max(cy, bbox[1]), bbox[3])
        ld.line((cx, cy, ax, ay), fill=a.rgba(a.CREAM if p['variant'] in ('light',) else a.AMBER, 220), width=2)
    # small exploration layer: camps, ruins and numbered random event nodes
    for ep in EXPLORE_POIS:
        cx, cy = km_px(ep['x'], ep['y'])
        ld.ellipse((cx - 10, cy - 10, cx + 10, cy + 10), fill=(245, 239, 226, 232), outline=(27, 40, 36, 255), width=2)
        a.draw_icon(ld, ep['kind'], (cx, cy), 7, a.INK)
        col = (247, 242, 229, 255) if ep['kind'] == 'ruin' else (255, 244, 220, 255)
        stroke = (20, 32, 27, 255) if ep['kind'] == 'ruin' else (34, 30, 20, 255)
        halo_text(lab, (cx + ep['dx'], cy + ep['dy']), ep['name'], a.F('cjk', 13), col, stroke=stroke, sw=2, anchor=ep['anchor'])
    for ev in EVENTS:
        cx, cy = km_px(ev['x'], ev['y'])
        ld.ellipse((cx - 8, cy - 8, cx + 8, cy + 8), fill=(24, 34, 30, 235), outline=(240, 190, 105, 255), width=2)
        a.draw_icon(ld, 'event', (cx, cy), 6, a.CREAM)
        halo_text(lab, (cx + 10, cy - 11), ev['id'], a.F('din', 11), (255, 224, 168, 255), stroke=(20, 28, 24, 255), sw=2, anchor='lm')
    # map scale bar & north arrow inside map
    sb_x = MAP_X + 34; sb_y = MAP_Y + MAP_H - 54
    # translucent plate
    ld.rounded_rectangle((sb_x - 14, sb_y - 26, sb_x + 678, sb_y + 42), radius=8, fill=(18, 30, 27, 205), outline=(210, 200, 178, 120), width=1)
    km_px_w = MAP_W / 16.0
    for i in range(5):
        x0 = sb_x + i * km_px_w; x1 = x0 + km_px_w
        ld.rectangle((x0, sb_y, x1, sb_y + 10), fill=a.rgba(a.CREAM if i % 2 == 0 else a.INK), outline=a.rgba(a.CREAM), width=1)
    for i in range(6):
        xx = sb_x + i * km_px_w
        ld.line((xx, sb_y - 4, xx, sb_y + 13), fill=a.rgba(a.CREAM), width=1)
        ld.text((xx, sb_y - 12), str(i), font=a.F('din', 14), fill=a.rgba(a.CREAM), anchor='mb')
    ld.text((sb_x + 5 * km_px_w + 10, sb_y - 12), 'km', font=a.F('din', 14), fill=a.rgba(a.CREAM), anchor='lm')
    ld.text((sb_x, sb_y + 20), '参考新西兰南岛中南部地貌 · 游戏尺度压缩重构 / 1 km ≈ 110 px · 等高距 100 m · 峡湾/火山地热留给后续地图', font=a.F('cjk', 12), fill=a.rgba(a.MUTED))
    # north arrow inside top-right corner
    nx, ny = MAP_X + MAP_W - 56, MAP_Y + 66
    ld.ellipse((nx - 30, ny - 30, nx + 30, ny + 30), fill=(18, 30, 27, 205), outline=(232, 224, 206, 180), width=2)
    ld.polygon([(nx, ny - 19), (nx - 8, ny + 8), (nx, ny + 2), (nx + 8, ny + 8)], fill=a.rgba(a.CREAM))
    ld.polygon([(nx, ny - 19), (nx, ny + 2), (nx + 8, ny + 8)], fill=a.rgba(a.TERRA))
    ld.text((nx, ny + 16), 'N', font=a.F('din', 15), fill=a.rgba(a.AMBER), anchor='mm')
    # composite labels over sheet (map + outside)
    sheet.alpha_composite(lab, (0, 0))
    d = ImageDraw.Draw(sheet)

    # ---------------- SIDEBAR ----------------
    def card(x, y, w, h, fill=a.CARD, outline=(47, 70, 62)):
        d.rounded_rectangle((x, y, x + w, y + h), radius=12, fill=a.rgba(fill), outline=a.rgba(outline), width=2)
    # 1. heightmap card
    c_y = 158; c_h = 584
    card(a.SX, c_y, a.SW, c_h)
    d.text((a.SX + 28, c_y + 18), '高度图', font=a.F('cjkb', 24), fill=a.rgba(a.CREAM))
    d.text((a.SX + 112, c_y + 24), 'HEIGHTMAP  /  0 – 2,300 m', font=a.F('din', 17), fill=a.rgba(a.AMBER))
    h_img = Image.new('RGB', (768, 480), a.CARD)
    # grayscale elevation with water dark for legibility
    gs = np.clip(h / g.MAX_H, 0, 1) ** 0.42
    gs_w = gs.copy()
    wm = water
    gs_w[wm] = 0.055 + 0.10 * np.clip((-h[wm]) / 50.0, 0, 1) if wm.any() else gs_w[wm]
    gs_img = Image.fromarray((np.clip(gs_w, 0, 1) * 255).astype(np.uint8), 'L').resize((768, 480), Image.Resampling.LANCZOS).convert('RGB')
    # subtle contour lines on heightmap? add hillshade tint via blend
    gs_img = ImageEnhance.Contrast(gs_img).enhance(1.12)
    h_img = gs_img
    sheet.paste(h_img, (a.SX + 42, c_y + 58))
    d = ImageDraw.Draw(sheet)
    d.rectangle((a.SX + 42, c_y + 58, a.SX + 42 + 768, c_y + 58 + 480), outline=(70, 92, 82), width=1)
    # elevation color ramp under heightmap
    rx, ry, rw, rh = a.SX + 42, c_y + 552, 768, 14
    # c_y+584=742, ramp y=710? adjust: image ends 596; ramp at 604 would exceed card; let's recompute card height?
    # card y158 h584 -> bottom 742; image y216..696; no room for ramp. Draw ramp on image bottom strip instead later.
    # draw ramp over bottom of image as inset strip
    d.rectangle((a.SX + 42, c_y + 58 + 480 - 34, a.SX + 42 + 768, c_y + 58 + 480), fill=(17, 28, 25, 235))
    steps = 256
    for i in range(steps):
        c = elev_color(i / (steps - 1) * 2300.0)
        xx = a.SX + 42 + 16 + i / (steps - 1) * 510
        d.line((xx, c_y + 58 + 480 - 24, xx, c_y + 58 + 480 - 10), fill=c + (255,))
    for val, lab in [(0, '0'), (500, '500'), (1000, '1000'), (1500, '1500'), (2000, '2000'), (2300, '2300 m')]:
        tx = a.SX + 42 + 16 + val / 2300.0 * 510
        d.line((tx, c_y + 58 + 480 - 24, tx, c_y + 58 + 480 - 8), fill=a.rgba(a.CREAM), width=1)
        d.text((tx, c_y + 58 + 480 - 28), lab, font=a.F('din', 11), fill=a.rgba(a.CREAM), anchor='mb')
    # 2. legend card
    ly = 762; lh = 318
    card(a.SX, ly, a.SW, lh)
    d.text((a.SX + 28, ly + 16), '图例', font=a.F('cjkb', 24), fill=a.rgba(a.CREAM))
    d.text((a.SX + 82, ly + 22), 'LEGEND', font=a.F('din', 17), fill=a.rgba(a.AMBER))
    # left column roads
    rx0 = a.SX + 30; ry0 = ly + 58; step_y = 30
    road_items = [
        ('highway', '主干公路 / SEALED HIGHWAY'), ('sealed', '次干公路 / SEALED ROAD'),
        ('gravel', '碎石环线 / GRAVEL LOOP'), ('4wd', '四驱支线 / 4WD TRACK'),
        ('trail', '徒步步道 / FOOT TRAIL'),
    ]
    sx0 = rx0; sy0 = ry0
    for i, (kind, label) in enumerate(road_items):
        yy = sy0 + i * step_y
        if kind == 'highway':
            d.line((sx0, yy, sx0 + 44, yy), fill=a.rgba((49, 37, 26)), width=8)
            d.line((sx0, yy, sx0 + 44, yy), fill=a.rgba((204, 86, 45)), width=5)
            d.line((sx0 + 10, yy, sx0 + 20, yy), fill=a.rgba((255, 236, 205)), width=1)
            d.line((sx0 + 28, yy, sx0 + 38, yy), fill=a.rgba((255, 236, 205)), width=1)
        elif kind == 'sealed':
            d.line((sx0, yy, sx0 + 44, yy), fill=a.rgba((55, 42, 30)), width=6)
            d.line((sx0, yy, sx0 + 44, yy), fill=a.rgba((230, 173, 102)), width=3)
        elif kind == 'gravel':
            d.line((sx0, yy, sx0 + 44, yy), fill=a.rgba((60, 48, 33)), width=5)
            for xo in range(0, 40, 12):
                d.line((sx0 + 4 + xo, yy, sx0 + 10 + xo, yy), fill=a.rgba((225, 202, 150)), width=2)
        elif kind == '4wd':
            for xo in range(0, 40, 10):
                d.line((sx0 + 2 + xo, yy, sx0 + 6 + xo, yy), fill=a.rgba((243, 219, 158)), width=2)
        else:
            for xo in range(0, 40, 7):
                d.ellipse((sx0 + xo, yy - 1, sx0 + xo + 2, yy + 1), fill=a.rgba((244, 236, 213)))
        d.text((sx0 + 58, yy), label, font=a.F('cjk', 16), fill=a.rgba(a.CREAM), anchor='lm')
    # contour sample + water + gate
    yy = sy0 + 5 * step_y
    d.line((sx0, yy, sx0 + 44, yy), fill=a.rgba((160, 180, 162)), width=1)
    d.line((sx0 + 16, yy - 5, sx0 + 16, yy + 5), fill=a.rgba((160, 180, 162)), width=1)
    d.text((sx0 + 58, yy), '等高线 100 m / CONTOUR', font=a.F('cjk', 16), fill=a.rgba(a.CREAM), anchor='lm')
    # right column POI
    px0 = a.SX + 438; py0 = ly + 58
    poi_items = [('town', '城镇 / 回收站'), ('hut', '小屋 / 哨所'), ('view', '观景点'),
                 ('jetty', '码头 / 渡口'), ('peak', '山峰'), ('ruin', '废墟 / 工业遗迹'), ('wind', '风电场'), ('lock', '剧情解锁点'),
                 ('camp', '房车营地 / CAMP'), ('event', '随机事件点 E01–E10')]
    for i, (ic, label) in enumerate(poi_items):
        col_i = i // 5; row_i = i % 5
        xx = px0 + col_i * 196; yy = py0 + row_i * 30
        d.ellipse((xx - 11, yy - 11, xx + 11, yy + 11), fill=a.rgba((32, 53, 47)))
        a.draw_icon(d, ic, (xx, yy), 8, a.CREAM)
        d.text((xx + 18, yy), label, font=a.F('cjk', 15), fill=a.rgba(a.CREAM), anchor='lm')
    # 3. profile card
    py = 1098; ph = 292
    card(a.SX, py, a.SW, ph)
    d.text((a.SX + 28, py + 16), '海拔剖面 A–A’', font=a.F('cjkb', 24), fill=a.rgba(a.CREAM))
    d.text((a.SX + 218, py + 22), 'ELEVATION PROFILE  /  WEST TO EAST', font=a.F('din', 16), fill=a.rgba(a.AMBER))
    prof = build_profile_img(h, m, 788, 218)
    sheet.paste(prof, (a.SX + 32, py + 58))
    d = ImageDraw.Draw(sheet)
    # 4. design notes card
    ny = 1408; nh = a.SHEET_H - ny - 46
    card(a.SX, ny, a.SW, nh)
    d.text((a.SX + 28, ny + 16), '设计讨论', font=a.F('cjkb', 24), fill=a.rgba(a.CREAM))
    d.text((a.SX + 146, ny + 22), 'DESIGN NOTES  /  v2.0', font=a.F('din', 17), fill=a.rgba(a.AMBER))
    notes = [
        ('尺度', '16.0 × 10.0 km ≈ 160 km²；主干环线驾驶约 30–45 分钟，房车+步行首轮探索约 2–3 小时。'),
        ('原型与留白', '参考南岛中南部：南阿尔卑斯雪岭 + 冰川湖（Wanaka/Wakatipu 意象）+ 中奥塔哥草甸 + 南地牧场 + 西岸雨林；峡湾、北岛火山地热、冰川冰原留给后续地图。'),
        ('房车基地 + 步行', '房车=移动基地：三镇提供车库/回收站/补给/停车，5 处营地可过夜；主干与碎石环线可达。雨林雾湖、瀑布谷、湖西岸、山脊步道仅步行进入。'),
        ('探索密度', '3 镇 + 8 主要 POI + 5 营地 + 6 废墟 + 10 随机事件点（E01–E10）；事件与城镇内部细节后续逐个深化，并预留折叠自行车等小型载具位置。'),
    ]
    yy = ny + 58
    for i, (head, body) in enumerate(notes):
        d.text((a.SX + 30, yy), '0%d' % (i + 1), font=a.F('din', 17), fill=a.rgba(a.AMBER))
        d.text((a.SX + 66, yy), head, font=a.F('cjkb', 16), fill=a.rgba(a.CREAM))
        # wrap Chinese text
        max_w = a.SW - 100
        line = ''
        lines = []
        for ch in body:
            if d.textlength(line + ch, font=a.F('cjk', 15)) > max_w:
                lines.append(line); line = ch
            else:
                line += ch
        if line: lines.append(line)
        for j, ln in enumerate(lines):
            d.text((a.SX + 66, yy + 22 + j * 19), ln, font=a.F('cjk', 15), fill=a.rgba(a.MUTED))
        yy += 22 + len(lines) * 19 + 7
    # footer credit
    d.text((a.MAP_X, a.SHEET_H - 28), 'ROADLIGHT WORLD DESIGN  /  南岛 · 湖岭  /  概念设计稿 v2.0  ·  16×10km 开放地图块  ·  高度场为程序化生成，参考真实新西兰南岛地貌，非 1:1 测绘', font=a.F('cjk', 13), fill=a.rgba((115, 133, 123)))
    # save sheet
    out_sheet = os.path.join(OUT, 'nz_south_openworld_map_v2.png')
    sheet.convert('RGB').save(out_sheet)
    # raw heightmap
    hm8 = (np.clip(h / g.MAX_H, 0, 1) * 255).astype(np.uint8)
    out_hm = os.path.join(OUT, 'nz_south_heightmap_v2.png')
    Image.fromarray(hm8, 'L').save(out_hm)
    # metadata json (actual km coordinates = design units * 1.25)
    def cp(p):
        return [round(p[0] * ACT, 3), round(p[1] * ACT, 3)]
    meta = {
        'id': 'nz_south', 'name': '新西兰 · 南岛湖岭', 'name_en': 'Te Waipounamu — Southern Lakes & Tussock Country',
        'version': 'design-v2.0', 'scale_km': {'width': ACT_X, 'height': ACT_Y}, 'area_km2': ACT_X * ACT_Y,
        'design_units_per_km': ACT, 'grid_px': {'width': g.W, 'height': g.H},
        'elevation_m': {'min': round(float(h.min()), 1), 'max': round(float(h.max()), 1)},
        'heightmap_file': 'nz_south_heightmap_v2.png',
        'heightmap_encoding': '8-bit grayscale, 0..255 maps linearly to 0..2300 m; negative depth clipped to 0',
        'water_levels_m': {'sea': 0.0, 'lake_waka': g.WAKA_LEVEL, 'lake_glacier': g.GLACIER_LEVEL, 'alpine_tarn': 612.0, 'mist_lake': 410.0},
        'water_shapes_km': {'lake_waka': [cp(p) for p in g.WAKA_PTS], 'lake_glacier': [cp(p) for p in g.GLACIER_PTS],
                            'mist_lake': [cp(p) for p in g.FIORD_PTS], 'river_glacier': [cp(p) for p in g.RIVER_GLACIER_PTS],
                            'river_waka': [cp(p) for p in g.RIVER_WAKA_PTS]},
        'regions': [r['text'] + ' / ' + r['en'] for r in REGIONS],
        'roads': [{'kind': r['kind'], 'name': r['name'], 'pts_design': r['pts'], 'pts_km': [cp(p) for p in r['pts']]} for r in ROADS],
        'towns': [dict(t, x_km=round(t['x'] * ACT, 3), y_km=round(t['y'] * ACT, 3), label_km_actual=[round(t['label_km'][0] * ACT, 3), round(t['label_km'][1] * ACT, 3)]) for t in TOWNS],
        'major_pois': [dict(p, x_km=round(p['x'] * ACT, 3), y_km=round(p['y'] * ACT, 3)) for p in POIS],
        'minor_pois': HALO_POIS,
        'explore_layer': {
            'camps': [dict(p, x_km=round(p['x'] * ACT, 3), y_km=round(p['y'] * ACT, 3)) for p in EXPLORE_POIS if p['kind'] == 'camp'],
            'ruins': [dict(p, x_km=round(p['x'] * ACT, 3), y_km=round(p['y'] * ACT, 3)) for p in EXPLORE_POIS if p['kind'] == 'ruin'],
            'random_events': [dict(p, x_km=round(p['x'] * ACT, 3), y_km=round(p['y'] * ACT, 3)) for p in EVENTS],
        },
        'story_gates': [{'id': 'cloud_pass', 'to': 'next map (story)', 'x_km': round(6.46 * ACT, 3), 'y_km': round(7.76 * ACT, 3)},
                        {'id': 'south_ferry', 'to': 'future chapter', 'x_km': round(10.98 * ACT, 3), 'y_km': round(0.78 * ACT, 3)}],
        'reserved_for_later_maps': ['fiord / Milford-style inlets', 'North Island volcano & geothermal', 'glacier ice fields', 'east coast peninsula / vineyards', 'folding bike / small vehicles (gameplay, later)'],
        'design_notes': 'Open-world map block: RV as mobile base + walking exploration; main sealed loops + gravel/4WD loops + foot trails; 3 detailed towns, 5 camps, 6 ruins, 10 random event nodes. Reference: New Zealand South Island central-south, compressed and recombined for gameplay; not 1:1 survey.',
    }
    with open(os.path.join(OUT, 'nz_south_map_meta_v2.json'), 'w', encoding='utf-8') as f:
        json.dump(meta, f, ensure_ascii=False, indent=2)
    print('saved:', out_sheet, out_hm)

if __name__ == '__main__':
    main()
