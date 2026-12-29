# 空气透视效果（Aerial Perspective）

## 需求
原本远景雪山、丘陵、远镇虽然已有体积雾/山雾，但距离衰减弱：远山与近景对比接近、轮廓偏硬，缺少“越远越融进天空/地平线”的空气透视层次。加入动态空气透视后，远景按**距离 + 高度 + 视线方向**渐进融入天空地平线色，金色时刻向太阳侧偏暖，夜晚变暗变蓝，同时保持近景清晰。

## 实现（`scripts/MapNZ.gd`，基于 Godot 4.4 Environment 深度雾）
零额外渲染 pass（直接由内置深度雾完成，不增加后处理采样/性能开销），并且正确作用于地形、建筑、植被、水面与反射。

### 1. 深度雾模式 + 天空色混合
- `env.fog_mode = Environment.FOG_MODE_DEPTH`
- 基准：`fog_depth_begin≈34m`、`fog_depth_end≈4800m`、`fog_depth_curve≈1.10`：近景（<35m）几乎无雾，中景轻微，远山/地平线明显雾化；
- `env.fog_aerial_perspective≈0.84–0.88`：让雾色随视线方向混入天空/地平线颜色（昼夜自动由天空 shader 的地平线色驱动），远山自然褪向天空色；
- 高度衰减：`fog_height≈22m`、`fog_height_density≈0.0012`，低处谷雾更浓、山峰更高处更清透，强化尺度感。

### 2. 动态昼夜/天气适应（`_light()` 中每帧更新）
- 依据现有时间 `f / warm / twilight / amber / night_strength` 与天气 `mood`：
  - 黄昏/清晨：`fog_depth_begin` 降到约 23m、`fog_depth_end` 缩短，雾更早更浓；`fog_aerial_perspective` 升到约 0.88–0.93 并偏暖，`fog_sun_scatter` 升至约 0.57，太阳方向出现暖色散射雾光；
  - 阴雨/暴风（`mood` 高）：深度终点缩短至约 0.76×、曲线更陡，山谷高度雾密度提升，整体更灰蒙；
  - 夜晚：`fog_aerial_perspective` 降至约 0.62、`fog_sun_scatter` 降至约 0.26，雾色由 `fog_light_color` 变为深蓝，远山融入夜色但不发白。
- 雨雾天/夜晚的高度雾密度与曲线随 `mood/night_strength` 平滑插值，不会跳变；`fog_sky_affect≈0.15` 保持天空云层基本清晰。
- 保留原有 `volumetric_fog`（体积光/丁达尔光柱）、`mountain_fog`、`mountain_clouds` 与地面雾，只是叠加空气透视的深度雾层。

### 3. 可切换 API
```gdscript
desert.set_aerial_perspective(true, 1.0)   # 开启/强度 0..1（1 = 当前默认）
desert.set_aerial_perspective(false)      # 恢复旧版弱指数雾
```
- `aerial_perspective_enabled` / `aerial_perspective_strength` 可在 MapNZ 上直接调整；
- 关闭时回退到 `FOG_MODE_EXPONENTIAL`、`fog_aerial_perspective=0.18`、`fog_sun_scatter=0.24`、`fog_height=1.5`、`fog_height_density=0.002`（即原参数）。

## 效果与预览
机位关闭 HUD/胶片颗粒，时间 15.4（白天），另附 17.55 金色时刻与 22.0 夜晚。
- `docs/previews/environment/aerial_perspective/`
  - `before_lakeside_west.png` / `after_lakeside_west.png` / `compare_lakeside_west.png`
  - `before_valley.png` / `after_valley.png` / `compare_valley.png`
  - `before_road_north.png` / `after_road_north.png` / `compare_road_north.png`
  - `after_lakeside_golden.png`（金色时刻暖色空气透视）
  - `after_lakeside_night.png`（夜晚冷色空气透视）
- 观感：远处雪山/丘陵从清晰硬轮廓变为随距离渐变融入天空的蓝灰/暖光色，低海拔谷地更有雾霭层次；近景道路、草地、建筑保持原有的清晰与对比度。
- 全部回归测试通过：TownPhysicsTest 34、BuildGameplayTest 27、AxleTest 24、NZMapTest 62、DeepBuildTest 122、EditorGroundTest 239。
