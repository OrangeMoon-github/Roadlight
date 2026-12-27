#!/usr/bin/env python3
"""Design-map generator for Roadlight's first open-world region:
Aotearoa / Southern Lakes & Fiords (inspired by New Zealand's South Island).
Outputs an annotated hypsometric/hillshade map, a raw grayscale heightmap,
and a JSON metadata sheet used for design discussion / future implementation.
"""
import json, math, os
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

OUT_DIR = os.path.dirname(os.path.abspath(__file__))
W, H = 1600, 1000          # terrain grid (16:10)
MAP_W, MAP_H = 1760, 1100  # final map panel
SHEET_W, SHEET_H = 2800, 1700
KM_X, KM_Y = 12.8, 8.0
MAX_H = 2300.0

# ---------- noise / geometry helpers ----------
def pnoise(X, Y, seed, scale):
    """Smooth gradient (Perlin) noise normalized to 0..1 with quintic fade."""
    rng = np.random.default_rng(seed)
    N = 64
    ang = rng.random((N, N)) * 2.0 * math.pi
    gx = X / scale; gy = Y / scale
    ix = np.floor(gx).astype(np.int32); iy = np.floor(gy).astype(np.int32)
    fx = gx - ix; fy = gy - iy
    ux = fx * fx * fx * (fx * (fx * 6 - 15) + 10)
    uy = fy * fy * fy * (fy * (fy * 6 - 15) + 10)
    def g(ixx, iyy, dx, dy):
        a = ang[iyy % N, ixx % N]
        return np.cos(a) * dx + np.sin(a) * dy
    n00 = g(ix, iy, fx, fy); n10 = g(ix + 1, iy, fx - 1, fy)
    n01 = g(ix, iy + 1, fx, fy - 1); n11 = g(ix + 1, iy + 1, fx - 1, fy - 1)
    nx0 = n00 * (1 - ux) + n10 * ux
    nx1 = n01 * (1 - ux) + n11 * ux
    return np.clip((nx0 * (1 - uy) + nx1 * uy) * 0.85 + 0.5, 0.0, 1.0)

def fbm(X, Y, seed, scale, octaves=5, ridged=False):
    total = np.zeros_like(X); amp = 1.0; norm = 0.0
    for i in range(octaves):
        v = pnoise(X, Y, seed + i * 37, scale / (2 ** i))
        if ridged:
            v = 1.0 - np.abs(v * 2.0 - 1.0)
        total += amp * v; norm += amp; amp *= 0.5
    return total / norm

def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)

def poly_dist(X, Y, pts, attrs=None):
    """Distance to polyline; optional per-point attribute interpolated along
    nearest segment. Returns (dist, attr_or_zero)."""
    best = np.full(X.shape, 1e9, dtype=np.float64)
    attr = np.zeros(X.shape, dtype=np.float64)
    attrs_arr = None if attrs is None else np.asarray(attrs, dtype=np.float64)
    for i in range(len(pts) - 1):
        ax, ay = pts[i]; bx, by = pts[i + 1]
        vx = bx - ax; vy = by - ay
        L2 = vx * vx + vy * vy
        if L2 < 1e-12: continue
        t = np.clip(((X - ax) * vx + (Y - ay) * vy) / L2, 0.0, 1.0)
        px = ax + t * vx; py = ay + t * vy
        d = np.hypot(X - px, Y - py)
        closer = d < best
        if attrs_arr is not None:
            val = attrs_arr[i] * (1 - t) + attrs_arr[i + 1] * t
            attr = np.where(closer, val, attr)
        best = np.where(closer, d, best)
    return best, attr

def smooth_polyline(points, samples=12):
    """Open Catmull-Rom resampling; keeps endpoints."""
    pts = [np.array(p, dtype=float) for p in points]
    out = []
    n = len(pts)
    for i in range(n - 1):
        p0 = pts[max(i - 1, 0)]; p1 = pts[i]; p2 = pts[i + 1]; p3 = pts[min(i + 2, n - 1)]
        for j in range(samples):
            t = j / samples; t2 = t * t; t3 = t2 * t
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3))
    out.append(pts[-1])
    return [tuple(q) for q in out]

