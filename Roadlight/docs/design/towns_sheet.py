#!/usr/bin/env python3
"""Three detailed town plans for Roadlight map design v2:
Lakeside (hub), Tussock Creek (inland basin) and Southfield (pasture/ferry).
Top-down schematic maps at 1 m ~ 2.44 px with RV base + walking layers."""
import math, os, sys
from PIL import Image, ImageDraw, ImageFont
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import annotate_map as a

OUT = os.path.dirname(os.path.abspath(__file__))
d = None
SW, SH = 2800, 1820
CARD_W = 860
CARD_Y = 150
CARD_H = 1590
PAPER = (243, 238, 226)
INK = (27, 40, 36)
LAND_GREEN = (178, 198, 154)
LAND_TUSSOCK = (214, 196, 146)
LAND_TOWN = (232, 223, 203)
WATER = (84, 180, 185)
WATER_D = (42, 128, 142)
ROAD = (208, 92, 53)
ROAD2 = (224, 168, 100)
GRAVEL = (190, 164, 120)
TRAIL = (247, 238, 214)

PLAN_X_OFF = 40
PLAN_Y_OFF = 116
PLAN_W, PLAN_H = 780, 609   # 320 x 250 m -> 2.4375 px/m
W_M, H_M = 320.0, 250.0

def ppm(): return PLAN_W / W_M

def to_px(x, y, ox, oy):
    # local town metres (x east, y north) -> plan pixel
    return (ox + x * (PLAN_W / W_M), oy + (H_M - y) * (PLAN_H / H_M))

def smooth_closed(pts, samples=10):
    n = len(pts); out = []
    for i in range(n):
        p0 = pts[(i - 1) % n]; p1 = pts[i]; p2 = pts[(i + 1) % n]; p3 = pts[(i + 2) % n]
        for j in range(samples):
            t = j / samples; t2 = t * t; t3 = t2 * t
            x = 0.5 * (2 * p1[0] + (-p0[0] + p2[0]) * t + (2 * p0[0] - 5 * p1[0] + 4 * p2[0] - p3[0]) * t2 + (-p0[0] + 3 * p1[0] - 3 * p2[0] + p3[0]) * t3)
            y = 0.5 * (2 * p1[1] + (-p0[1] + p2[1]) * t + (2 * p0[1] - 5 * p1[1] + 4 * p2[1] - p3[1]) * t2 + (-p0[1] + 3 * p1[1] - 3 * p2[1] + p3[1]) * t3)
            out.append((x, y))
    return out

def poly_px(pts, ox, oy):
    return [to_px(x, y, ox, oy) for x, y in pts]

def rect_m(d, x0, y0, x1, y1, ox, oy, outline=None, width=3, fill=None):
    p0 = to_px(min(x0, x1), max(y0, y1), ox, oy); p1 = to_px(max(x0, x1), min(y0, y1), ox, oy)
    d.rectangle((p0[0], p0[1], p1[0], p1[1]), outline=outline, width=width, fill=fill)

def line_m(d, pts, width_m, col, ox, oy, joint='curve'):
    a.draw_polyline(d, poly_px(pts, ox, oy), max(1, int(round(width_m * ppm()))), col, joint=joint)

def dashed_m(d, pts, width_m, col, ox, oy, dash_m=8, gap_m=6):
    a.draw_dashed(d, poly_px(pts, ox, oy), dash_m * ppm(), gap_m * ppm(), max(1, int(round(width_m * ppm()))), col)

def tree(d, x, y, r, ox, oy, col=(63, 104, 66)):
    cx, cy = to_px(x, y, ox, oy)
    rr = r * ppm()
    d.ellipse((cx - rr * 1.05, cy - rr * 0.9, cx + rr * 1.05, cy + rr * 0.9), fill=(28, 50, 38, 70))
    d.ellipse((cx - rr, cy - rr * 1.12, cx + rr, cy + rr * .8), fill=col + (255,))
    d.ellipse((cx - rr * .55, cy - rr * .95, cx + rr * .1, cy - rr * .2), fill=(126, 161, 108, 200))

def roof_rect(d, x0, y0, x1, y1, ox, oy, color, label=None, marker_xy=None, marker_color=None, ridge=True):
    p0 = to_px(x0, y1, ox, oy); p1 = to_px(x1, y0, ox, oy)
    # shadow
    d.rectangle((p0[0] + 5, p0[1] + 5, p1[0] + 5, p1[1] + 5), fill=(20, 28, 22, 55))
    d.rectangle((p0[0], p0[1], p1[0], p1[1]), fill=color + (255,), outline=(40, 36, 30, 255), width=2)
    if ridge:
        ym = (p0[1] + p1[1]) / 2
        d.line((p0[0] + 4, ym, p1[0] - 4, ym), fill=(255, 244, 224, 90), width=2)
        d.line((p0[0] + 4, p0[1] + 4, p0[0] + 4, p1[1] - 4), fill=(30, 34, 28, 90), width=1)
    if label:
        if marker_xy is not None and len(marker_xy) != 2:
            marker_color = marker_xy
            marker_xy = None
        lx, ly = marker_xy if marker_xy else ((x0 + x1) / 2, (y0 + y1) / 2)
        num_badge(d, lx, ly, label, ox, oy, marker_color)

def num_badge(d, x, y, num, ox, oy, col=None):
    cx, cy = to_px(x, y, ox, oy)
    d.ellipse((cx - 12, cy - 12, cx + 12, cy + 12), fill=(18, 30, 26, 230) if col else (247, 241, 227, 245), outline=(244, 236, 220, 255) if col else (27, 40, 36, 255), width=2)
    d.text((cx, cy - 1), str(num), font=a.F('din', 14), fill=(245, 237, 220, 255) if col else (27, 40, 36, 255), anchor='mm')

