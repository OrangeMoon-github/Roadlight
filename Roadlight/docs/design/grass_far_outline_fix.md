# 远景草黑色描边修复

## 原因
- `assets/textures/ground/grass_card_tuft.png` 为 RGBA 透明裁切贴图，生成脚本在透明画布上绘制草叶后直接保存：
  - 97.4% 的透明像素 RGB 为黑色（均值约 0.006–0.017），alpha 边缘也有 15% 暗像素；
  - 远景草使用 `filter_linear_mipmap_anisotropic` + `ALPHA_SCISSOR_THRESHOLD=0.34`，线性过滤/mipmap 会把透明区的黑色 RGB 混入草叶轮廓，形成明显黑色描边/黑边脏乱，距离越远越严重。

## 修复
- `tools/gen_grass_card_art.py` 在保存前加入 **RGB alpha bleed（颜色外扩）**：
  - 用 `scipy.ndimage.distance_transform_edt` 找到每个透明/半透明像素最近的实心草叶像素（alpha≥150），把该草叶 RGB 复制过去，**alpha 通道保持不变**；
  - 透明区 RGB 均值从黑色 (0.01,0.01,0.00) 变为草叶绿 (0.47,0.52,0.27)；alpha 边缘暗像素比例 15.2% → 0%；
  - 重新生成 `assets/textures/ground/grass_card_tuft.png` 并执行 `--headless --import` 更新导入缓存；
  - 近景/远景草卡着色器（`grass_card.gdshader`）无需改动，叶片颜色与轮廓不变，只是边缘过滤不再引入黑底。
- 同时验证远景（260–620m）草卡通透融合，不再出现黑色轮廓与黑点杂乱。

## 预览
- `docs/previews/grass/far_grass_before_rgb_bleed.png`（修复前：远处草卡轮廓发黑、有暗斑）
- `docs/previews/grass/far_grass_after_rgb_bleed.png`（修复后：远处草甸柔和连续、无黑边）
