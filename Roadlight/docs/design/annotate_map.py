# Appended annotation/render helper module for generate_map.py
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageEnhance, ImageFilter
from generate_map import smooth_polyline, resample_polyline

SHEET_W, SHEET_H = 2800, 1800
MAP_X, MAP_Y = 70, 162
MAP_W, MAP_H = 1760, 1100
SX, SW = 1878, 852

PAPER = (243, 238, 226)
INK = (27, 40, 36)
DARK = (18, 30, 27)
CARD = (28, 47, 42)
CARD2 = (33, 55, 49)
CREAM = (244, 238, 225)
MUTED = (166, 183, 172)
AMBER = (224, 158, 96)
TERRA = (208, 92, 53)
TEAL = (84, 180, 175)
GREEN = (48, 118, 86)
GOLD = (197, 165, 104)

FONT_FILES = {
    'cjk': ('/System/Library/Fonts/Hiragino Sans GB.ttc', 0),
    'cjkb': ('/System/Library/Fonts/Hiragino Sans GB.ttc', 2),
    'hei': ('/System/Library/Fonts/Hiragino Sans GB.ttc', 2),
    'song': ('/System/Library/Fonts/Supplemental/Songti.ttc', 0),
    'din': ('/System/Library/Fonts/Supplemental/DIN Alternate Bold.ttf', 0),
    'dincond': ('/System/Library/Fonts/Supplemental/DIN Condensed Bold.ttf', 0),
    'avenir': ('/System/Library/Fonts/Avenir Next Condensed.ttc', 0),
}
_font_cache = {}
def F(kind, size):
    key = (kind, size)
    if key not in _font_cache:
        path, idx = FONT_FILES[kind]
        _font_cache[key] = ImageFont.truetype(path, size, index=idx)
    return _font_cache[key]

def rgba(c, a=255):
    return (c[0], c[1], c[2], a) if len(c) == 3 else c

def text_sprite(text, font, fill, stroke_width=0, stroke_fill=None, pad=4):
    dummy = ImageDraw.Draw(Image.new('RGBA', (4, 4)))
    bbox = dummy.textbbox((0, 0), text, font=font, stroke_width=stroke_width)
    w = max(2, bbox[2] - bbox[0] + pad * 2)
    h = max(2, bbox[3] - bbox[1] + pad * 2)
    img = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.text((pad - bbox[0], pad - bbox[1]), text, font=font, fill=rgba(fill), stroke_width=stroke_width, stroke_fill=rgba(stroke_fill) if stroke_fill else None)
    return img

def paste_rotated(base, sprite, center, angle_deg):
    rot = sprite.rotate(angle_deg, resample=Image.Resampling.BICUBIC, expand=True)
    x = int(center[0] - rot.width / 2)
    y = int(center[1] - rot.height / 2)
    base.alpha_composite(rot, (x, y))

