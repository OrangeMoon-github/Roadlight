# 色调分离滤镜（Tone Separation / Posterize）

## 目标
之前做的是很轻微的分离色调 LUT（split toning），效果几乎看不出来；现在按“色调分离（posterize）”重新实现：将连续明暗压缩成清晡的有限色阶，并给每个色阶独立的冷暖色染，让画面呈现明显的手绘/插画色块分层。

## 实现
### 主滤镜：色调分离屏幕后处理（默认开启）
- 着色器：`shaders/tone_separation.gdshader`（`canvas_item`，读取 `hint_screen_texture`）
- 挂载：`scripts/MapNZ.gd` 的 `_build_color_tone_filter()` 创建 `CanvasLayer(layer=0)` + 全屏 `ColorRect`，位于 HUD（CanvasLayer layer=1）之下，因此只处理 3D 画面，不影响 HUD/编辑器 UI；
- 默认参数：`strength=0.60`（更柔和的减弱版）、`band_count=6`、`edge_softness=0.115`、`chroma_mix=0.16`、`chroma_steps=8`；
- 算法步骤：
  1. 计算感知亮度 `L`，把 `L` 量化到 `band_count` 个离散色阶（带极窄 `edge_softness` 的抗锯齿过渡，得到干净的硬边色块）；
  2. 保留原色相与色度，但把色度幅度轻度量化（`chroma_mix 0.16`）获得手绘色块感，同时避免噪点；
  3. 每个色阶单独着色（5~6 层色彩分离）：
     - 深阴影：降饱和 + 冷青蓝染色（`shadow_tint`）
     - 暗部过渡：冷蓝灰（`lowmid_tint`）
     - 中间调：暖金/橄榄平衡，轻微提饱和（`mid_tint`）
     - 亮部：暖金奶油光（`high_tint`）
     - 高光：柔和象牙白，降饱和防溢出（`spec_tint`）
  4. 按 `strength` 与原画面混合。
- 运行时 API（`GameState.map_node`）：
  - `set_color_filter("posterize")`：默认，开启色调分离后处理；
  - `set_color_filter("off")`：关闭全部滤镜；
  - `set_tone_filter_strength(0.0~1.0)`：调整色调分离强度；
  - `set_tone_filter_bands(2~10)`：调整色阶数量（5 更强烈、6 更细腻、8 更自然）；
  - 旧的分离色调 LUT 预设仍保留可选：`set_color_filter("layered")` / `"golden"` / `"cinematic"`（33³ LUT，不改动色调分离后处理的默认状态）。

## 预览（`docs/previews/environment/color_filter/`）
- `tone_lakeside_off.png` vs `tone_lakeside_posterize.png`
- `tone_tussock_off.png` vs `tone_tussock_posterize.png`
- `tone_golden_off.png` vs `tone_golden_posterize.png`
- 原有 LUT 预设预览（`lakeside_*_preset.png` 等）保留用于对比。
- 山景/山雾预览已同步为默认色调分离版本。