def resample_polyline(points, step=0.08):
    """Dense evenly spaced samples with normalized arc parameter attrs later."""
    pts = smooth_polyline(points, 14)
    out = [pts[0]]
    for p in pts[1:]:
        a = out[-1]; d = math.hypot(p[0] - a[0], p[1] - a[1])
        if d < 1e-6: continue
        n = max(1, int(round(d / step)))
        for k in range(1, n + 1):
            t = k / n
            out.append((a[0] + (p[0] - a[0]) * t, a[1] + (p[1] - a[1]) * t))
    return out

# ---------- geography layout (km, x west->east, y south->north) ----------
WAKA_PTS = [(5.82, 5.66), (6.02, 5.12), (6.48, 4.72), (6.72, 4.22),
            (6.42, 3.80), (6.14, 3.38), (6.42, 2.96), (6.92, 2.56), (7.18, 2.30)]
WAKA_W = [.20, .23, .28, .30, .27, .24, .20, .16, .12]
WAKA_LEVEL = 300.0
GLACIER_PTS = [(3.48, 5.98), (3.82, 6.32), (4.32, 6.66), (4.76, 6.98)]
GLACIER_W = [.28, .34, .33, .23]
GLACIER_LEVEL = 345.0
FIORD_PTS = [(0.98, 2.02), (1.20, 2.16), (1.48, 2.42), (1.92, 2.78), (2.16, 3.06), (2.40, 3.30)]
FIORD_W = [.20, .19, .16, .13, .10, .075]
FIORD_BRANCH = [(1.48, 2.42), (1.58, 2.78), (1.74, 3.06)]
MIST_LEVEL = 410.0
RIVER_GLACIER_PTS = [(4.84, 6.78), (5.30, 6.72), (5.72, 6.56), (6.14, 6.68), (6.56, 6.54),
                     (6.96, 6.36), (7.36, 6.48), (7.76, 6.34), (8.16, 6.46), (8.56, 6.30),
                     (8.96, 6.28), (9.26, 6.08), (9.44, 5.74), (9.74, 5.44), (9.93, 5.04),
                     (10.28, 4.74), (10.34, 4.30), (10.70, 3.94), (10.80, 3.50), (11.14, 3.10),
                     (11.24, 2.66), (11.60, 2.28), (11.86, 1.88)]
RIVER_GLACIER_LEVELS = [343, 339, 331, 322, 311, 300, 288, 276, 263, 250,
                        236, 220, 201, 180, 158, 138, 118, 96, 76, 57, 40, 20, 0]
RIVER_WAKA_PTS = [(7.18, 2.30), (7.62, 2.16), (7.98, 2.00), (8.22, 1.74), (8.40, 1.42),
                  (8.62, 1.10), (8.66, 0.78), (8.88, 0.48), (8.94, 0.22)]
RIVER_WAKA_LEVELS = [300, 297, 291, 279, 258, 226, 178, 96, 12, 0]
STREAMS = [
    ([(3.38, 4.58), (3.62, 4.24), (3.56, 3.86), (3.26, 3.42), (2.82, 3.02)], 0.045),
    ([(4.22, 5.20), (4.38, 4.80), (4.52, 4.36), (4.26, 3.86), (3.96, 3.34)], 0.045),
    ([(10.72, 6.72), (10.24, 6.28), (9.82, 5.86)], 0.04),
]

