#!/usr/bin/env python3
"""Hand-painted alpha foliage atlases for Lakeside's 3D procedural vegetation.
- fir_sprig_atlas.png   : 2x2 cold-climate fir needle sprays (for 3D conifer branches)
- garden_foliage_atlas.png : 2x4 planter/shurb sprigs: leaves, grass, ivy, flowers
RGB channels are dilated into transparent pixels to avoid dark mip/alpha fringes.
"""
import os, math, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import distance_transform_edt

OUT = 'assets/textures/vegetation'
PREV = 'docs/previews/environment/vegetation'
os.makedirs(OUT, exist_ok=True); os.makedirs(PREV, exist_ok=True)

def hexrgb(h):
    return tuple(int(h[i:i+2], 16) for i in (0, 2, 4))

def mixc(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))

def bleed_rgb(img):
    a = np.asarray(img.convert('RGBA')).astype(np.float32)
    alpha = a[..., 3] / 255.0
    rgb = a[..., :3]
    # fill transparent RGB from nearest opaque pixel
    mask = alpha < 0.02
    if mask.any() and (~mask).any():
        idx = distance_transform_edt(mask, return_distances=False, return_indices=True)
        rgb = rgb[idx[0], idx[1]]
    out = np.dstack([rgb, a[..., 3]]).clip(0, 255).astype(np.uint8)
    return Image.fromarray(out, 'RGBA')

def paint_leaf(dr, x0, y0, x1, y1, w, base, light, dark, rng):
    # tapered painted leaf/petal stroke: several overlapping quads with rim shade
    dx, dy = x1 - x0, y1 - y0
    L = max(math.hypot(dx, dy), 1e-3)
    nx, ny = -dy / L, dx / L
    # shadow underside
    dr.line((x0 + nx * w * 0.18, y0 + ny * w * 0.18, x1 + nx * w * 0.18, y1 + ny * w * 0.18), fill=(*dark, 255), width=max(1, int(w * 0.62)))
    dr.line((x0, y0, x1, y1), fill=(*base, 255), width=max(1, int(w * 0.58)))
    # lit side
    dr.line((x0 - nx * w * 0.15, y0 - ny * w * 0.15, x1 - nx * w * 0.15, y1 - ny * w * 0.15), fill=(*light, 255), width=max(1, int(w * 0.24)))
    # tip dot
    r = max(1, int(w * 0.22))
    dr.ellipse((x1 - r, y1 - r, x1 + r, y1 + r), fill=(*base, 255))

def paint_oval_leaf(dr, cx, cy, ang, ln, wd, base, light, dark):
    ca, sa = math.cos(ang), math.sin(ang)
    def pt(u, v):
        return (cx + ca * u - sa * v, cy + sa * u + ca * v)
    # leaf outline pointed at both ends
    pts = []
    for i in range(15):
        t = i / 14.0
        u = (t - 0.5) * ln
        v = math.sin(t * math.pi) * wd * 0.5
        pts.append(pt(u, v))
    for i in range(14, -1, -1):
        t = i / 14.0
        u = (t - 0.5) * ln
        v = -math.sin(t * math.pi) * wd * 0.5
        pts.append(pt(u, v))
    dr.polygon(pts, fill=(*base, 255))
    # lit half
    pts2 = []
    for i in range(15):
        t = i / 14.0
        u = (t - 0.5) * ln
        v = math.sin(t * math.pi) * wd * 0.22
        pts2.append(pt(u, v))
    for i in range(14, -1, -1):
        t = i / 14.0
        u = (t - 0.5) * ln
        v = -math.sin(t * math.pi) * wd * 0.48
        pts2.append(pt(u, v))
    dr.polygon(pts2, fill=(*light, 255))
    # midrib
    dr.line((*pt(-ln * 0.42, 0), *pt(ln * 0.44, 0)), fill=(*dark, 255), width=max(1, int(wd * 0.07)))

def paint_flower(dr, cx, cy, r, petal, center, rng, petals=5):
    for i in range(petals):
        a = i * math.tau / petals + rng.uniform(-0.12, 0.12)
        px = cx + math.cos(a) * r * 0.55; py = cy + math.sin(a) * r * 0.55
        # petal oval
        pr = r * 0.52
        light = mixc(petal, (255, 248, 232), 0.35)
        dark = mixc(petal, (90, 50, 45), 0.35)
        dr.ellipse((px - pr * 0.78, py - pr * 0.66, px + pr * 0.78, py + pr * 0.66), fill=(*dark, 255))
        dr.ellipse((px - pr * 0.72, py - pr * 0.60, px + pr * 0.72, py + pr * 0.60), fill=(*petal, 255))
        dr.ellipse((px - pr * 0.50, py - pr * 0.54, px + pr * 0.48, py + pr * 0.44), fill=(*light, 255))
    dr.ellipse((cx - r * 0.24, cy - r * 0.24, cx + r * 0.24, cy + r * 0.24), fill=(*hexrgb(center), 255))

