# 胶片颗粒后处理（Film Grain）

## 效果
给 3D 画面叠加一层柔和、动态的胶片颗粒：亮度越暗/中间调越明显，高光处适当收敛；以单色三角分布颗粒为主，混入少量彩色颗粒（chroma 0.30），并带极轻的暗角（强度随颗粒强度变化）。颗粒刷新率 24fps，颗粒尺寸约 1.55px，避免过于细碎或像视频噪点。

- 默认强度：**50%**（可在设置中 0–100% 调整，0% 自动隐藏整层）。
- **只作用于 3D 场景**：颗粒层在独立 `CanvasLayer` 中，位于 HUD 下方；HUD 文字、面板、准星、菜单保持清晰不被颗粒污染（半透明 HUD 面板仅会透出极少量背景颗粒）。
- 标题背景、暂停中的 3D 场景也会带颗粒；HUD/暂停遮罩/视角设置面板仍保持干净。

## 实现
- 着色器：`shaders/film_grain.gdshader`（`canvas_item` 全屏后处理）
  - 读取 `hint_screen_texture` 屏幕纹理；
  - 按 `FRAGCOORD.xy / grain_px` 划分离散颗粒单元，用 `floor(TIME * fps)` 以 24fps 刷新颗粒种子（静帧截图可见明显颗粒，播放时自然抖动）；
  - `mono = (hash1 + hash2) - 1.0` 得到类似胶片银盐的三角分布噪声；
  - 亮度权重 `w = clamp(1 - 0.60 * smoothstep(0.55, 1.0, lum), 0.25, 1.0)`：暗部/中调明显，高光受抑；
  - 输出：`col += (vec3(mono) + chroma_noise * 0.30) * strength * 0.095 * w`，再叠加轻微暗角 `1 - 0.10 * strength * smoothstep(...)`；
  - 强度 0 时直接跳过计算（同时整层隐藏，无性能开销）。
- 层级与接入（**已改为独立 autoload，抗 UI/Main 重构误删**）：
  - 新增 `scripts/FilmGrain.gd` 并注册为 autoload `FilmGrain`（`project.godot`），独立创建 `CanvasLayer(layer=1)`、全屏 `ColorRect` + `ShaderMaterial`，`mouse_filter=IGNORE`；
  - 启动时读取 `user://view_settings.cfg` 的 `[view] grain_scale`，`set_strength(v)` 同步着色器 `strength` 与整层显隐；
  - 监听 `node_added`，发现 `Hud.gd` 的 CanvasLayer 时确保其 `layer >= 2`（同时 `Main._ready` 仍显式 `ui.set_layer(2)`），HUD 始终在颗粒层之上；这样即使未来 Main/Hud 重构丢失接入代码，颗粒效果本身仍保持工作；
  - `FirstPersonView.load_settings()/save_settings()` 会同步调用 `FilmGrain.set_strength()`，视角设置面板的 `- / + / 恢复默认` 通过已有设置保存自动驱动颗粒强度；
  - 颗粒层高于 3D 场景与天空/神光层，低于 HUD（layer 2），HUD 不会被颗粒采样。
- 设置与持久化：
  - `FirstPersonView.grain_scale`（默认 `0.5`）与 `FilmGrain` autoload 同步，保存到 `user://view_settings.cfg` 的 `[view] grain_scale`；
  - 暂停菜单 → **视角设置** 新增「胶片颗粒」一行：`-` / `+` 每次调整 10%，范围 0%–100%；「恢复默认」恢复 50%；
  - `Main._sync_view_ui()` / `FirstPersonView.save_settings()` 都会把 `grain_scale` 写入颗粒层 `strength` 并控制显隐；
  - 兼容既有视角设置（FOV/灵敏度/晃动/震动/工具晃动/Y轴反转/界面动效）；不修改武器系统与战斗逻辑。

## 探针验证
- 层级：`ui_layer=2`、`film_layer=1`、`film_visible=true`、默认 `grain=0.5`、设置标签 `50%`、着色器 `strength=0.5`；
- 调节：`-` → 0.4、`+` 两次 → 0.6；连按 6 次 `-` 到 0.0 时颗粒层 `visible=false`；按一次 `+` 后「恢复默认」→ 0.5 / `50%` / 层恢复可见；
- 视角设置面板 32 个子控件无重叠，新增「胶片颗粒 - 50% +」行（见 `film_grain_settings.png`）。

## 预览（`docs/previews/film_grain/`）
- `film_grain_off.png`：0%（关闭）
- `film_grain_50.png`：50%（默认）
- `film_grain_100.png`：100%（最强）
- `film_grain_compare.png`：同一局部区域的 0% / 50% / 100% 2× 对比图
- `film_grain_settings.png`：视角设置面板中的「胶片颗粒 - 50% +」行

## 调参入口
- 颗粒强度：视角设置里的百分比（每个档位 10%）；
- 颗粒粗细：`shaders/film_grain.gdshader` 的 `grain_px`（默认 1.55）；
- 刷新速度：`fps`（默认 24）；
- 彩色颗粒比例：`chroma`（默认 0.30）；
- 暗角：`vignette`（默认 0.10）；
- 整体增益：`0.095`（在 `col += ... * strength * 0.095 * w` 中）。