def build_terrain():
    x = (np.arange(W) + 0.5) / W * KM_X
    y = (1.0 - (np.arange(H) + 0.5) / H) * KM_Y
    X, Y = np.meshgrid(x, y)
    # coastlines
    south_coast = 0.30 + 0.20 * np.sin(X * 0.62 + 0.8) + 0.09 * np.sin(X * 1.7 + 2.0) + 0.045 * np.sin(X * 3.1)
    west_coast = 0.42 + 0.15 * np.sin(Y * 1.3 + 0.4) + 0.07 * np.sin(Y * 2.7 + 1.0)
    land = (Y > south_coast) & (X > west_coast)
    # base land
    base = 95.0 + 230.0 * fbm(X, Y, 101, 3.4, 5) + 75.0 * fbm(X, Y, 202, 1.15, 4)
    # rolling south pasture
    south_fade = smoothstep(south_coast, south_coast + 0.55, Y)
    south_zone = (1.0 - smoothstep(1.8, 2.8, Y)) * (1.0 - smoothstep(0.8, 1.6, np.abs(X - 8.8)))
    base = base * (0.28 + 0.72 * south_fade) + south_zone * 35.0 * (fbm(X, Y, 310, 0.9, 3) - 0.35)
    # east tussock basin: dry rolling schist hills
    east = smoothstep(7.0, 8.4, X) * smoothstep(2.0, 3.0, Y)
    base += east * (95.0 + 150.0 * fbm(X, Y, 404, 1.5, 4) + 70.0 * np.sin(X * 1.6 + Y * 0.9) * fbm(X, Y, 405, 1.1, 3))
    # west wet foothills are higher
    west = (1.0 - smoothstep(2.8, 4.2, X)) * 220.0 * (0.5 + fbm(X, Y, 505, 1.6, 4))
    base += west
    # --- alpine ranges ---
    h = base.copy()
    def ridge(pts, width, height, seed, power=1.2, jag=0.42):
        d, _ = poly_dist(X, Y, pts)
        prof = np.clip(1.0 - d / width, 0.0, 1.0) ** power
        j = (1.0 - jag) + jag * (0.35 + 1.25 * fbm(X, Y, seed, 0.95, 4, ridged=True))
        return prof * height * j
    # Southern Alps spine along NW/W
    h += ridge([(2.12, 8.0), (2.52, 7.42), (2.24, 6.82), (2.62, 6.12), (2.34, 5.42),
                (2.68, 4.72), (2.34, 4.02), (2.04, 3.32), (1.78, 2.62)], 1.30, 1010.0, 601, 1.15, 0.5)
    # Snowcrest massif (Aoraki-inspired)
    def gauss_peak(cx, cy, sx, sy, amp):
        return amp * np.exp(-(((X - cx) / sx) ** 2 + ((Y - cy) / sy) ** 2) * 1.35)
    h += gauss_peak(5.18, 7.34, 1.02, 0.76, 1980.0) * (0.82 + 0.32 * fbm(X, Y, 610, 0.85, 4)) + 130.0 * gauss_peak(5.18, 7.34, 0.65, 0.48, 1.0) * (fbm(X, Y, 611, 0.42, 3, ridged=True) - 0.35)
    h += gauss_peak(4.48, 7.56, 0.55, 0.45, 760.0)
    h += gauss_peak(6.04, 7.62, 0.55, 0.40, 520.0)
    # jagged western summits along the Southern Alps spine
    for px_, py_, sx_, sy_, amp_ in [(2.55, 7.18, .40, .42, 520.0), (2.35, 6.42, .38, .40, 470.0),
                                     (2.62, 5.72, .36, .42, 430.0), (2.42, 4.86, .34, .38, 380.0),
                                     (2.28, 4.08, .32, .36, 330.0)]:
        h += gauss_peak(px_, py_, sx_, sy_, amp_) * (0.82 + 0.32 * fbm(X, Y, 615 + int(px_ * 10), 0.62, 4)) + 55.0 * gauss_peak(px_, py_, sx_ * .7, sy_ * .7, 1.0) * (fbm(X, Y, 616 + int(px_ * 10), 0.38, 3, ridged=True) - 0.35)
    # central-west rainforest range between fiord/lake and west coast
    h += ridge([(3.48, 6.62), (3.76, 5.82), (3.62, 5.02), (3.86, 4.22), (3.48, 3.46), (2.68, 2.82)], 0.86, 610.0, 620, 1.25)
    # fiord cliff walls + southwest block
    h += ridge(FIORD_PTS, 0.48, 470.0, 630, 1.05, 0.3)
    h += ridge(FIORD_BRANCH, 0.30, 320.0, 631, 1.15, 0.3)
    # north-east alpine foothills
    h += ridge([(7.0, 8.02), (8.2, 7.76), (9.5, 7.86), (10.8, 7.64), (12.3, 7.48)], 0.74, 760.0, 640, 1.2)
    # eastern wind ridge / schist hills backdrop
    h += gauss_peak(10.75, 6.35, 1.15, 0.72, 260.0) * (0.65 + 0.45 * fbm(X, Y, 650, 0.9, 3, ridged=True))
    # lower east dry range edge
    h += ridge([(10.9, 5.1), (11.5, 4.2), (11.9, 3.0)], 0.55, 210.0, 660, 1.25)
    # tussock hillocks / schist knock-up in east basin
    knolls = fbm(X, Y, 670, 0.62, 4, ridged=True) - 0.42
    h += 42.0 * knolls * smoothstep(7.2, 8.4, X) * smoothstep(2.0, 3.2, Y) * (1 - smoothstep(6.9, 7.5, Y))
    h += 55.0 * (fbm(X, Y, 671, 0.9, 3) - 0.4) * smoothstep(7.2, 8.4, X) * smoothstep(2.0, 3.2, Y) * (1 - smoothstep(6.9, 7.5, Y))
    # gentle rolling pasture hillocks in the south
    h += 24.0 * (fbm(X, Y, 680, 0.55, 3, ridged=True) - 0.4) * (1 - smoothstep(1.9, 3.0, Y))
    h += 22.0 * (fbm(X, Y, 681, 0.8, 3) - 0.4) * (1 - smoothstep(1.9, 3.0, Y))
    # rainforest ridge texture in the west
    h += 34.0 * (fbm(X, Y, 690, 0.7, 4, ridged=True) - 0.42) * (1 - smoothstep(2.8, 4.2, X))
    # alpine craggy detail: smooth multi-scale relief breaks up long planar facets
    alpine_mask = smoothstep(600, 1200, h)
    h += 130.0 * (fbm(X, Y, 707, 1.15, 5) - 0.46) * alpine_mask
    h += 36.0 * (fbm(X, Y, 709, 0.62, 4, ridged=True) - 0.42) * alpine_mask
    h += 40.0 * (fbm(X, Y, 708, 0.85, 4) - 0.45) * alpine_mask
    # fine detail everywhere
    h += 12.0 * (fbm(X, Y, 715, 0.36, 4, ridged=True) - 0.45) * smoothstep(0.5, 2.0, Y)
    h += 14.0 * (fbm(X, Y, 716, 0.45, 4) - 0.45) * smoothstep(0.5, 2.0, Y)
    # --- lakes ---
    def carve_lake(h, pts, ws, wl, depth, shore_w, shore_h, seed=900):
        d, w = poly_dist(X, Y, pts, ws)
        inside = d <= w
        irr = 0.72 + 0.56 * fbm(X, Y, seed, 0.9, 3)
        sw = shore_w * irr
        u = np.clip((d - w) / sw, 0.0, 1.0)
        bed = wl - depth * np.clip(1.0 - (d / np.maximum(w, 0.001)) ** 2, 0.0, 1.0)
        shore = wl + 2.0 + shore_h * (u ** 1.3)
        target = np.where(inside, bed, shore)
        c = 1.0 - smoothstep(w, w + sw, d)
        return h * (1.0 - c) + target * c, d, w
    h, d_waka, w_waka = carve_lake(h, WAKA_PTS, WAKA_W, WAKA_LEVEL, 58.0, 0.58, 42.0, 901)
    h, d_glac, w_glac = carve_lake(h, GLACIER_PTS, GLACIER_W, GLACIER_LEVEL, 50.0, 0.52, 48.0, 902)
    # high tarn near pass
    td = np.hypot(X - 5.58, Y - 6.58)
    tw = 0.115
    tarn_bed = 612.0 - 9.0 * np.clip(1 - (td / tw) ** 2, 0, 1)
    tarn_profile = 612.0 + 2.0 + 48.0 * np.clip((td - tw) / 0.22, 0, 1) ** 1.45
    tc = 1.0 - smoothstep(tw, tw + 0.22, td)
    h = h * (1 - tc) + np.where(td <= tw, tarn_bed, tarn_profile) * tc
    # fiord carve with steep walls
    d_f, w_f = poly_dist(X, Y, FIORD_PTS, FIORD_W)
    d_fb, w_fb = poly_dist(X, Y, FIORD_BRANCH, [.09, .075, .055])
    d_fi = np.minimum(d_f - w_f, d_fb - w_fb)
    inside_fi = d_fi <= 0
    # Mist Lake: a walk-only rainforest lake in the SW (fiords are reserved for a later map).
    u_fi = np.clip(d_fi / 0.50, 0.0, 1.0)
    bed_fi = MIST_LEVEL - 42.0 * np.clip(1.0 + d_fi / 0.16, 0.0, 1.0)
    shore_fi = MIST_LEVEL + 2.0 + 120.0 * (u_fi ** 1.35)
    target_fi = np.where(inside_fi, bed_fi, shore_fi)
    c_fi = 1.0 - smoothstep(0.0, 0.50, d_fi)
    h = h * (1 - c_fi) + target_fi * c_fi
    # rivers carve valley + channel
    def dense_river(pts, levels, samples=3):
        dpts = smooth_polyline(pts, samples)
        dl = []
        n = len(pts)
        for i in range(n - 1):
            for j in range(samples):
                dl.append(levels[i] + (levels[i + 1] - levels[i]) * (j / samples))
        dl.append(levels[-1])
        return dpts, dl
    def carve_river(h, pts, levels, widths, valley_w, rise, seed=910):
        d, lvl = poly_dist(X, Y, pts, levels)
        _, w = poly_dist(X, Y, pts, widths)
        inside = d <= w
        irr = 0.72 + 0.56 * fbm(X, Y, seed, 1.05, 3)
        vw = valley_w * irr
        u = np.clip((d - w) / vw, 0.0, 1.0)
        profile = lvl + 2.0 + rise * (u ** 1.35)
        target = np.where(inside, lvl - 1.6, profile)
        c = 1.0 - smoothstep(w, w + vw, d)
        return h * (1.0 - c) + target * c, d, w, inside
    rg_pts, rg_lv = dense_river(RIVER_GLACIER_PTS, RIVER_GLACIER_LEVELS, 3)
    gw = [0.050 + 0.018 * math.sin(i * 0.55) for i in range(len(rg_pts))]
    h, d_rg, w_rg, in_rg = carve_river(h, rg_pts, rg_lv, gw, 0.32, 48.0, 911)
    rw_pts, rw_lv = dense_river(RIVER_WAKA_PTS, RIVER_WAKA_LEVELS, 3)
    ww = [0.045 + 0.012 * math.sin(i * 0.7) for i in range(len(rw_pts))]
    h, d_rw, w_rw, in_rw = carve_river(h, rw_pts, rw_lv, ww, 0.28, 44.0, 912)
    streams_mask = np.zeros(X.shape, dtype=bool)
    for pts, wd in STREAMS:
        ws = [wd] * len(pts)
        d, lv = poly_dist(X, Y, pts, [420, 360, 300, 240, 180][:len(pts)])
        _, w = poly_dist(X, Y, pts, ws)
        cs = 1.0 - smoothstep(w, w + 0.13, d)
        tt = np.where(d <= w, lv - 1.0, lv + 2.0 + 42.0 * np.clip((d - w) / 0.13, 0, 1) ** 1.4)
        h = h * (1 - cs) + tt * cs
        streams_mask |= d <= w
    # ocean
    sea = ~land
    ocean_h = -18.0 - 55.0 * smoothstep(0.0, 1.2, np.minimum(Y - south_coast, X - west_coast))
    h = np.where(sea, ocean_h, h)
    # normalise / clamp tiny negatives on land
    h = np.clip(h, -70.0, MAX_H)
    # re-impose coast sea mask after carving rivers/lakes (rivers can punch sea outlet)
    h = np.where(sea, ocean_h, h)
    h = np.clip(h, -70.0, 2290.0)
    masks = {
        'sea': sea, 'ocean': sea, 'fiord_water': (d_fi <= 0.02) & land,
        'waka_water': d_waka <= w_waka, 'waka_w': w_waka, 'waka_d': d_waka,
        'glacier_water': d_glac <= w_glac, 'glacier_w': w_glac, 'glacier_d': d_glac,
        'river_g_mask': (d_rg <= (w_rg + 0.055)), 'river_g_d': d_rg, 'river_g_w': w_rg,
        'river_w_mask': (d_rw <= (w_rw + 0.040)), 'river_w_d': d_rw, 'river_w_w': w_rw,
        'tarn_mask': td <= tw, 'tarn_d': td, 'streams_mask': streams_mask,
        'd_fi': d_fi, 'w_fi': np.maximum(w_f, 0.06),
        'X': X, 'Y': Y,
    }
    return h.astype(np.float32), masks, X, Y