def finalize_cell(dr_img, size):
    # slight painterly softness then crisp alpha threshold-ish AA
    img = dr_img.resize((size, size), Image.LANCZOS)
    img = img.filter(ImageFilter.GaussianBlur(0.25))
    return img

# ---------------- FIR SPRIG ATLAS (2x2) ----------------
def make_fir_cell(seed, variant):
    S = 512  # supersample cell
    img = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    dr = ImageDraw.Draw(img, 'RGBA')
    rng = random.Random(seed)
    stem_col = hexrgb('43392d'); stem_light = hexrgb('6e5a42')
    palettes = [
        ('27483c', '456a54', '6f9275', 'a6c3a5'),   # deep cold fir
        ('2b4d43', '4d7561', '7b9f89', 'b3cdb0'),   # bluer fir
        ('234238', '3f614e', '648a6c', '9ab896'),   # dark spruce
        ('2d5040', '547a5d', '86a677', 'c3d6a8'),   # lighter new tips
    ]
    dk, md, lt, hi = [hexrgb(c) for c in palettes[variant % 4]]
    # main stem from bottom centre slightly curved to top
    def stem_pt(t):
        x = S * 0.5 + math.sin(t * math.pi * (1.2 if variant % 2 == 0 else -1.0) + variant) * S * 0.035
        y = S * 0.965 - t * S * 0.90
        return x, y
    # draw sub twigs + needles first, then main stem/needles
    def spray_branch(root_t, length_frac, side, angle_spread, width_scale, n_needles, base_col, tip_col, light_col):
        x0, y0 = stem_pt(root_t)
        ang = -math.pi * 0.5 + side * angle_spread
        L = S * length_frac
        x1 = x0 + math.cos(ang) * L; y1 = y0 + math.sin(ang) * L
        # twig
        dr.line((x0, y0, x1, y1), fill=(*stem_col, 255), width=max(2, int(4 * width_scale)))
        # needles along twig
        for i in range(n_needles):
            t = 0.12 + 0.88 * (i + rng.random() * 0.5) / n_needles
            bx = x0 + (x1 - x0) * t; by = y0 + (y1 - y0) * t
            # needle length tapers toward tip
            nl = S * (0.095 + 0.045 * (1 - t)) * width_scale * (0.75 + 0.5 * rng.random())
            for sgn in (-1, 1):
                na = ang + sgn * rng.uniform(0.62, 1.02) * (1.0 - 0.18 * t)
                ex = bx + math.cos(na) * nl * (0.8 + 0.4 * rng.random())
                ey = by + math.sin(na) * nl * (0.8 + 0.4 * rng.random())
                c_base = mixc(base_col, tip_col, min(1.0, t * 1.1))
                paint_leaf(dr, bx, by, ex, ey, max(4.0, S * 0.012 * width_scale), c_base, light_col, dk, rng)
        # terminal tuft
        for k in range(5):
            na = ang + rng.uniform(-0.55, 0.55)
            nl = S * 0.085 * width_scale * rng.uniform(0.8, 1.2)
            paint_leaf(dr, x1, y1, x1 + math.cos(na) * nl, y1 + math.sin(na) * nl, max(4.0, S * 0.010 * width_scale), tip_col, light_col, md, rng)
    # side sub-branches (slightly lower than main)
    sub_specs = [
        (0.22, 0.34, -1, 0.85, 0.88, 22),
        (0.34, 0.36,  1, 0.90, 0.90, 24),
        (0.50, 0.33, -1, 0.82, 0.86, 20),
        (0.62, 0.32,  1, 0.85, 0.82, 22),
        (0.74, 0.25, -1, 0.78, 0.76, 16),
        (0.80, 0.23,  1, 0.82, 0.76, 16),
    ]
    if variant == 2:  # narrower, denser
        sub_specs = [(0.18, 0.28, -1, 0.62, 0.80, 26), (0.28, 0.30, 1, 0.66, 0.84, 28),
                     (0.42, 0.28, -1, 0.60, 0.82, 24), (0.54, 0.28, 1, 0.64, 0.80, 24),
                     (0.66, 0.23, -1, 0.60, 0.76, 20), (0.76, 0.22, 1, 0.62, 0.72, 18),
                     (0.86, 0.17, -1, 0.55, 0.66, 14)]
    elif variant == 1:  # drooping asymmetric
        sub_specs = [(0.18, 0.30, 1, 0.70, 0.82, 18), (0.30, 0.38, -1, 1.02, 0.96, 26),
                     (0.46, 0.30, 1, 0.82, 0.84, 20), (0.58, 0.34, -1, 0.95, 0.88, 22),
                     (0.72, 0.26, 1, 0.78, 0.76, 16), (0.82, 0.22, -1, 0.82, 0.70, 14)]
    for root_t, lf, side, spread, ws, nn in sub_specs:
        spray_branch(root_t, lf, side, spread, ws, nn, md, lt, hi)
    # main stem dense needles
    for i in range(78):
        t = 0.04 + 0.94 * (i + rng.random() * 0.6) / 78
        bx, by = stem_pt(t)
        nl = S * (0.10 + 0.055 * (1 - t)) * (0.72 + 0.5 * rng.random())
        for sgn in (-1, 1):
            na = -math.pi * 0.5 + sgn * rng.uniform(0.65, 1.06) * (1.0 - 0.25 * t)
            ex = bx + math.cos(na) * nl * (0.85 + 0.3 * rng.random())
            ey = by + math.sin(na) * nl * (0.85 + 0.3 * rng.random())
            c_base = mixc(dk, md, 0.35 + 0.45 * t)
            c_tip = mixc(md, lt, 0.55 + 0.35 * t)
            paint_leaf(dr, bx, by, ex, ey, max(4.0, S * 0.0105), c_base, hi, dk, rng)
    # main stem draw on top
    pts = [stem_pt(t) for t in np.linspace(0.0, 1.0, 24)]
    for width, col in [(7, stem_col), (3, stem_light)]:
        dr.line(pts, fill=(*col, 255), width=width, joint='curve')
    # tip buds
    tx, ty = stem_pt(1.0)
    dr.ellipse((tx - 6, ty - 10, tx + 6, ty + 8), fill=(*lt, 255))
    return finalize_cell(img, 256)