def draw_spaced_text(base, center, text, font, fill, spacing=4, stroke_width=0, stroke_fill=None, angle=0):
    # render letter-spaced text into a sprite
    widths = []
    dummy = ImageDraw.Draw(Image.new('RGBA', (4, 4)))
    for ch in text:
        bb = dummy.textbbox((0, 0), ch, font=font)
        widths.append(bb[2] - bb[0])
    total = sum(widths) + spacing * max(0, len(text) - 1)
    asc, desc = font.getmetrics()
    h = asc + desc + 8
    img = Image.new('RGBA', (max(2, int(total) + 10), h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    x = 5
    for ch, w in zip(text, widths):
        d.text((x, 2), ch, font=font, fill=rgba(fill), stroke_width=stroke_width, stroke_fill=rgba(stroke_fill) if stroke_fill else None)
        x += w + spacing
    if angle:
        img = img.rotate(angle, resample=Image.Resampling.BICUBIC, expand=True)
    base.alpha_composite(img, (int(center[0] - img.width / 2), int(center[1] - img.height / 2)))

def pill(base, xy, title, sub='', icon=None, variant='light', font_size=19, anchor='lt'):
    """Draw a labelled pill at xy (top-left anchor). Returns bounding box."""
    d = ImageDraw.Draw(base)
    ft = F('cjkb', font_size)
    fs = F('cjk', max(11, font_size - 6))
    tw = d.textlength(title, font=ft)
    sw = d.textlength(sub, font=fs) if sub else 0
    icon_w = 26 if icon else 0
    padx = 10
    w = int(max(tw, sw) + icon_w + padx * 2)
    h = int(font_size + (font_size - 3 if sub else 4) + 12)
    x, y = int(xy[0]), int(xy[1])
    if variant == 'dark':
        bg = rgba(DARK, 232); fg = CREAM; subc = MUTED; border = rgba(AMBER, 220)
    elif variant == 'station':
        bg = rgba((27, 72, 55), 240); fg = CREAM; subc = (197, 224, 206); border = rgba((130, 196, 158), 230)
    elif variant == 'gate':
        bg = rgba((50, 35, 22), 240); fg = (255, 232, 202); subc = AMBER; border = rgba(AMBER, 240)
    else:
        bg = rgba((248, 243, 232), 232); fg = INK; subc = (78, 86, 78); border = rgba((32, 42, 36), 180)
    d.rounded_rectangle((x - 2, y - 2, x + w + 2, y + h + 2), radius=8, fill=(10, 16, 14, 60))
    d.rounded_rectangle((x, y, x + w, y + h), radius=7, fill=bg, outline=border, width=2)
    if icon:
        draw_icon(d, icon, (x + padx + 8, y + h // 2), 9, fg if variant != 'light' else INK)
    tx = x + padx + icon_w
    d.text((tx, y + 4), title, font=ft, fill=fg)
    if sub:
        d.text((tx, y + 5 + font_size), sub, font=fs, fill=subc)
    return (x, y, x + w, y + h)

def draw_icon(d, kind, c, r, col):
    x, y = c
    if kind == 'town':
        d.ellipse((x - r - 2, y - r - 2, x + r + 2, y + r + 2), fill=rgba(CREAM), outline=rgba(INK), width=2)
        d.ellipse((x - r * .42, y - r * .42, x + r * .42, y + r * .42), fill=rgba(TERRA), outline=rgba(INK), width=1)
    elif kind == 'station':
        d.rounded_rectangle((x - r, y - r, x + r, y + r), radius=3, fill=rgba((53, 140, 100)), outline=rgba(CREAM), width=1)
        for k in range(3):
            a = -math.pi / 2 + k * 2 * math.pi / 3
            d.line((x + math.cos(a) * r * .55, y + math.sin(a) * r * .55, x + math.cos(a + 1.8) * r * .55, y + math.sin(a + 1.8) * r * .55), fill=rgba(CREAM), width=2)
    elif kind == 'peak':
        d.polygon([(x, y - r), (x - r * 1.15, y + r * .8), (x + r * 1.15, y + r * .8)], fill=rgba((244, 246, 247)), outline=rgba(INK))
        d.line([(x, y - r), (x - r * 1.15, y + r * .8), (x + r * 1.15, y + r * .8), (x, y - r)], fill=rgba(INK), width=2)
        d.polygon([(x, y - r), (x - r * .45, y - r * .15), (x, y - r * .28), (x + r * .42, y - r * .1)], fill=rgba((255, 255, 255)))
    elif kind == 'hut':
        d.polygon([(x, y - r), (x + r, y), (x + r, y + r), (x - r, y + r), (x - r, y)], fill=rgba(CREAM), outline=rgba(INK))
        d.line([(x, y - r), (x + r, y), (x + r, y + r), (x - r, y + r), (x - r, y), (x, y - r)], fill=rgba(INK), width=2)
        d.rectangle((x - r * .25, y + r * .3, x + r * .25, y + r), fill=rgba(INK))
    elif kind == 'jetty':
        d.line((x - r, y + r * .4, x + r, y + r * .4), fill=rgba(INK), width=3)
        for ox in (-r * .6, 0, r * .6):
            d.line((x + ox, y - r * .2, x + ox, y + r), fill=rgba(INK), width=2)
    elif kind == 'ruin':
        d.line((x - r, y + r, x + r, y - r), fill=rgba(AMBER), width=3)
        d.line((x + r, y + r, x - r, y - r), fill=rgba(AMBER), width=3)
        d.arc((x - r, y - r, x + r, y + r), 200, 340, fill=rgba(CREAM), width=2)
    elif kind == 'wind':
        d.line((x, y + r, x, y - r * .2), fill=rgba(CREAM), width=2)
        for a in (-math.pi / 2, -math.pi / 2 + 2.1, -math.pi / 2 + 4.2):
            d.line((x, y - r * .2, x + math.cos(a) * r, y - r * .2 + math.sin(a) * r), fill=rgba(CREAM), width=2)
    elif kind == 'bridge':
        d.line((x - r, y - r * .5, x + r, y - r * .5), fill=rgba(CREAM), width=3)
        d.line((x - r * .7, y - r * .5, x - r * .7, y + r * .7), fill=rgba(CREAM), width=2)
        d.line((x + r * .7, y - r * .5, x + r * .7, y + r * .7), fill=rgba(CREAM), width=2)
    elif kind == 'view':
        d.ellipse((x - r, y - r * .6, x + r, y + r * .6), outline=rgba(CREAM), width=2)
        d.ellipse((x - r * .3, y - r * .3, x + r * .3, y + r * .3), fill=rgba(AMBER))
    elif kind == 'lock':
        d.rounded_rectangle((x - r * .7, y - r * .1, x + r * .7, y + r), radius=2, fill=rgba(AMBER), outline=rgba(INK), width=1)
        d.arc((x - r * .45, y - r * 1.15, x + r * .45, y + r * .1), 180, 360, fill=rgba(AMBER), width=2)
    elif kind == 'waterfall':
        for k in range(3):
            d.line((x - r * .6 + k * r * .5, y - r, x - r * .6 + k * r * .5, y + r), fill=rgba(TEAL), width=2)
    elif kind == 'camp':
        # tent
        d.polygon([(x, y - r), (x + r, y + r * .75), (x - r, y + r * .75)], fill=rgba((228, 190, 120)), outline=rgba(INK))
        d.line([(x, y - r), (x + r, y + r * .75), (x - r, y + r * .75), (x, y - r)], fill=rgba(INK), width=2)
        d.line((x, y - r * .1, x, y + r * .75), fill=rgba(INK), width=1)
    elif kind == 'event':
        d.polygon([(x, y - r), (x + r, y), (x, y + r), (x - r, y)], fill=rgba((238, 178, 96)), outline=rgba(INK))
        d.line([(x, y - r), (x + r, y), (x, y + r), (x - r, y), (x, y - r)], fill=rgba(INK), width=2)
        d.ellipse((x - 2, y - 2, x + 2, y + 2), fill=rgba(INK))

def draw_polyline(d, pts, width, fill, joint='curve'):
    if len(pts) < 2: return
    d.line([(float(x), float(y)) for x, y in pts], fill=rgba(fill), width=int(width), joint=joint)
    # round caps
    r = width / 2
    for p in (pts[0], pts[-1]):
        d.ellipse((p[0] - r, p[1] - r, p[0] + r, p[1] + r), fill=rgba(fill))

def draw_dashed(d, pts, dash, gap, width, fill):
    # walk arc-length
    acc = 0.0; on = True
    seg_out = []
    for i in range(len(pts) - 1):
        ax, ay = pts[i]; bx, by = pts[i + 1]
        seg_len = math.hypot(bx - ax, by - ay)
        if seg_len < 1e-6: continue
        pos = 0.0
        while pos < seg_len:
            lim = dash if on else gap
            step = min(lim - acc, seg_len - pos)
            if on:
                t0 = pos / seg_len; t1 = (pos + step) / seg_len
                p0 = (ax + (bx - ax) * t0, ay + (by - ay) * t0)
                p1 = (ax + (bx - ax) * t1, ay + (by - ay) * t1)
                if seg_out and (abs(seg_out[-1][0] - p0[0]) + abs(seg_out[-1][1] - p0[1]) < 1.5):
                    seg_out.append(p1)
                else:
                    if len(seg_out) >= 2: draw_polyline(d, seg_out, width, fill)
                    elif len(seg_out) == 1: draw_polyline(d, [seg_out[0], seg_out[0]], width, fill)
                    seg_out = [p0, p1]
            pos += step; acc += step
            if acc >= lim - 1e-6:
                acc = 0.0; on = not on
                if len(seg_out) >= 2: draw_polyline(d, seg_out, width, fill)
                seg_out = []
    if len(seg_out) >= 2: draw_polyline(d, seg_out, width, fill)

def contour_segments(h, water, levels):
    """Marching squares on a coarse grid; returns list of (level, [p0,p1], coord)."""
    step = 8
    hg = h[::step, ::step].astype(np.float64)
    wg = water[::step, ::step]
    gh, gw = hg.shape
    xs = np.linspace(0, MAP_W, gw); ys = np.linspace(0, MAP_H, gh)
    a = hg[:-1, :-1]; b = hg[:-1, 1:]; c = hg[1:, :-1]; d = hg[1:, 1:]
    mn = np.minimum(np.minimum(a, b), np.minimum(c, d))
    mx = np.maximum(np.maximum(a, b), np.maximum(c, d))
    wcell = wg[:-1, :-1] | wg[:-1, 1:] | wg[1:, :-1] | wg[1:, 1:]
    out = []
    for lvl in levels:
        act = (mn <= lvl) & (mx > lvl) & (~wcell)
        for iy, ix in np.argwhere(act):
            va, vb, vc, vd = a[iy, ix], b[iy, ix], c[iy, ix], d[iy, ix]
            x0, x1, y0, y1 = xs[ix], xs[ix + 1], ys[iy], ys[iy + 1]
            P = []
            def lerp_edge(v0, v1, p0, p1):
                t = (lvl - v0) / (v1 - v0) if abs(v1 - v0) > 1e-9 else 0.5
                return (p0[0] + (p1[0] - p0[0]) * t, p0[1] + (p1[1] - p0[1]) * t)
            if (va <= lvl) != (vb <= lvl): P.append(lerp_edge(va, vb, (x0, y0), (x1, y0)))
            if (vb <= lvl) != (vd <= lvl): P.append(lerp_edge(vb, vd, (x1, y0), (x1, y1)))
            if (vd <= lvl) != (vc <= lvl): P.append(lerp_edge(vd, vc, (x1, y1), (x0, y1)))
            if (vc <= lvl) != (va <= lvl): P.append(lerp_edge(vc, va, (x0, y1), (x0, y0)))
            if len(P) >= 2:
                out.append((lvl, P[0], P[1]))
                if len(P) == 4:
                    out.append((lvl, P[2], P[3]))
    return out

def make_overlay(h, m, roads, water_mask):
    """Create RGBA overlay in panel coordinates with contours, braided channels, roads, grid, A-A' line."""
    ov = Image.new('RGBA', (MAP_W, MAP_H), (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)
    # subtle 1 km grid (actual map block 16 x 10 km; design units * 1.25)
    for gx in range(1, 16):
        x = gx / 16.0 * MAP_W
        d.line((x, 0, x, MAP_H), fill=(255, 255, 255, 22), width=1)
    for gy in range(1, 10):
        y = (10 - gy) / 10.0 * MAP_H
        d.line((0, y, MAP_W, y), fill=(255, 255, 255, 22), width=1)
    # contours
    segs = contour_segments(h, water_mask, list(range(100, 2301, 100)))
    for lvl, p0, p1 in segs:
        major = (lvl % 500 == 0)
        col = (32, 42, 34, 110) if major else (40, 48, 40, 52)
        d.line((p0[0], p0[1], p1[0], p1[1]), fill=col, width=2 if major else 1)
    # braided river threads (river_glacier + river_waka) using control points
    def thread(base_pts, offset_amp, phase, color=(114, 190, 201, 210), width=3):
        pts = smooth_polyline(base_pts, 5)
        # resample dense
        dense = resample_polyline(pts, 0.12)
        out = []
        n = len(dense)
        for i, (x, y) in enumerate(dense):
            j0 = max(0, i - 1); j1 = min(n - 1, i + 1)
            dx = dense[j1][0] - dense[j0][0]; dy = dense[j1][1] - dense[j0][1]
            L = math.hypot(dx, dy) + 1e-9
            nx, ny = -dy / L, dx / L
            s = i / max(1, n - 1)
            off = offset_amp * math.sin(s * 25.0 + phase) * (0.35 + 0.65 * math.sin(s * math.pi))
            px_ = x + nx * off; py_ = y + ny * off
            out.append((px_ / 12.8 * MAP_W, (1 - py_ / 8.0) * MAP_H))
        draw_polyline(d, out, width, color)
    thread([(5.2, 6.70), (6.0, 6.55), (6.8, 6.45), (7.6, 6.42), (8.4, 6.38), (9.1, 6.24), (9.75, 5.75), (10.15, 5.1), (10.4, 4.4), (10.8, 3.6), (11.25, 2.75), (11.85, 1.9)], 0.028, 0.4)
    thread([(5.4, 6.68), (6.1, 6.48), (6.9, 6.42), (7.7, 6.44), (8.5, 6.30), (9.0, 6.12), (9.55, 5.68), (9.95, 5.08), (10.2, 4.45), (10.55, 3.75), (11.0, 2.95), (11.55, 2.15)], 0.032, 2.1)
    thread([(7.25, 2.22), (7.7, 2.08), (8.05, 1.86), (8.32, 1.45), (8.5, 1.02), (8.72, 0.6)], 0.022, 1.0, width=2)
    # roads
    for road in roads:
        pts = [(x / 12.8 * MAP_W, (1 - y / 8.0) * MAP_H) for x, y in resample_polyline(road['pts'], 0.06)]
        kind = road['kind']
        if kind == 'highway':
            draw_polyline(d, pts, 9, (49, 37, 26, 230))
            draw_polyline(d, pts, 5.5, (204, 86, 45, 255))
            draw_dashed(d, pts, 9, 7, 1.3, (255, 236, 205, 220))
        elif kind == 'sealed':
            draw_polyline(d, pts, 7, (55, 42, 30, 225))
            draw_polyline(d, pts, 4.0, (230, 173, 102, 255))
        elif kind == 'gravel':
            draw_polyline(d, pts, 5.6, (60, 48, 33, 210))
            draw_dashed(d, pts, 8, 4, 3.0, (225, 202, 150, 255))
        elif kind == '4wd':
            draw_dashed(d, pts, 5, 5, 3.2, (243, 219, 158, 245))
        elif kind == 'trail':
            draw_dashed(d, pts, 3, 5, 2.2, (244, 236, 213, 230))
    # A-A' profile line at y = 4.60 km from x .35 to 12.45
    ya = (1 - 4.60 / 8.0) * MAP_H
    xa0 = 0.35 / 12.8 * MAP_W; xa1 = 12.45 / 12.8 * MAP_W
    draw_dashed(d, [(xa0, ya), (xa1, ya)], 10, 8, 3.0, (255, 247, 226, 225))
    for xx, lab in [(xa0, 'A'), (xa1, "A'")]:
        d.ellipse((xx - 15, ya - 15, xx + 15, ya + 15), fill=(20, 32, 28, 235), outline=(255, 246, 225, 255), width=2)
        d.text((xx, ya - 1), lab, font=F('din', 18), fill=(255, 246, 225, 255), anchor='mm')
    return ov
