#!/usr/bin/env python3
"""Generates tileable soft cloth albedo + normal textures for the RV bed (sheet, linen pillow,
quilted duvet, knit throw)."""
import os, math
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "textures", "furniture")
PREV = os.path.join(ROOT, "docs", "previews", "environment", "furniture")
os.makedirs(OUT, exist_ok=True); os.makedirs(PREV, exist_ok=True)
S = 512
yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
u = xx / S; v = yy / S
TAU = math.tau

def wobble(seed=1):
    rng = np.random.default_rng(seed)
    def n(cells, oct=3):
        out = np.zeros((S, S), np.float32); amp = 1.0; tot = 0.0
        for o in range(oct):
            m = cells * (2 ** o)
            base = rng.random((m, m)).astype(np.float32)
            fu = u * m; fv = v * m
            iu = np.floor(fu).astype(int) % m; iv = np.floor(fv).astype(int) % m
            ju = (iu + 1) % m; jv = (iv + 1) % m
            tu = fu - np.floor(fu); tv = fv - np.floor(fv)
            tu = tu * tu * (3 - 2 * tu); tv = tv * tv * (3 - 2 * tv)
            val = (base[iv, iu] * (1 - tu) + base[iv, ju] * tu) * (1 - tv) + \
                  (base[jv, iu] * (1 - tu) + base[jv, ju] * tu) * tv
            out += val * amp; tot += amp; amp *= 0.5
        return out / tot
    return n

def save_normal(height, name, strength=2.6, sigma=0.8):
    h = gaussian_filter(height.astype(np.float32), sigma=sigma, mode='wrap')
    dx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * strength
    dy = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * strength
    nx = -dx; ny = dy; nz = np.ones_like(h)
    l = np.sqrt(nx * nx + ny * ny + nz * nz)
    nor = np.dstack([nx / l * 0.5 + 0.5, ny / l * 0.5 + 0.5, nz / l * 0.5 + 0.5])
    Image.fromarray(np.clip(nor * 255, 0, 255).astype(np.uint8), 'RGB').save(os.path.join(OUT, name + "_normal.png"))

def save_albedo(rgb, name):
    Image.fromarray(np.clip(rgb * 255, 0, 255).astype(np.uint8), 'RGB').save(os.path.join(OUT, name + "_albedo.png"))

def norm(x): return (x - x.min()) / max(x.max() - x.min(), 1e-5)

# ---------------------------------------------------------------- 1) ivory washed cotton sheet
n = wobble(11)
weave_a = np.sin(TAU * u * 64) * np.sin(TAU * v * 64)
weave_b = np.sin(TAU * (u + v) * 48)
slub = norm(n(12, 3)) - 0.5
wrinkle = (np.sin(TAU * (u * 2 + v * 1) + 0.7) * 0.5 + np.sin(TAU * (u * 3 - v * 2) + 2.1) * 0.3 +
           np.sin(TAU * (u * 1 - v * 3) + 4.0) * 0.2)
height = weave_a * 0.22 + weave_b * 0.16 + slub * 0.55 + wrinkle * 0.35 + n(40, 2) * 0.25
base = np.array([0.945, 0.915, 0.842], np.float32)
tone = 0.965 + 0.045 * weave_a + 0.018 * weave_b + 0.035 * slub + 0.016 * (n(22, 3) - 0.5)
rgb = base[None, None, :] * tone[..., None]
rgb[..., 0] += 0.012 * (n(6, 2) - 0.5)  # soft warm/cool wash
save_albedo(rgb, "bed_sheet")
save_normal(height, "bed_sheet", 2.2, 0.9)

# ---------------------------------------------------------------- 2) oat linen pillow
n2 = wobble(23)
warp = np.sin(TAU * u * 34 + np.sin(TAU * v * 4) * 0.45 + n2(14, 2) * 1.6)
weft = np.sin(TAU * v * 30 + np.sin(TAU * u * 5) * 0.50 + n2(17, 2) * 1.6)
basket = warp * np.sign(np.sin(TAU * u * 17 + 0.4)) * 0.5 + weft * np.sign(np.sin(TAU * v * 15 + 0.2)) * 0.5
# soft slub threads
slubs = (np.abs(np.sin(TAU * v * 19 + n2(6, 2) * 3.0)) ** 14) * 0.9 + (np.abs(np.sin(TAU * u * 21 + n2(8, 2) * 3.0)) ** 14) * 0.7
creases = (np.sin(TAU * (u * 2 - v * 1) + 0.9) * 0.55 + np.sin(TAU * (u * 1 + v * 2) + 2.6) * 0.35 +
           np.sin(TAU * (u * 3 + v * 2) + 5.1) * 0.20)