fir = Image.new('RGBA', (512, 512), (0, 0, 0, 0))
for i in range(4):
    cell = make_fir_cell(100 + i * 7, i)
    fir.paste(cell, ((i % 2) * 256, (i // 2) * 256))
fir = bleed_rgb(fir)
fir.save(os.path.join(OUT, 'fir_sprig_atlas.png'))
print('fir_sprig_atlas saved')

# ---------------- GARDEN FOLIAGE ATLAS (2x4) ----------------
GW, GH = 512, 1024
garden = Image.new('RGBA', (GW, GH), (0, 0, 0, 0))
CELL = 256

def cell_canvas():
    img = Image.new('RGBA', (512, 512), (0, 0, 0, 0))
    dr = ImageDraw.Draw(img, 'RGBA')
    return img, dr

def garden_cell(seed, kind):
    img, dr = cell_canvas()
    rng = random.Random(seed)
    S = 512
    g_dk, g_md, g_lt, g_hi = [hexrgb(c) for c in ('355a3c', '4f7a48', '72995a', 'a3be78')]
    stem = hexrgb('4c5a35'); stem_l = hexrgb('7a8452')
    if kind == 'leaf':
        # rounded-leaf shrub sprig fanning upward from bottom centre
        base = (S * 0.5, S * 0.95)
        for br in range(5):
            ang = -math.pi * 0.5 + (br - 2) * 0.28 + rng.uniform(-0.08, 0.08)
            L = S * rng.uniform(0.58, 0.82) * (1.0 - abs(br - 2) * 0.10)
            x1 = base[0] + math.cos(ang) * L; y1 = base[1] + math.sin(ang) * L
            dr.line((base[0], base[1], x1, y1), fill=(*stem, 255), width=5)
            # leaves alternating along the branch
            for k in range(8):
                t = 0.16 + 0.84 * k / 7.0
                bx = base[0] + (x1 - base[0]) * t; by = base[1] + (y1 - base[1]) * t
                side = 1 if k % 2 == 0 else -1
                la = ang + side * rng.uniform(0.72, 1.08)
                ll = S * (0.16 - 0.06 * t) * rng.uniform(0.85, 1.2)
                lw = ll * 0.62
                cx = bx + math.cos(la) * ll * 0.52; cy = by + math.sin(la) * ll * 0.52
                c_base = mixc(g_dk, g_md, 0.25 + 0.5 * t)
                c_light = mixc(g_md, g_hi, 0.35 + 0.4 * t)
                paint_oval_leaf(dr, cx, cy, la, ll, lw, c_base, c_light, g_dk)
            # terminal leaf cluster
            for k in range(3):
                a = ang + (k - 1) * 0.55
                ll = S * 0.16
                cx = x1 + math.cos(a) * ll * 0.45; cy = y1 + math.sin(a) * ll * 0.45
                paint_oval_leaf(dr, cx, cy, a, ll, ll * 0.6, g_md, g_hi, g_dk)
    elif kind == 'grass':
        # arching fountain-grass blades
        base_x = S * 0.5
        for i in range(34):
            x0 = base_x + rng.uniform(-0.14, 0.14) * S
            y0 = S * 0.97
            ang = -math.pi * 0.5 + rng.uniform(-0.55, 0.55)
            L = S * rng.uniform(0.55, 0.92)
            bend = rng.uniform(-0.5, 0.5)
            pts = []
            for j in range(9):
                t = j / 8.0
                aa = ang + bend * t * t * 0.9
                px = x0 + math.cos(aa) * L * t + math.sin(aa) * L * 0.12 * t * bend
                py = y0 + math.sin(aa) * L * t * (1.0 - 0.12 * t)
                pts.append((px, py))
            col_b = mixc(g_dk, g_md, rng.random() * 0.8)
            col_t = mixc(g_md, g_hi, 0.35 + 0.65 * rng.random())
            w = rng.uniform(5.5, 10.5)
            # tapered blade: draw as polygon
            left = []; right = []
            for j, p in enumerate(pts):
                t = j / 8.0
                ww = w * (1.0 - t * 0.86)
                left.append((p[0] - ww * 0.5, p[1])); right.append((p[0] + ww * 0.5, p[1]))
            dr.polygon(left + right[::-1], fill=(*col_b, 255))
            # light edge
            dr.line(pts, fill=(*col_t, 255), width=2)
    elif kind == 'ivy':
        # trailing/vining sprig anchored top centre, hanging down
        base = (S * 0.5, S * 0.05)
        for br in range(3):
            ang = math.pi * 0.5 + (br - 1) * 0.35 + rng.uniform(-0.1, 0.1)
            L = S * rng.uniform(0.62, 0.86)
            pts = []
            for j in range(12):
                t = j / 11.0
                x = base[0] + math.cos(ang) * L * t + math.sin(t * 5.0 + br) * S * 0.04
                y = base[1] + math.sin(ang) * L * t
                pts.append((x, y))
            dr.line(pts, fill=(*stem, 255), width=4, joint='curve')
            for k in range(8):
                t = 0.12 + 0.88 * k / 7.0
                px = base[0] + math.cos(ang) * L * t + math.sin(t * 5.0 + br) * S * 0.04
                py = base[1] + math.sin(ang) * L * t
                side = 1 if k % 2 == 0 else -1
                la = ang + side * rng.uniform(0.8, 1.25)
                ll = S * 0.13 * rng.uniform(0.8, 1.15)
                cx = px + math.cos(la) * ll * 0.5; cy = py + math.sin(la) * ll * 0.5
                paint_oval_leaf(dr, cx, cy, la, ll, ll * 0.72, mixc(g_dk, g_md, 0.4), mixc(g_md, g_hi, 0.3), g_dk)
    elif kind == 'fern':
        base = (S * 0.5, S * 0.96)
        for br in range(4):
            ang = -math.pi * 0.5 + (br - 1.5) * 0.36 + rng.uniform(-0.06, 0.06)
            L = S * rng.uniform(0.62, 0.85)
            x1 = base[0] + math.cos(ang) * L; y1 = base[1] + math.sin(ang) * L
            dr.line((base[0], base[1], x1, y1), fill=(*stem, 255), width=4)
            for k in range(14):
                t = 0.10 + 0.88 * k / 13.0
                bx = base[0] + (x1 - base[0]) * t; by = base[1] + (y1 - base[1]) * t
                for sgn in (-1, 1):
                    la = ang + sgn * rng.uniform(0.85, 1.15)
                    ll = S * 0.14 * (1.0 - 0.55 * t) * rng.uniform(0.85, 1.15)
                    cx = bx + math.cos(la) * ll * 0.5; cy = by + math.sin(la) * ll * 0.5
                    paint_oval_leaf(dr, cx, cy, la, ll, ll * 0.42, mixc(g_dk, g_md, 0.5), mixc(g_md, g_hi, 0.45), g_dk)
    else:
        # flower sprigs: leaf fan + blossoms
        colors = {
            'cream': ('fff0d0', 'f2c66d'),
            'coral': ('f07a5e', 'ffd07a'),
            'lavender': ('a38bd8', 'ffe4a8'),
            'gold': ('f4c04f', 'b9662e'),
        }
        petal, center = colors[kind]
        petal_rgb = hexrgb(petal); center_rgb = hexrgb(center)
        base = (S * 0.5, S * 0.96)
        # green base leaves
        for br in range(4):
            ang = -math.pi * 0.5 + (br - 1.5) * 0.34 + rng.uniform(-0.08, 0.08)
            L = S * rng.uniform(0.45, 0.66)
            x1 = base[0] + math.cos(ang) * L; y1 = base[1] + math.sin(ang) * L
            dr.line((base[0], base[1], x1, y1), fill=(*stem, 255), width=4)
            for k in range(5):
                t = 0.2 + 0.75 * k / 4.0
                bx = base[0] + (x1 - base[0]) * t; by = base[1] + (y1 - base[1]) * t
                la = ang + (1 if k % 2 == 0 else -1) * rng.uniform(0.7, 1.05)
                ll = S * 0.14 * rng.uniform(0.8, 1.15)
                paint_oval_leaf(dr, bx + math.cos(la) * ll * 0.5, by + math.sin(la) * ll * 0.5, la, ll, ll * 0.58,
                                mixc(g_dk, g_md, 0.4), mixc(g_md, g_hi, 0.35), g_dk)
        # flower stems + blossoms
        n_fl = 7
        for i in range(n_fl):
            t = i / float(n_fl - 1)
            ang = -math.pi * 0.5 + (t - 0.5) * 1.05 + rng.uniform(-0.1, 0.1)
            L = S * rng.uniform(0.48, 0.78)
            x1 = base[0] + math.cos(ang) * L; y1 = base[1] + math.sin(ang) * L
            dr.line((base[0] + (i - 3) * 5, base[1], x1, y1), fill=(*stem, 255), width=3)
            paint_flower(dr, x1, y1, S * rng.uniform(0.052, 0.075), petal_rgb, center, rng, petals=5 if kind != 'lavender' else 4)
            if kind == 'lavender':
                for k in range(3):
                    paint_flower(dr, x1 + rng.uniform(-12, 12), y1 + 18 + k * 16, S * 0.040, petal_rgb, center, rng, petals=4)
    return finalize_cell(img, CELL)

specs = [('leaf', 1), ('grass', 2), ('ivy', 3), ('cream', 4),
         ('coral', 5), ('lavender', 6), ('gold', 7), ('fern', 8)]
for idx, (kind, seed) in enumerate(specs):
    img, dr = cell_canvas()
    cell = garden_cell(seed, kind)
    col = idx % 2; row = idx // 2
    garden.paste(cell, (col * CELL, row * CELL))
garden = bleed_rgb(garden)
garden.save(os.path.join(OUT, 'garden_foliage_atlas.png'))
print('garden_foliage_atlas saved')

# preview sheet on neutral + dark backgrounds
def preview(img, path, bg=(205/255, 199/255, 184/255, 1.0)):
    bgim = Image.new('RGBA', img.size, tuple(int(c * 255) for c in bg[:3]) + (255,))
    bgim.alpha_composite(img)
    bgim.convert('RGB').save(path)

# single combined preview
pw = 512 * 2 + 60
ph = max(512, 1024) + 60
pv = Image.new('RGB', (pw, ph), (201, 194, 180))
f = Image.open(os.path.join(OUT, 'fir_sprig_atlas.png'))
g = Image.open(os.path.join(OUT, 'garden_foliage_atlas.png'))
tile = Image.new('RGBA', (512, 512), (201, 194, 180, 255)); tile.alpha_composite(f)
pv.paste(tile.convert('RGB'), (20, 30))
tile2 = Image.new('RGBA', (512, 1024), (201, 194, 180, 255)); tile2.alpha_composite(g)
pv.paste(tile2.convert('RGB'), (552, 30))
pv.save(os.path.join(PREV, 'foliage_atlases_preview.png'))
print('previews saved')
