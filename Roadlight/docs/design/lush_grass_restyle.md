# 阳光黄绿茂密草甸重制（参考 BotW 风格草地）

参考目标：明亮、茂密、连成一片的**阳光黄绿草甸**——细长密集的草叶、深绿根部→绿金叶身→黄绿上部→奶油金亮尖的干净色阶、没有深色硬描边、近景像一片柔软起伏的草海、远景自然融入阳光下柔和的绿色丘陵。

## 1. 草卡贴图（`tools/gen_grass_card_art.py` → `assets/textures/ground/grass_card_tuft.png`）
- 每张草卡约 49 根细长尖叶（后/中/前三排，宽 50–100px 渐细到尖端），草丛底部有深绿草根团块，整体饱满紧凑（不透明覆盖率约 44%）；
- 每片草叶 4 段干净色带：
  - 深绿草根 `#4f602c`–`#617335`
  - 绿金叶身 `#70843a`–`#869746`
  - 黄绿上部 `#97a34f`–`#afb662`
  - 奶油金亮尖 `#c9c878`–`#e3dc9f`
- 无深色描边，部分叶片带干净的浅色受光侧边高光；整体是参考图那种清透日系草叶质感。

## 2. 草着色器与色板
- `scripts/GrassField.gd`：
  - `PALETTE` 改为 7 阶黄绿渐变（深绿→橄榄绿→黄绿→麦金→奶油金）；
  - 近景草簇网格改为 14 叶 × 2 行（宽 ×1.35）；密度 8.5→11.0；
  - 草卡密度 1.75→2.20，从 **5–12m** 就开始叠加；远草裙 0.42→0.50，地平线 0.10→0.115（保持 16m/40m/120m 大区块与约 520 个节点）。
- `shaders/grass.gdshader`（近景 3D 草簇）：
  - 4 段清晰色带：暗绿根（0.56×）→ 绿金叶身 → 黄绿上部（+8%暖）→ 奶油金亮尖（×1.24 暖 + 微亮）；
  - 大色块冷暖草甸带：冷橄榄绿 ↔ 阳光黄绿；
  - 抬亮草根 AO（0.68→1.0），背面仅轻微压暗（0.86×），整体通透、不脏；
  - 光照改为明亮的双步柔光 + 暖金逆光透光 + 少量柔和高光，还原参考图阳光穿透草叶的发光感。
- `shaders/grass_card.gdshader`（中远景草卡）：
  - 同样的黄绿冷暖色带与 3 档离散叶片色调，整体偏明亮绿金；
  - 45m 以后按 `far_tone` 压平对比并染向柔和黄绿（线性 ×(0.70,0.92,0.56)）、降低亮度与逆光，让中远景草毯融入丘陵而不是出现苍白斑点带；
  - 光照采用高亮透光 + 暖金逆光边缘。

## 3. 地面与地形统一黄绿
- `tools/gen_ground_art.py` 草地色板改为黄绿草甸（深绿 `#4d5f2c`、绿金 `#6b7d3a`、黄绿 `#889a47`、麦金 `#b6ba6b`、橄榄绿 `#788b3d`；草叶笔触改为黄绿/奶油金）；
- 重新生成 `painted_grass_*` / `grass_handpainted_*`（`gen_ground_pbr.py`）；
- `assets/terrain/layers/pasture_alb.png`：在原贴图基础上降饱和 28% 并偏暖黄绿；`tussock_alb.png`：按原亮度重映射为柔和黄绿草丘；
  - **重要**：恢复并保留了两张 albedo 的原始 Alpha 通道数据（Terrain3D 要求 RGBA 格式与高度/混合数据一致，Alpha 不能用 255 覆盖）；
- `scripts/MapNZ.gd`：`T3D_LAYER_TINTS` 的 pasture/tussock 改为柔和黄绿（`(1.03,1.04,0.88)` / `(0.98,1.01,0.82)`），bush 更绿；
- `scripts/PaintedGround.gd`：`lawn` tint 调为 `(1.02,1.06,0.90)`。

## 4. 性能与回归
- 保持上一轮优化结构：主/远/地平线区块 16/40/120m，单一近景草簇网格，节点约 504–545；
- 本次提高草密度后总实例约 40–50 万（仍明显低于优化前的草卡 57.7 万 + 近景草簇）；
- 未改动山体、云雾、色调分离滤镜与天空 LUT；地形贴图格式错误已修复并重新导入确认无报错。

## 预览
- `docs/previews/environment/grass_lush/lakeside_meadow.png`
- `docs/previews/environment/grass_lush/meadow_near.png`
- `docs/previews/environment/grass_lush/tussock_street.png`
- `docs/previews/environment/grass_lush/meadow_golden_hour.png`
- `docs/previews/grass/grass_card_tuft_preview.png`