# ---------- rendering helpers ----------
def color_ramp(vals, stops):
    out = np.zeros(vals.shape + (3,), dtype=np.float32)
    for i in range(len(stops) - 1):
        a, ca = stops[i]; b, cb = stops[i + 1]
        t = np.clip((vals - a) / (b - a), 0, 1)
        m = (vals >= a) & (vals <= b)
        out[m] = np.array(ca, dtype=np.float32)[None, :] * (1 - t[m, None]) + np.array(cb, dtype=np.float32)[None, :] * t[m, None]
    out[vals < stops[0][0]] = stops[0][1]
    out[vals > stops[-1][0]] = stops[-1][1]
    return out

def hillshade(h, dx_m):
    gy, gx = np.gradient(h.astype(np.float64), dx_m)
    # light from NW (az 315), alt 42 deg
    az = math.radians(315); alt = math.radians(42)
    lx = math.sin(az) * math.cos(alt); ly = math.cos(az) * math.cos(alt); lz = math.sin(alt)
    # image y increases south (down); gy is dh/drow (southward), world north is -row
    nx = -gx; ny = -gy; nz = np.ones_like(gx)
    ln = np.sqrt(nx * nx + ny * ny + 1.0)
    nx /= ln; ny /= ln; nz /= ln
    # world light: x east, y north (-row); so dot = nx*lx + (-ny)*ly + nz*lz
    sh = nx * lx + (-ny) * ly + nz * lz
    return np.clip(sh, 0.0, 1.0)