def rv_pad(d, x0, y0, x1, y1, ox, oy, num=None):
    p0 = to_px(x0, y1, ox, oy); p1 = to_px(x1, y0, ox, oy)
    d.rectangle((p0[0], p0[1], p1[0], p1[1]), fill=(155, 166, 150, 255), outline=(244, 238, 224, 255), width=2)
    # tiny RV bus rectangle
    d.rounded_rectangle((p0[0] + 4, p0[1] + 3, p1[0] - 4, p1[1] - 3), radius=3, fill=(240, 233, 213, 255), outline=(60, 68, 60), width=1)
    if num:
        d.text(((p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2), str(num), font=a.F('din', 11), fill=(40, 52, 44, 255), anchor='mm')

def tent(d, x, y, ox, oy, col=(226, 178, 96)):
    cx, cy = to_px(x, y, ox, oy); r = 7
    d.polygon([(cx, cy - r), (cx + r, cy + r * .8), (cx - r, cy + r * .8)], fill=col + (255,), outline=(40, 42, 32, 255))
    d.line((cx, cy - r, cx, cy + r * .8), fill=(40, 42, 32, 255), width=1)

def car_park(d, x0, y0, x1, y1, ox, oy, rows=2):
    p0 = to_px(x0, y1, ox, oy); p1 = to_px(x1, y0, ox, oy)
    d.rectangle((p0[0], p0[1], p1[0], p1[1]), fill=(172, 174, 162, 255), outline=(100, 104, 94), width=1)
    for i in range(1, 6):
        xx = p0[0] + (p1[0] - p0[0]) * i / 6
        d.line((xx, p0[1] + 3, xx, p1[1] - 3), fill=(235, 231, 219, 190), width=1)

def water_poly(d, pts, ox, oy, col=WATER):
    pp = smooth_closed(pts, 10)
    d.polygon(poly_px(pp, ox, oy), fill=col + (255,))
    # shoreline
    d.line(poly_px(pp + [pp[0]], ox, oy), fill=(31, 89, 96, 255), width=2)

def field(d, pts, ox, oy, col, line_col=None, rows=0):
    px_pts = poly_px(pts, ox, oy)
    d.polygon(px_pts, fill=col + (255,))
    if line_col:
        d.line(px_pts + [px_pts[0]], fill=line_col + (160,), width=1)
    if rows:
        # simple crop rows clipped by bounding box
        xs = [p[0] for p in px_pts]; ys = [p[1] for p in px_pts]
        mask = Image.new('L', d._image.size, 0)
        md = ImageDraw.Draw(mask); md.polygon(px_pts, fill=255)
        layer = Image.new('RGBA', d._image.size, (0, 0, 0, 0)); ld = ImageDraw.Draw(layer)
        for k in range(rows):
            yy = min(ys) + (max(ys) - min(ys)) * (k + .5) / rows
            ld.line((min(xs), yy, max(xs), yy), fill=line_col + (120,) if line_col else (60, 90, 50, 100), width=2)
        d._image.paste(layer, (0, 0), Image.composite(layer.getchannel('A'), Image.new('L', d._image.size, 0), mask))

def plan_frame(d, ox, oy, bg):
    d.rectangle((ox, oy, ox + PLAN_W, oy + PLAN_H), fill=bg + (255,))

def scale_north(d, ox, oy):
    # scale bar 0-100m
    sx, sy = ox + 24, oy + PLAN_H - 44
    w100 = 100 * ppm()
    d.rounded_rectangle((sx - 10, sy - 24, sx + w100 + 80, sy + 24), radius=6, fill=(18, 30, 27, 205), outline=(226, 214, 190, 120), width=1)
    for i in range(4):
        x0 = sx + i * w100 / 4; x1 = x0 + w100 / 4
        d.rectangle((x0, sy, x1, sy + 7), fill=(244, 238, 225, 255) if i % 2 == 0 else (27, 40, 36, 255), outline=(244, 238, 225, 255))
    for i, lab in [(0, '0'), (2, '50'), (4, '100 m')]:
        xx = sx + i * w100 / 4
        d.text((xx, sy - 8), lab, font=a.F('din', 12), fill=(244, 238, 225, 255), anchor='mb')
    # north arrow
    nx, ny = ox + PLAN_W - 46, oy + 46
    d.ellipse((nx - 24, ny - 24, nx + 24, ny + 24), fill=(18, 30, 27, 205), outline=(238, 230, 208, 190), width=2)
    d.polygon([(nx, ny - 15), (nx - 6, ny + 7), (nx, ny + 2), (nx + 6, ny + 7)], fill=(247, 240, 224, 255))
    d.polygon([(nx, ny - 15), (nx, ny + 2), (nx + 6, ny + 7)], fill=(208, 92, 53, 255))
    d.text((nx, ny + 12), 'N', font=a.F('din', 12), fill=(230, 170, 112, 255), anchor='mm')

def plan_title_tag(d, ox, oy, text):
    d.rounded_rectangle((ox + 16, oy + 16, ox + 26 + d.textlength(text, font=a.F('cjkb', 15)), oy + 44), radius=6, fill=(18, 30, 27, 210), outline=(226, 214, 190, 120), width=1)
    d.text((ox + 23, oy + 22), text, font=a.F('cjkb', 15), fill=(244, 236, 220, 255))

# ---------- town plan drawing ----------
def draw_lakeside(ox, oy):
    plan_frame(d, ox, oy, LAND_GREEN)
    # grass texture patches
    rng = np.random.default_rng(12)
    for i in range(30):
        x = rng.uniform(0, 320); y = rng.uniform(0, 250); r = rng.uniform(5, 16)
        cx, cy = to_px(x, y, ox, oy); rr = r * ppm()
        d.ellipse((cx - rr, cy - rr * .6, cx + rr, cy + rr * .6), fill=(166, 189, 143, 90))
    # lake on west (polygon)
    water_poly(d, [(-10, 0), (35, 8), (62, 35), (72, 75), (88, 115), (95, 152), (86, 190), (64, 224), (32, 248), (-10, 258)], ox, oy)
    # lakeshore pebble band
    d.line(poly_px(smooth_closed([(-10, 0), (35, 8), (62, 35), (72, 75), (88, 115), (95, 152), (86, 190), (64, 224), (32, 248), (-10, 258)], 10), ox, oy), fill=(214, 204, 176, 255), width=5)
    # forest belt east/north
    for (fx, fy) in [(270, 220), (288, 190), (264, 242), (300, 232), (40, 232), (12, 228), (74, 244), (305, 132), (295, 50), (270, 30)]:
        tree(d, fx, fy, 9, ox, oy, (56, 98, 64))
    for (fx, fy) in [(268, 206), (282, 176), (298, 208), (250, 240), (24, 242), (58, 238), (306, 112), (282, 38)]:
        tree(d, fx, fy, 6, ox, oy, (74, 122, 74))
    # main road north-south (sealed)
    main = [(150, -5), (150, 40), (152, 85), (150, 125), (151, 170), (150, 215), (156, 255)]
    line_m(d, main, 11, (41, 35, 27, 235), ox, oy)
    line_m(d, main, 6.4, ROAD, ox, oy)
    dashed_m(d, main, 1.3, (255, 236, 205), ox, oy, 7, 7)
    # east streets and loop to camp
    east1 = [(150, 190), (190, 190), (232, 194), (262, 178)]
    east2 = [(150, 112), (195, 112), (235, 112)]
    loop = [(236, 112), (262, 106), (284, 92), (286, 72), (264, 62), (236, 68), (220, 86), (228, 104), (236, 112)]
    for pts in (east1, east2):
        line_m(d, pts, 8, (45, 38, 29, 230), ox, oy); line_m(d, pts, 4.6, ROAD2, ox, oy)
    line_m(d, loop, 7, (48, 40, 30, 230), ox, oy); line_m(d, loop, 4.0, GRAVEL, ox, oy)
    # shore access lane to wharf
    lane = [(151, 150), (126, 150), (100, 150)]
    line_m(d, lane, 6, (48, 40, 30, 220), ox, oy); line_m(d, lane, 3.4, ROAD2, ox, oy)
    # footpaths (walk only)
    prom = [(104, 118), (112, 140), (106, 166), (118, 198), (142, 226), (150, 245)]
    dashed_m(d, prom, 2.2, TRAIL, ox, oy, 5, 4)
    trail_e = [(265, 180), (286, 206), (302, 232)]
    dashed_m(d, trail_e, 2.2, TRAIL, ox, oy, 5, 4)
    path_camp = [(236, 112), (254, 122), (278, 128)]
    dashed_m(d, path_camp, 2.0, TRAIL, ox, oy, 4, 4)
    # plaza
    d.rounded_rectangle((to_px(160, 164, ox, oy)[0], to_px(160, 164, ox, oy)[1], to_px(198, 136, ox, oy)[0], to_px(198, 136, ox, oy)[1]), radius=5, fill=(226, 214, 188, 255), outline=(130, 118, 96, 255))
    # jetty
    d.rectangle((to_px(44, 155, ox, oy)[0], to_px(44, 155, ox, oy)[1], to_px(100, 144, ox, oy)[0], to_px(100, 144, ox, oy)[1]), fill=(172, 144, 104, 255), outline=(56, 46, 38, 255), width=2)
    for xx in [50, 64, 78, 92]:
        p = to_px(xx, 150, ox, oy); d.ellipse((p[0] - 3, p[1] - 3, p[0] + 3, p[1] + 3), fill=(70, 56, 44, 255))
    # buildings
    roof_rect(d, 195, 196, 242, 232, ox, oy, (190, 96, 66), '1', (218, 236, 211))
    # garage bays stripes
    for k in range(3):
        p = to_px(194, 204 + k * 9, ox, oy); d.rectangle((p[0] - 12, p[1] - 8, p[0] + 2, p[1] + 8), fill=(60, 68, 62, 220))
    roof_rect(d, 192, 155, 228, 182, ox, oy, (222, 163, 102), '2', (211, 187, 170))
    roof_rect(d, 108, 170, 141, 197, ox, oy, (64, 118, 96), '3', (124, 204, 183))
    # fuel pump island
    p = to_px(143, 181, ox, oy); d.rounded_rectangle((p[0] - 5, p[1] - 12, p[0] + 5, p[1] + 12), radius=2, fill=(236, 226, 198, 255), outline=(40, 48, 42), width=1)
    roof_rect(d, 190, 102, 218, 124, ox, oy, (206, 142, 92), '4', (204, 174, 113))
    roof_rect(d, 108, 88, 140, 110, ox, oy, (112, 133, 118), '5', (125, 190, 170))
    # boatshed at shore
    roof_rect(d, 82, 138, 108, 162, ox, oy, (142, 112, 82), '6', (95, 138, 150))
    # camp pads + tents
    rv_pad(d, 242, 86, 262, 101, ox, oy, 1); rv_pad(d, 266, 86, 286, 101, ox, oy, 2)
    rv_pad(d, 242, 66, 262, 81, ox, oy, 3); rv_pad(d, 266, 66, 286, 81, ox, oy, 4)
    for tx, ty in [(252, 118), (268, 121), (281, 113)]: tent(d, tx, ty, ox, oy)
    # old church ruin (north-east)
    rect_m(d, 224, 228, 252, 246, ox, oy, outline=(92, 88, 76, 255), width=3)
    num_badge(d, 238, 237, 8, ox, oy)
    # viewpoint / trailhead & RV parking south
    car_park(d, 160, 54, 188, 76, ox, oy)
    num_badge(d, 174, 65, 10, ox, oy)
    num_badge(d, 100, 128, 7, ox, oy)
    num_badge(d, 112, 140, 9, ox, oy)
    num_badge(d, 100, 152, 6, ox, oy)
    plan_title_tag(d, ox, oy, '湖湾镇 · 湖岸与主街 / 1 m ≈ 2.44 px')
    scale_north(d, ox, oy)
    # landmark labels (few direct)
    halo(d, to_px(60, 38, ox, oy), '瓦卡湖  LAKE WAKA', a.F('cjk', 16), (238, 250, 248), (16, 55, 64), 3)
    halo(d, to_px(204, 28, ox, oy), '↑ 往云脊山口 / 冰川码头', a.F('cjk', 12), (248, 242, 226), (26, 38, 32), 2)
    halo(d, to_px(128, 4, ox, oy), '↓ 往南岸 / 盆地公路', a.F('cjk', 12), (248, 242, 226), (26, 38, 32), 2)

def draw_tussock(ox, oy):
    plan_frame(d, ox, oy, LAND_TUSSOCK)
    rng = np.random.default_rng(22)
    for i in range(34):
        x = rng.uniform(0, 320); y = rng.uniform(0, 250); r = rng.uniform(5, 17)
        cx, cy = to_px(x, y, ox, oy); rr = r * ppm()
        d.ellipse((cx - rr, cy - rr * .55, cx + rr, cy + rr * .55), fill=(196, 176, 128, 90))
    # creek across north
    creek = [(-10, 196), (38, 202), (86, 198), (128, 208), (160, 215), (205, 210), (250, 220), (295, 214), (330, 222)]
    from generate_map import smooth_polyline
    pts = smooth_polyline(creek, 8)
    line_m(d, pts, 13, (33, 79, 92, 255), ox, oy)
    line_m(d, pts, 9.5, WATER, ox, oy)
    # orchard east
    field(d, [(228, 118), (310, 112), (314, 172), (232, 178)], ox, oy, (170, 185, 116), (112, 124, 72), rows=7)
    for gx in range(244, 306, 16):
        for gy in range(128, 170, 15):
            tree(d, gx, gy, 3.2, ox, oy, (85, 125, 63))
    # pasture west/north
    field(d, [(22, 152), (96, 158), (102, 238), (18, 240)], ox, oy, (166, 190, 136), (96, 122, 82))
    for (fx, fy) in [(30, 228), (48, 235), (78, 232), (300, 198), (282, 235), (26, 50), (52, 30)]:
        tree(d, fx, fy, 8, ox, oy, (64, 107, 68))
    # old rail siding diagonal east
    rail = [(256, 0), (258, 45), (268, 92), (282, 145), (300, 196), (316, 228)]
    dashed_m(d, rail, 2.6, (92, 82, 68), ox, oy, 6, 3)
    dashed_m(d, rail, 1.0, (214, 196, 158), ox, oy, 6, 3)
    for k in range(7):
        p = to_px(257 + k * 9, 12 + k * 32, ox, oy); d.line((p[0] - 8, p[1], p[0] + 8, p[1]), fill=(82, 72, 60, 220), width=2)
    # main highway north-south (from south to bridge)
    main = [(140, -5), (144, 35), (150, 78), (150, 120), (150, 160), (151, 198), (156, 214), (176, 232), (204, 250)]
    line_m(d, main, 11, (41, 35, 27, 235), ox, oy)
    line_m(d, main, 6.2, ROAD, ox, oy)
    dashed_m(d, main, 1.2, (255, 236, 205), ox, oy, 7, 7)
    # bridge over creek
    p0 = to_px(143, 204, ox, oy); p1 = to_px(167, 224, ox, oy)
    d.line((p0[0], p0[1], p1[0], p1[1]), fill=(247, 239, 221, 255), width=11)
    d.line((p0[0], p0[1], p1[0], p1[1]), fill=(64, 54, 42, 255), width=2)
    # cross street east-west
    cross = [(22, 122), (60, 122), (105, 122), (150, 120), (195, 122), (235, 124), (292, 118), (322, 114)]
    line_m(d, cross, 8, (45, 38, 29, 230), ox, oy); line_m(d, cross, 4.6, ROAD2, ox, oy)
    # west gravel road to sheep station / trailhead
    west = [(22, 122), (10, 122), (-6, 120)]
    line_m(d, west, 5.5, (52, 43, 32, 230), ox, oy); dashed_m(d, west, 2.8, GRAVEL, ox, oy, 6, 4)
    # creek camp access loop
    camp = [(86, 122), (80, 148), (78, 174), (86, 188)]
    line_m(d, camp, 6.5, (50, 42, 31, 230), ox, oy); line_m(d, camp, 3.6, GRAVEL, ox, oy)
    # footpath along creek / to orchard
    trail = [(86, 188), (120, 188), (156, 190), (196, 188), (232, 192), (270, 200)]
    dashed_m(d, trail, 2.2, TRAIL, ox, oy, 5, 4)
    # buildings
    roof_rect(d, 184, 148, 238, 188, ox, oy, (186, 98, 68), '1', (211, 168, 196))
    for k in range(2):
        p = to_px(183, 158 + k * 14, ox, oy); d.rectangle((p[0] - 14, p[1] - 9, p[0] + 3, p[1] + 9), fill=(58, 66, 60, 220))
    roof_rect(d, 160, 96, 196, 126, ox, oy, (218, 158, 98), '2', (178, 111, 222))
    roof_rect(d, 222, 66, 278, 106, ox, oy, (146, 112, 80), '3', (250, 86, 115))
    # silos
    for sx in [286, 300]:
        p = to_px(sx, 88, ox, oy); d.ellipse((p[0] - 12, p[1] - 22, p[0] + 12, p[1] + 2), fill=(204, 190, 164, 255), outline=(65, 55, 45), width=2)
        d.ellipse((p[0] - 12, p[1] - 26, p[0] + 12, p[1] - 8), fill=(228, 214, 186, 255), outline=(65, 55, 45), width=2)
    roof_rect(d, 88, 132, 128, 162, ox, oy, (156, 150, 134), '4', (108, 147, 231))
    roof_rect(d, 102, 84, 132, 110, ox, oy, (62, 114, 94), '5', (116, 186, 164))
    # fuel pump
    p = to_px(136, 92, ox, oy); d.rounded_rectangle((p[0] - 5, p[1] - 11, p[0] + 5, p[1] + 11), radius=2, fill=(236, 226, 198, 255), outline=(40, 48, 42), width=1)
    # camp
    rv_pad(d, 38, 172, 56, 188, ox, oy, 1); rv_pad(d, 60, 172, 78, 188, ox, oy, 2)
    rv_pad(d, 38, 148, 56, 164, ox, oy, 3); rv_pad(d, 60, 148, 78, 164, ox, oy, 4)
    tent(d, 44, 132, ox, oy); tent(d, 64, 134, ox, oy); tent(d, 80, 140, ox, oy)
    # old rail platform ruin
    rect_m(d, 244, 104, 266, 118, ox, oy, outline=(88, 80, 64, 255), width=3)
    num_badge(d, 255, 111, 8, ox, oy)
    # RV parking south
    car_park(d, 160, 44, 190, 66, ox, oy); num_badge(d, 175, 55, 10, ox, oy)
    # trailhead west
    num_badge(d, 30, 130, 9, ox, oy)
    plan_title_tag(d, ox, oy, '金草镇 · 盆地主街与果园 / 1 m ≈ 2.44 px')
    scale_north(d, ox, oy)
    halo(d, to_px(116, 215, ox, oy), '金草溪  CREEK', a.F('cjk', 14), (238, 250, 248), (16, 55, 64), 3)
    halo(d, to_px(278, 150, ox, oy), '苹果 / 杏园', a.F('cjk', 13), (35, 54, 30), (244, 236, 210), 2)
    halo(d, to_px(178, 235, ox, oy), '↑ 往风脊 / 云脊山口', a.F('cjk', 12), (248, 242, 226), (26, 38, 32), 2)
    halo(d, to_px(144, 4, ox, oy), '↓ 往南岸渡口 / 南岸牧场', a.F('cjk', 12), (248, 242, 226), (26, 38, 32), 2)

def draw_southfield(ox, oy):
    plan_frame(d, ox, oy, LAND_GREEN)
    rng = np.random.default_rng(32)
    for i in range(34):
        x = rng.uniform(0, 320); y = rng.uniform(0, 250); r = rng.uniform(6, 18)
        cx, cy = to_px(x, y, ox, oy); rr = r * ppm()
        d.ellipse((cx - rr, cy - rr * .55, cx + rr, cy + rr * .55), fill=(160, 184, 138, 90))
    # sea at south bottom
    water_poly(d, [(-10, -8), (330, -8), (330, 22), (270, 26), (200, 22), (140, 28), (85, 24), (30, 30), (-10, 26)], ox, oy, (72, 157, 172))
    # waka river from west/north to estuary
    river = [(-8, 168), (30, 155), (52, 136), (62, 108), (70, 80), (82, 54), (98, 34), (108, 18)]
    pts = []
    # simple smooth via catmull
    rp = [(-8, 168), (30, 155), (52, 136), (62, 108), (70, 80), (82, 54), (98, 34), (108, 18)]
    for i in range(len(rp) - 1):
        p0 = rp[max(i - 1, 0)]; p1 = rp[i]; p2 = rp[i + 1]; p3 = rp[min(i + 2, len(rp) - 1)]
        for j in range(10):
            t = j / 10; t2 = t * t; t3 = t2 * t
            xx = 0.5 * (2 * p1[0] + (-p0[0] + p2[0]) * t + (2 * p0[0] - 5 * p1[0] + 4 * p2[0] - p3[0]) * t2 + (-p0[0] + 3 * p1[0] - 3 * p2[0] + p3[0]) * t3)
            yy = 0.5 * (2 * p1[1] + (-p0[1] + p2[1]) * t + (2 * p0[1] - 5 * p1[1] + 4 * p2[1] - p3[1]) * t2 + (-p0[1] + 3 * p1[1] - 3 * p2[1] + p3[1]) * t3)
            pts.append((xx, yy))
    pts.append(rp[-1])
    line_m(d, pts, 15, (32, 76, 88, 255), ox, oy); line_m(d, pts, 10.5, WATER, ox, oy)
    # pastures/fields
    field(d, [(168, 208), (300, 224), (304, 246), (164, 240)], ox, oy, (166, 189, 137), (92, 118, 78), rows=5)
    field(d, [(226, 140), (312, 140), (312, 192), (232, 186)], ox, oy, (188, 194, 140), (112, 120, 74), rows=5)
    field(d, [(20, 190), (96, 196), (102, 242), (20, 242)], ox, oy, (172, 192, 140), (94, 118, 80))
    # trees
    for (fx, fy) in [(276, 206), (300, 212), (250, 242), (222, 244), (18, 232), (48, 234), (78, 236), (302, 92), (280, 78), (24, 82)]:
        tree(d, fx, fy, 8, ox, oy, (60, 104, 66))
    # roads
    main = [(152, 252), (150, 214), (150, 179), (150, 150), (150, 112), (148, 78), (148, 48), (154, 24)]
    line_m(d, main, 11, (41, 35, 27, 235), ox, oy); line_m(d, main, 6.2, ROAD, ox, oy)
    dashed_m(d, main, 1.2, (255, 236, 205), ox, oy, 7, 7)
    # cross street west with bridge over river, east to camp
    cross = [(-4, 130), (35, 132), (62, 132), (95, 132), (150, 130), (200, 130), (238, 128)]
    line_m(d, cross, 8, (45, 38, 29, 230), ox, oy); line_m(d, cross, 4.6, ROAD2, ox, oy)
    # bridge over river around x=64,y132
    p0 = to_px(48, 132, ox, oy); p1 = to_px(82, 132, ox, oy)
    d.line((p0[0], p0[1], p1[0], p1[1]), fill=(247, 239, 221, 255), width=10); d.line((p0[0], p0[1], p1[0], p1[1]), fill=(64, 54, 42, 255), width=2)
    # ferry terminal loop
    loop = [(150, 78), (180, 76), (204, 66), (204, 48), (182, 42), (158, 48), (148, 56)]
    line_m(d, loop, 7, (48, 40, 30, 230), ox, oy); line_m(d, loop, 4.0, ROAD2, ox, oy)
    # camp access
    camp = [(238, 128), (254, 118), (256, 104), (244, 96)]
    line_m(d, camp, 6, (50, 42, 31, 230), ox, oy); line_m(d, camp, 3.4, GRAVEL, ox, oy)
    # wharf into sea
    d.rectangle((to_px(152, 18, ox, oy)[0], to_px(152, 18, ox, oy)[1], to_px(196, 4, ox, oy)[0], to_px(196, 4, ox, oy)[1]), fill=(170, 142, 104, 255), outline=(56, 46, 38, 255), width=2)
    for xx in [158, 172, 186]:
        p = to_px(xx, 12, ox, oy); d.ellipse((p[0] - 3, p[1] - 3, p[0] + 3, p[1] + 3), fill=(70, 56, 44, 255))
    # footpaths: river walk, pasture lookout
    trail1 = [(112, 130), (92, 148), (78, 166), (92, 184), (130, 190), (150, 190)]
    dashed_m(d, trail1, 2.2, TRAIL, ox, oy, 5, 4)
    trail2 = [(238, 128), (264, 150), (276, 182), (286, 204)]
    dashed_m(d, trail2, 2.2, TRAIL, ox, oy, 5, 4)
    # buildings
    roof_rect(d, 190, 140, 246, 178, ox, oy, (188, 96, 66), '1', (218, 235, 211))
    for k in range(2):
        p = to_px(189, 150 + k * 13, ox, oy); d.rectangle((p[0] - 13, p[1] - 8, p[0] + 2, p[1] + 8), fill=(58, 66, 60, 220))
    roof_rect(d, 94, 162, 152, 202, ox, oy, (144, 112, 80), '2', (123, 190, 168))
    for sx in [160, 173]:
        p = to_px(sx, 184, ox, oy); d.ellipse((p[0] - 10, p[1] - 18, p[0] + 10, p[1] + 2), fill=(204, 190, 164, 255), outline=(65, 55, 45), width=2)
        d.ellipse((p[0] - 10, p[1] - 22, p[0] + 10, p[1] - 7), fill=(228, 214, 186, 255), outline=(65, 55, 45), width=2)
    roof_rect(d, 166, 94, 196, 120, ox, oy, (221, 162, 100), '3', (187, 115, 226))
    roof_rect(d, 156, 34, 194, 56, ox, oy, (62, 112, 98), '4', (166, 206, 197))
    roof_rect(d, 196, 46, 224, 68, ox, oy, (120, 111, 94), '4b', (211, 63, 53))
    # camp pads
    rv_pad(d, 258, 102, 276, 118, ox, oy, 1); rv_pad(d, 282, 102, 300, 118, ox, oy, 2)
    rv_pad(d, 258, 124, 276, 140, ox, oy, 3); rv_pad(d, 282, 124, 300, 140, ox, oy, 4)
    tent(d, 270, 150, ox, oy); tent(d, 288, 152, ox, oy); tent(d, 304, 144, ox, oy)
    # old station ruin west/south
    roof_rect(d, 64, 70, 102, 96, ox, oy, (150, 138, 114), '6', (86, 131, 118), ridge=False)
    rect_m(d, 64, 70, 102, 96, ox, oy, outline=(82, 76, 62, 255), width=3)
    roof_rect(d, 204, 196, 230, 216, ox, oy, (84, 132, 109), '7', (214, 151, 119))
    # RV parking / dump near south entrance
    car_park(d, 118, 58, 144, 82, ox, oy); num_badge(d, 131, 70, 9, ox, oy)
    num_badge(d, 284, 206, 8, ox, oy)
    num_badge(d, 112, 132, 10, ox, oy)
    num_badge(d, 162, 46, 5, ox, oy)
    plan_title_tag(d, ox, oy, '南岸牧场 · 渡口与牧场镇 / 1 m ≈ 2.44 px')
    scale_north(d, ox, oy)
    halo(d, to_px(46, 110, ox, oy), '瓦卡河  WAKA R.', a.F('cjk', 13), (238, 250, 248), (16, 55, 64), 3)
    halo(d, to_px(240, 12, ox, oy), '南岸渡口 · 后续地图 / 剧情门', a.F('cjk', 13), (252, 242, 224), (28, 34, 28), 2)
    halo(d, to_px(152, 244, ox, oy), '↑ 往金草镇 / 云脊山口', a.F('cjk', 12), (248, 242, 226), (26, 38, 32), 2)

def halo(pos, text, font, fill, stroke, sw=2, anchor='mm'):
    # draw on canvas via global d? Instead helper returns draw direct; we call with current image handled outside.
    pass

# Redefine halo to work with active ImageDraw stored globally
_ACTIVE = None
def _halo_draw(pos, text, font, fill, stroke, sw=2, anchor='mm'):
    d = _ACTIVE
    d.text(pos, text, font=font, fill=a.rgba(fill), stroke_width=sw, stroke_fill=a.rgba(stroke), anchor=anchor)

# monkey-patch town functions' halo calls by defining a wrapper that uses current draw
def halo(*args, **kwargs):
    if args and hasattr(args[0], 'text'):
        args = args[1:]
    pos, text, font, fill, stroke = args[:5]
    sw = args[5] if len(args) > 5 else kwargs.get('sw', 2)
    anchor = kwargs.get('anchor', 'mm')
    _halo_draw(pos, text, font, fill, stroke, sw, anchor)

# ---------- card layout ----------
TOWNS = [
    {
        'key': 'lakeside', 'name': '湖湾镇', 'en': 'LAKESIDE', 'badge': '回收站 01 · 主车库 / HUB',
        'tagline': '湖畔主城 · 房车基地与湖岸码头 / LAKEFRONT HUB TOWN',
        'draw': draw_lakeside,
        'palette': [(186, 96, 66), (222, 163, 102), (64, 118, 96)],
        'key_items': [
            ('1', '主车库 & 回收站 01', 'RV 三工位 / 零件 / 回收', (190, 96, 66)),
            ('2', '湖湾旅社 & 酒馆', '过夜 / 情报 / 委托板', (222, 163, 102)),
            ('3', '补给站 & 柴油/水', '燃料 / 净水 / 露营物资', (64, 118, 96)),
            ('4', '湖畔咖啡馆', '热食 / 休息 / 事件对话', (206, 142, 92)),
            ('5', '诊所 & 护林站', '治疗 / 区域地图 / 步道信息', (112, 133, 118)),
            ('6', '湖湾码头 & 船屋', '栈桥 / 钓鱼 / 湖上事件', (142, 112, 82)),
            ('7', '湖畔营地', '4 RV 位 + 3 帐篷位', (155, 166, 150)),
            ('8', '老教堂遗址', '步行可达 / 探索点 / 夜间事件', (150, 146, 132)),
            ('9', '湖滨观景台', '湖景 / 拍照点 / 步道入口', (120, 142, 126)),
            ('10', 'RV 停车 & 排污加水', '南入口公共停靠 / 补给', (172, 174, 162)),
        ],
        'rv': ['主车库可检修 / 改装（3 工位）', '回收站 01：卖货 / 补零件 / 存档', '营地 4 RV 位 + 加水排污', '停车 / 掉头：南入口回车场'],
        'walk': ['湖岸步道：码头—观景台—教堂遗址（约 650m，8 分钟）', '湖滨步道入口 → 湖西步道 / 南岸观景', '林缘小径 → 东北观景台（短途拍照点）'],
        'events': ['E01 抛锚房车（镇南公路）', '营地商人 / 酒馆委托板', '码头钓鱼人 / 教堂夜间传闻'],
        'notes': '定位：第一座主城、玩家最早获得的“移动基地”服务；镇中心紧凑，步行 5–8 分钟可逛完；房车停靠集中在东侧车库与南入口。',
    },
    {
        'key': 'tussock', 'name': '金草镇', 'en': 'TUSSOCK CREEK', 'badge': '回收站 02 · 补给 / 工坊',
        'tagline': '金色盆地小镇 · 果园与旧铁路 / INLAND BASIN TOWN',
        'draw': draw_tussock,
        'palette': [(186, 98, 68), (218, 158, 98), (146, 112, 80)],
        'key_items': [
            ('1', '回收站 02 & 修车铺', 'RV 两工位 / 轮胎 / 拖车件', (186, 98, 68)),
            ('2', '金草酒馆 & 邮局', '过夜 / 纸条任务 / 传闻', (218, 158, 98)),
            ('3', '羊毛与谷物合作社', '补给 / 交易 / 大宗货物点', (146, 112, 80)),
            ('4', '旧采金博物馆', '历史线索 / 淘金地图', (156, 150, 134)),
            ('5', '杂货补给 & 柴油', '燃料 / 水 / 基础零件', (62, 114, 94)),
            ('6', '苹果 / 杏园', '步行采摘 / 农事委托', (150, 180, 96)),
            ('7', '金草溪营地', '4 RV 位 + 3 帐篷位 / 溪边', (155, 166, 150)),
            ('8', '旧铁路站台', '旧轨道 / 货仓废墟 / 搜刮', (120, 110, 92)),
            ('9', '西侧步道口', '通往矿洞 / 尾矿 / 瀑布谷', (150, 140, 112)),
            ('10', 'RV 停车 & 加水', '南入口 / 集市日停靠', (172, 174, 162)),
        ],
        'rv': ['修车铺：轮胎 / 悬挂 / 拖车件', '回收站 02：交易 / 补给 / 存档', '溪边营地：4 RV 位 / 淡水取水', '南入口回车场 / 集市临时停靠'],
        'walk': ['溪岸步道：营地—镇中心—果园（约 700m，8 分钟）', '西侧矿工步道 → 矿洞 / 瀑布谷（步行 25 分钟）', '旧铁路步道 → 站台废墟 / 风脊环线入口'],
        'events': ['E04 东丘牧场主（镇东公路）', 'E07 旧油桶（盆地公路）', '酒馆委托板 / 果园季节性事件 / 博物馆线索'],
        'notes': '定位：内陆资源与交易型城镇；房车补给偏重轮胎/拖车件；大量步行短途探索与旧采金遗迹，保留“中奥塔哥金色草甸”气质。',
    },
    {
        'key': 'southfield', 'name': '南岸牧场', 'en': 'SOUTHFIELD', 'badge': '回收站 03 · 牧场 / 渡口',
        'tagline': '南岸牧场镇 · 渡口与海岸线 / PASTURE & FERRY TOWN',
        'draw': draw_southfield,
        'palette': [(188, 96, 66), (144, 112, 80), (62, 112, 98)],
        'key_items': [
            ('1', '回收站 03 & 拖车改装点', 'RV 两工位 / 拖车 / 农用改装', (188, 96, 66)),
            ('2', '牧场合作社 & 羊毛仓', '补给 / 交易 / 牧场委托', (144, 112, 80)),
            ('3', '南岸商店 & 咖啡馆', '热食 / 杂货 / 休息存档', (221, 162, 100)),
            ('4', '南岸渡口站房', '候船 / 售票 / 后续地图剧情门', (62, 112, 98)),
            ('4b', '渡口货仓', '搜刮 / 托运 / 支线任务', (120, 111, 94)),
            ('5', '渡口栈桥', '码头 / 钓鱼 / 海风事件', (170, 142, 104)),
            ('6', '旧火车站 & 货仓', '废墟 / 旧轨道 / 夜间事件', (150, 138, 114)),
            ('7', '兽医 & 护林站', '治疗 / 牧场任务 / 动物事件', (84, 132, 109)),
            ('8', '牧场观景台', '步行可达 / 全景 / 拍照点', (120, 142, 126)),
            ('9', 'RV 停车 & 排污加水', '南入口 / 渡口前停靠', (172, 174, 162)),
            ('10', '河岸步道口', '瓦卡河口 / 牧场河岸步道', (150, 140, 112)),
        ],
        'rv': ['拖车改装点：拖挂 / 农用配件', '回收站 03：交易 / 存档', '牧场营地：4 RV 位 + 淡水/排污', '渡口回车场：进入渡轮前调头'],
        'walk': ['河岸步道：镇中心—旧车站—河口（约 600m，7 分钟）', '牧场步道 → 观景台 / 海崖观景（约 900m，12 分钟）', '旧车站探索 → 渡口货仓（步行链）'],
        'events': ['E05 南岸渡口传闻（镇西公路）', 'E09 渡口仓库（东南）', '牧场主委托 / 渡口剧情门 / 旧车站夜间事件'],
        'notes': '定位：南岸终点与剧情门；房车可在此准备远行与渡运；保留海岸/渡口元素，但“峡湾”与“火山地热”不在本图，留给后续地图。',
    },
]

def draw_card(sheet, draw_obj, x, y, w, h, town):
    global _ACTIVE, d
    d = draw_obj
    _ACTIVE = d
    d.rounded_rectangle((x, y, x + w, y + h), radius=14, fill=a.rgba(a.CARD), outline=a.rgba((48, 70, 62)), width=2)
    # header
    d.text((x + 30, y + 20), town['name'], font=a.F('song', 38), fill=a.rgba(a.CREAM))
    d.text((x + 30 + d.textlength(town['name'], font=a.F('song', 38)) + 16, y + 36), town['en'], font=a.F('din', 20), fill=a.rgba(a.AMBER))
    d.text((x + 30, y + 70), town['tagline'], font=a.F('cjk', 15), fill=a.rgba(a.MUTED))
    # badge right
    bw = d.textlength(town['badge'], font=a.F('cjkb', 14)) + 24
    d.rounded_rectangle((x + w - 30 - bw, y + 28, x + w - 30, y + 58), radius=7, fill=a.rgba((28, 76, 58)), outline=a.rgba((128, 192, 154)), width=1)
    d.text((x + w - 30 - bw + 12, y + 35), town['badge'], font=a.F('cjkb', 14), fill=a.rgba(a.CREAM))
    # plan
    ox, oy = x + PLAN_X_OFF, y + PLAN_Y_OFF
    _ACTIVE = d
    town['draw'](ox, oy)
    d = _ACTIVE
    d.rectangle((ox, oy, ox + PLAN_W, oy + PLAN_H), outline=a.rgba((22, 34, 29)), width=3)
    # key list 2 cols x 5 rows (11 items -> 6 left, 5 right)
    ky = oy + PLAN_H + 22
    items = town['key_items']
    split = (len(items) + 1) // 2
    cols = [items[:split], items[split:]]
    col_w = 378
    row_h = 43
    for ci, col in enumerate(cols):
        for ri, (num, title, sub, colr) in enumerate(col):
            cx0 = x + 34 + ci * (col_w + 18)
            cy0 = ky + ri * row_h
            d.ellipse((cx0, cy0, cx0 + 28, cy0 + 28), fill=a.rgba(colr), outline=a.rgba((240, 232, 212)), width=1)
            d.text((cx0 + 14, cy0 + 13), num, font=a.F('din', 13 if len(num) <= 2 else 11), fill=a.rgba(a.CREAM), anchor='mm')
            d.text((cx0 + 38, cy0 - 1), title, font=a.F('cjkb', 15), fill=a.rgba(a.CREAM))
            d.text((cx0 + 38, cy0 + 19), sub, font=a.F('cjk', 12), fill=a.rgba(a.MUTED))
    # sections below key
    sy = ky + split * row_h + 10
    # divider
    d.line((x + 30, sy - 6, x + w - 30, sy - 6), fill=a.rgba((48, 70, 62)), width=1)
    # RV base block
    d.text((x + 34, sy), '房车基地功能', font=a.F('cjkb', 17), fill=a.rgba(a.AMBER))
    d.text((x + 164, sy + 3), 'RV BASE & SERVICES', font=a.F('din', 13), fill=a.rgba(a.MUTED))
    yy = sy + 30
    for item in town['rv']:
        d.text((x + 36, yy), '•', font=a.F('cjkb', 15), fill=a.rgba(a.AMBER))
        d.text((x + 52, yy), item, font=a.F('cjk', 14), fill=a.rgba(a.CREAM)); yy += 22
    # walking routes block (right column?) below RV
    yy += 6
    d.text((x + 34, yy), '步行探索', font=a.F('cjkb', 17), fill=a.rgba(a.AMBER))
    d.text((x + 118, yy + 3), 'WALKING LAYER', font=a.F('din', 13), fill=a.rgba(a.MUTED))
    yy += 28
    for item in town['walk']:
        # wrap at col width
        maxw = w - 84
        line = ''; lines = []
        for ch in item:
            if d.textlength(line + ch, font=a.F('cjk', 14)) > maxw:
                lines.append(line); line = ch
            else: line += ch
        if line: lines.append(line)
        d.text((x + 36, yy), '›', font=a.F('din', 15), fill=a.rgba(a.TEAL))
        for j, ln in enumerate(lines):
            d.text((x + 52, yy + j * 20), ln, font=a.F('cjk', 14), fill=a.rgba(a.CREAM))
        yy += max(1, len(lines)) * 20 + 4
    # events line
    yy += 4
    d.text((x + 34, yy), '事件与剧情挂钩', font=a.F('cjkb', 17), fill=a.rgba(a.AMBER))
    yy += 28
    ev_text = '  ·  '.join(town['events'])
    line = ''; lines = []
    for ch in ev_text:
        if d.textlength(line + ch, font=a.F('cjk', 13)) > w - 84:
            lines.append(line); line = ch
        else: line += ch
    if line: lines.append(line)
    for j, ln in enumerate(lines):
        d.text((x + 36, yy + j * 19), ln, font=a.F('cjk', 13), fill=a.rgba(a.MUTED))
    yy += len(lines) * 19 + 12
    # design note
    d.rounded_rectangle((x + 30, yy, x + w - 30, min(y + h - 20, yy + 100)), radius=8, fill=a.rgba((22, 38, 34)), outline=a.rgba((48, 70, 62)), width=1)
    d.text((x + 44, yy + 12), '设计要点', font=a.F('cjkb', 14), fill=a.rgba(a.AMBER))
    note = town['notes']; line = ''; lines = []
    for ch in note:
        if d.textlength(line + ch, font=a.F('cjk', 13)) > w - 112:
            lines.append(line); line = ch
        else: line += ch
    if line: lines.append(line)
    for j, ln in enumerate(lines[:3]):
        d.text((x + 44, yy + 35 + j * 19), ln, font=a.F('cjk', 13), fill=a.rgba(a.MUTED))

def main():
    sheet = Image.new('RGBA', (SW, SH), a.rgba(a.DARK))
    d = ImageDraw.Draw(sheet)
    for yy in range(0, SH, 4):
        t = yy / SH
        d.rectangle((0, yy, SW, yy + 4), fill=(int(18 + 5 * t), int(31 + 6 * t), int(28 + 6 * t), 255))
    d.rectangle((0, 0, SW, 124), fill=(15, 26, 23, 255))
    d.line((60, 124, SW - 60, 124), fill=a.rgba((50, 72, 64)), width=2)
    # header
    mx0, my0 = 70, 62
    d.arc((mx0 - 22, my0 - 28, mx0 + 22, my0 + 16), 200, 340, fill=a.rgba(a.AMBER), width=4)
    d.line((mx0 - 28, my0 + 4, mx0 + 28, my0 + 4), fill=a.rgba(a.CREAM), width=3)
    d.text((112, 30), 'ROADLIGHT  /  余晖公路  /  WORLD DESIGN 02 — SUPPLEMENT', font=a.F('hei', 19), fill=a.rgba(a.AMBER))
    d.text((112, 55), '三座城镇详细规划', font=a.F('song', 48), fill=a.rgba(a.CREAM))
    d.text((560, 78), 'LAKESIDE  /  TUSSOCK CREEK  /  SOUTHFIELD', font=a.F('avenir', 21), fill=a.rgba(a.MUTED))
    d.text((SW - 70, 42), '16.0 × 10.0 km 开放地图块  ·  房车基地 + 步行探索层', font=a.F('cjkb', 19), fill=a.rgba(a.CREAM), anchor='ra')
    d.text((SW - 70, 76), 'TOWN SCALE 1 m ≈ 2.44 px  ·  城镇平面为设计示意，建筑位置可在实现阶段微调', font=a.F('cjk', 14), fill=a.rgba(a.MUTED), anchor='ra')
    # three cards
    xs = [60, 970, 1880]
    for i, town in enumerate(TOWNS):
        draw_card(sheet, d, xs[i], CARD_Y, CARD_W, CARD_H, town)
    d = ImageDraw.Draw(sheet)
    # footer
    d.text((60, SH - 34), 'ROADLIGHT WORLD DESIGN  /  南岛 · 湖岭  /  三镇详细规划 v2.0  ·  与主地图 v2 配套  ·  峡湾 / 北岛火山地热等元素保留给后续地图', font=a.F('cjk', 13), fill=a.rgba((115, 133, 123)))
    out = os.path.join(OUT, 'nz_south_towns_detail_v2.png')
    sheet.convert('RGB').save(out)
    print('saved', out)

if __name__ == '__main__':
    main()