height = basket * 0.40 + slubs * 0.55 + creases * 0.32 + (n2(38, 2) - 0.5) * 0.35
base = np.array([0.845, 0.775, 0.645], np.float32)
speck = (n2(90, 2) - 0.5) * 0.07
weave_light = 0.055 * basket + 0.045 * slubs
tone = 1.0 + weave_light + speck + 0.025 * creases
rgb = base[None, None, :] * tone[..., None]
# faint oatmeal/warm/cool linen flecks
fl = (n2(48, 2) > 0.64).astype(np.float32) * 0.05
rgb[..., 0] -= fl * 0.5; rgb[..., 1] -= fl * 0.35; rgb[..., 2] -= fl * 0.25
save_albedo(rgb, "bed_pillow")
save_normal(height, "bed_pillow", 3.0, 0.85)

# ---------------------------------------------------------------- 3) teal quilted duvet
n3 = wobble(37)
# diamond quilt grid: stitch lines where (2u+2v) or (2u-2v) are integer
pa = (u * 2.0 + v * 2.0); pb = (u * 2.0 - v * 2.0)
da = np.abs((pa + 0.5) % 1.0 - 0.5) / 1.4142
db = np.abs((pb + 0.5) % 1.0 - 0.5) / 1.4142
dist = np.minimum(da, db)
puff = 1.0 - np.exp(-(dist / 0.19) ** 2.2)
stitch = np.exp(-(dist / 0.028) ** 2)
# tiny stitch dashes along seams
dash_phase = (np.sin(TAU * (u * 2 + v * 2) * 16) * np.sin(TAU * (u * 2 - v * 2) * 16))
height = puff * 0.95 - stitch * 0.65 + (n3(44, 2) - 0.5) * 0.20 + 0.07 * np.sin(TAU * u * 58) * np.sin(TAU * v * 58)
height -= stitch * 0.10 * (1.0 + dash_phase * 0.5)
base = np.array([0.115, 0.565, 0.545], np.float32)   # matches original teal bedspread (#1b9a94) slightly softer
tone = 0.88 + 0.22 * puff - 0.30 * stitch + 0.06 * (n3(26, 3) - 0.5) + 0.035 * np.sin(TAU * u * 58) * np.sin(TAU * v * 58)
rgb = base[None, None, :] * tone[..., None]
# stitched thread accent slightly lighter/cooler along seams
thread = np.exp(-((dist - 0.006) / 0.010) ** 2) * 0.10
rgb[..., 0] += thread * 0.55; rgb[..., 1] += thread * 0.80; rgb[..., 2] += thread * 0.55
# faint worn highlights on puffs
rgb *= (1.0 + 0.035 * norm(n3(10, 2))[..., None] * puff[..., None])
save_albedo(rgb, "bed_quilt")
save_normal(height, "bed_quilt", 3.6, 0.9)

# ---------------------------------------------------------------- 4) cherry folded knit throw
n4 = wobble(53)
ribs = np.sin(TAU * (u * 14 + 0.12 * np.sin(TAU * v * 6)))
stitch_v = np.sin(TAU * (v * 22 + 0.10 * np.sin(TAU * u * 14)) + np.abs(np.sin(TAU * u * 14)) * 1.2)
cable = np.sin(TAU * (u * 4 + 0.45 * np.sin(TAU * v * 3)))
height = ribs * 0.55 + stitch_v * 0.42 + cable * 0.28 + (n4(50, 2) - 0.5) * 0.35
base = np.array([0.745, 0.215, 0.175], np.float32)  # warm cherry knit, soft wool
tone = 0.90 + 0.17 * ribs + 0.09 * stitch_v + 0.07 * cable + 0.055 * (n4(70, 3) - 0.5) + 0.035 * (n4(18, 2) - 0.5)
rgb = base[None, None, :] * tone[..., None]
fuzz = np.clip(n4(120, 2) - 0.55, 0.0, 1.0)
rgb *= (1.0 + 0.08 * fuzz[..., None])
save_albedo(rgb, "bed_throw")
save_normal(height, "bed_throw", 3.3, 0.85)

# preview sheet: 4 columns albedo (2x2 tiled) above normal (2x2 tiled)
cols = ["bed_sheet", "bed_pillow", "bed_quilt", "bed_throw"]
cell = 256
prev = Image.new("RGB", (cell * 4, cell * 2), (201, 194, 180))
for i, nm in enumerate(cols):
    a = Image.open(os.path.join(OUT, nm + "_albedo.png")).resize((cell // 2, cell // 2), Image.LANCZOS)
    for tx in range(2):
        for ty in range(2):
            prev.paste(a, (i * cell + tx * (cell // 2), ty * (cell // 2)))
    nrm = Image.open(os.path.join(OUT, nm + "_normal.png")).resize((cell // 2, cell // 2), Image.LANCZOS)
    for tx in range(2):
        for ty in range(2):
            prev.paste(nrm, (i * cell + tx * (cell // 2), cell + ty * (cell // 2)))
prev.save(os.path.join(PREV, "bed_fabrics_preview.png"))
print("bed fabrics saved:", ", ".join(cols))