def render_terrain(h, m, X, Y):
    half = math.radians(315); alt = math.radians(42)
    dx_m = KM_X * 1000.0 / W
    shade = hillshade(h, dx_m)
    shade_soft = np.clip(0.48 + 0.68 * shade, 0.0, 1.22)
    # secondary fill light from NE to soften
    gy, gx = np.gradient(h.astype(np.float64), dx_m)
    ln = np.sqrt(gx * gx + gy * gy + 1.0)
    fill = np.clip((-gx * -0.45 + gy * 0.35 + 0.82) / ln, 0, 1)
    # --- hypsometric base ---
    stops = [
        (0, (0.47, 0.62, 0.44)), (80, (0.49, 0.66, 0.42)), (220, (0.58, 0.70, 0.43)),
        (420, (0.69, 0.72, 0.47)), (650, (0.73, 0.67, 0.47)), (900, (0.68, 0.62, 0.50)),
        (1200, (0.57, 0.55, 0.52)), (1500, (0.67, 0.69, 0.70)), (1800, (0.82, 0.86, 0.88)),
        (2100, (0.92, 0.95, 0.96)), (2300, (0.98, 0.99, 1.0)),
    ]
    rgb = color_ramp(h, stops)
    # slope for rockiness
    slope = np.sqrt(gx * gx + gy * gy)  # rise/run
    # --- biome tints ---
    X_, Y_ = m['X'], m['Y']
    # west/southwest rainforest: deep saturated greens
    n_org = fbm(X_, Y_, 840, 2.2, 3) - 0.5
    n_org2 = fbm(X_, Y_, 841, 1.4, 3) - 0.5
    wet = (1 - smoothstep(2.2, 4.3, X_ + 1.1 * n_org)) * smoothstep(0.9, 2.1, Y_ + 0.5 * n_org2) * (1 - smoothstep(6.8, 7.9, Y_ + 0.5 * n_org2))
    wet *= (1 - smoothstep(850, 1350, h) * 0.55)
    rain_col = np.array([0.20, 0.41, 0.27])
    rgb = rgb * (1 - 0.55 * wet[..., None]) + rain_col[None, None, :] * (0.55 * wet[..., None])
    # fiord coastal rainforest around cliffs
    fj = np.clip(1 - m['d_fi'] / 0.75, 0, 1) * 0.7
    rgb = rgb * (1 - fj[..., None] * 0.45) + np.array([0.15, 0.34, 0.23])[None, None, :] * (fj[..., None] * 0.45)
    # native bush patches on valley flanks elsewhere
    bush = smoothstep(0.55, 0.72, fbm(X_, Y_, 811, 0.85, 3)) * (1 - smoothstep(700, 1000, h)) * (1 - wet) * 0.35
    rgb = rgb * (1 - bush[..., None]) + np.array([0.22, 0.40, 0.25])[None, None, :] * bush[..., None]
    # east tussock basin: warm golden / olive
    east = smoothstep(6.6, 8.8, X_ + 0.9 * n_org2) * smoothstep(2.0, 3.6, Y_ + 0.5 * n_org) * (1 - smoothstep(6.8, 7.6, Y_ + 0.3 * n_org2))
    east *= (1 - smoothstep(1050, 1350, h)) * (1 - wet)
    tussock_col = np.array([0.73, 0.63, 0.38])
    rgb = rgb * (1 - 0.55 * east[..., None]) + tussock_col[None, None, :] * (0.55 * east[..., None])
    # alpine tussock / rock / snow
    # rock mask: slope steep or high elevation
    rock = np.clip(smoothstep(0.55, 1.15, slope) * 0.65 + smoothstep(1250, 1650, h) * 0.5, 0, 0.8)
    rock *= (1 - wet * 0.3)
    rock_col = np.array([0.50, 0.49, 0.47])
    rgb = rgb * (1 - rock[..., None] * 0.58) + rock_col[None, None, :] * (rock[..., None] * 0.58)
    snowline = 1640 + 180 * (fbm(X_, Y_, 821, 0.9, 4, ridged=True) - 0.45)
    snow = smoothstep(snowline - 90, snowline + 190, h) * (1 - smoothstep(0.9, 1.65, slope) * 0.45)
    snow_col = np.array([0.95, 0.97, 0.99])
    snow_tex = 0.90 + 0.10 * fbm(X_, Y_, 823, 0.22, 3)
    snow_rgb = np.clip(snow_col[None, None, :] * snow_tex[..., None] * (0.86 + 0.22 * shade[..., None]), 0, 1)
    rgb = rgb * (1 - snow[..., None] * 0.92) + snow_rgb * (snow[..., None] * 0.92)
    # --- water rendering ---
    wl_waka = WAKA_LEVEL; wl_glac = GLACIER_LEVEL; wl_sea = 0.0
    water = np.zeros_like(h, dtype=bool)
    water_col = np.zeros_like(rgb)
    depth = np.zeros_like(h)
    # ocean
    sea = m['sea']
    water |= sea
    depth_sea = np.clip(-h / 60.0, 0, 1)
    wcol_sea = np.array([0.33, 0.56, 0.64])[None, None, :] * (1 - depth_sea[..., None]) + np.array([0.12, 0.35, 0.46])[None, None, :] * depth_sea[..., None]
    water_col = np.where(sea[..., None], wcol_sea, water_col)
    depth = np.where(sea, np.clip(-h, 0, 80) / 80.0, depth)
    # lakes turquoise
    def put_lake(mask, level, deep_col, shallow_col, maxdepth=55.0):
        nonlocal water, water_col, depth, rgb
        inside = mask & ~sea
        dd = np.clip((level - h) / maxdepth, 0.0, 1.0)
        col = np.array(shallow_col)[None, None, :] * (1 - dd[..., None]) + np.array(deep_col)[None, None, :] * dd[..., None]
        water_col = np.where(inside[..., None], col, water_col)
        depth = np.where(inside, dd, depth)
        water |= inside
    put_lake(m['waka_water'] & ~sea, WAKA_LEVEL, (0.08, 0.42, 0.52), (0.31, 0.76, 0.75))
    put_lake(m['glacier_water'] & ~sea, GLACIER_LEVEL, (0.12, 0.47, 0.57), (0.38, 0.79, 0.78))
    put_lake(m['tarn_mask'] & ~sea & (h < 612), 612.0, (0.10, 0.42, 0.55), (0.35, 0.74, 0.80), 12.0)
    put_lake(m['fiord_water'] & ~sea, MIST_LEVEL, (0.06, 0.33, 0.42), (0.30, 0.70, 0.71), 42.0)
    # rivers & streams
    for key, wl_default in [('river_g', None), ('river_w', None)]:
        pass
    # river masks were carved with varying level; colour from local water level approximation using nearest points:
    d_rg = m['river_g_d']; w_rg = m['river_g_w']
    in_rg = d_rg <= w_rg * 1.15
    # braided floodplain tint
    fp_w = 0.045 + 0.09 * smoothstep(6.2, 8.5, X_) + 0.055 * (fbm(X_, Y_, 930, 0.55, 3) - 0.4)
    flood_g = (d_rg <= (w_rg + fp_w)) & ~sea
    rgb = np.where(flood_g[..., None], rgb * 0.66 + np.array([0.77, 0.75, 0.68])[None, None, :] * 0.34, rgb)
    d_rw = m['river_w_d']; w_rw = m['river_w_w']
    in_rw = d_rw <= w_rw * 1.15
    flood_w = (d_rw <= (w_rw + 0.075)) & ~sea
    rgb = np.where(flood_w[..., None], rgb * 0.55 + np.array([0.74, 0.73, 0.67])[None, None, :] * 0.45, rgb)
    water |= (in_rg | in_rw | m['streams_mask']) & ~sea
    water_col = np.where(((in_rg | in_rw | m['streams_mask']) & ~sea)[..., None], np.array([0.42, 0.77, 0.84])[None, None, :], water_col)
    depth = np.where(((in_rg | in_rw | m['streams_mask']) & ~sea), 0.25, depth)
    # pale pebble / sand shore rim around glacial lakes
    for dkey, wkey in [('waka_d', 'waka_w'), ('glacier_d', 'glacier_w')]:
        dd = m[dkey]; ww = m[wkey]
        rim = (dd > ww) & (dd < ww + 0.028) & ~water
        rgb = np.where(rim[..., None], rgb * 0.55 + np.array([0.79, 0.76, 0.66])[None, None, :] * 0.45, rgb)
    # --- apply hillshade/lighting ---
    # softer ambient-rich hillshade (avoids harsh flat highlights/shadows)
    light = np.clip(0.62 + 0.49 * shade + 0.07 * fill, 0.46, 1.18)
    rgb = rgb * (light[..., None] * 0.88 + 0.12)
    # water shading: flatter, gentle specular-ish variation
    water_rgb = water_col * (0.86 + 0.18 * shade[..., None])
    # shoreline light rim
    rgb = np.where(water[..., None], water_rgb, rgb)
    # subtle paper grain
    rng = np.random.default_rng(77)
    grain = 1.0 + (rng.normal(0, 1, (H, W, 1)).astype(np.float32)) * 0.012
    rgb = np.clip(rgb * grain, 0, 1)
    # convert to image
    img = Image.fromarray((np.clip(rgb, 0, 1) * 255).astype(np.uint8), 'RGB')
    # save masks for annotations/contours
    info = {'water': water, 'shade': shade, 'snow': snow}
    return img, info

if __name__ == '__main__':
    print('building terrain...')
    h, m, X, Y = build_terrain()
    print('render...')
    img, info = render_terrain(h, m, X, Y)
    img.save('/tmp/nz_map_terrain_test.png')
    # raw heightmap grayscale
    g = np.clip(h / MAX_H, 0, 1)
    Image.fromarray((g * 255).astype(np.uint8), 'L').save('/tmp/nz_heightmap_test.png')
    print('min/max', float(h.min()), float(h.max()))
    print('done')
