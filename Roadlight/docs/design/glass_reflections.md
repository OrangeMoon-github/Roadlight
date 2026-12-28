# 玻璃反光：适中街景镜像倒影 + 反射阳光高光

## 目标（澄清后的最终方案）
- **保留建筑/街景镜像倒影**：第一次加入的屏幕空间倒影（SSR）恢复，并回到**最初的适中强度**（不是后续加强一档的强度；不再额外加强）。
- **同时保留反射阳光效果**：玻璃仍会反射直射阳光，产生明亮太阳高光核、宽光泽与菲涅尔泛光（不是只有倒影）。
- 两者统一用于 4 个玻璃着色器：`glass.gdshader`、`auto_glass.gdshader`、`quay_glass.gdshader`、`lamp_glass.gdshader`。

## 1. 镜像倒影（已按反馈再次减弱）
- 每个玻璃着色器内置同一套 `glass_ssr()`：18 步深度射线步进 + 屏幕颜色采样；未命中回退解析天空渐变。
- **忽略玩家（2026-12-28）**：第一人称手持工具/玩家模型紧贴相机（深度约 0.3–0.9m）；SSR 步进重建场景 view-space 深度后，若 `sv.z > -1.35`（距相机近于 1.35m）则跳过该命中继续步进，因此玩家/手持工具不会出现在玻璃倒影里；1.35m 以外的街景、建筑与树木倒影保持正常。
- 本轮将镜像倒影强度从“第一次加入时的适中强度”再调低约 25–30%（**阳光高光保持不变**）：
- 通用玻璃 `glass.gdshader` / `auto_glass.gdshader`：
  - 菲涅尔 `R = 0.085 + 0.915 f`（原 0.095）；
  - `EMISSION = env*reflection*R + sr_col*sr_hit*ssr_strength*1.08 + sun_em`（直加权重 1.45→1.08）；
  - `ALPHA = opacity + R*edge_opacity + sr_hit*ssr_strength*0.12 + 太阳高光增量`（命中透明度 0.18→0.12）；
  - 车灯透镜命中权重 0.40→0.30；
  - `Glass.gd` 预设：window 2.7、glass_room 2.35、clear 1.85、lantern 1.55、mug 1.6、mug_rim 1.65、mug_handle 1.55。
- Quay 橱窗：`reflection=1.85`，`refl*reflection*(0.22+0.60*edge)`，倒影直加 1.08，命中透明度 +0.12，天空底色项 0.68→0.72。
- 路灯玻璃罩：`reflection=1.15`，`rk=(0.14+0.42*fres)*(1-0.55*glow)`，倒影直加 `(0.50+0.30*fres)`，命中透明度 +0.07；点亮后反射继续减弱突出灯芯。
- 性能优化（不改变倒影画面）：SSR 不再在每个玻璃像素里做两次 `inverse(mat4)`，改由 `MapNZ._update_glass_camera()` 每帧写入全局相机矩阵 `glass_view_m` / `glass_proj_m`（`project.godot [shader_globals]` 新增 mat4 项），片元直接使用预计算矩阵。

## 2. 反射阳光（新增并保留）
- 全局参数（`project.godot [shader_globals]` + `MapNZ._light()` 动态写入）：
  - `glass_sun_dir`：指向太阳的方向；
  - `glass_sun_color`：太阳光色（正午暖白、黄金时刻橙金）；
  - `glass_sun_power`：白天高、黄金时刻略增、日落后归零、阴天减弱。
- 着色器计算：
  - 半角向量 `hv = normalize(to_cam + glass_sun_dir)`，`ndh = dot(nw, hv)`；
  - 太阳高光核 `pow(ndh, 140–180)` + 宽光泽 `pow(ndh, 9–12)`，以菲涅尔 `(0.32+0.68*fres)` 调制；
  - 写入 `EMISSION`（叠加太阳颜色与宽泛暖/冷光泽），高光核心处略增 alpha 让阳光光斑更亮并触发辉光；
  - 夜间 `glass_sun_power → 0`，无太阳眩光。

## 预览（`docs/previews/environment/glass_reflections/`）
- 镜像倒影：
  - `glass_mirror_noon_cinema.png`：正午影院橱窗映出行道树与街景，同时保留室内红色座椅
  - `glass_mirror_noon_cafe.png`：咖啡馆橱窗白天倒影
  - `glass_mirror_noon_row.png`：整排西侧商铺橱窗倒影
  - `glass_mirror_night_cinema.png`：夜晚影院橱窗的街灯/室内反射
- 阳光反光：
  - `glass_sun_glare_golden_market.png`、`glass_golden_sun_glare_east.png`：黄金时刻整排橱窗暖金色太阳反光
  - `glass_golden_sun_glare_corner.png`：街角超市/商铺阳光光泽
  - `glass_morning_sun_west.png`、`glass_noon_glare_east.png`、`glass_night_east.png`

## 回归测试
TownPhysicsTest 33、BuildGameplayTest 27、AxleTest 24、NZMapTest 42、DeepBuildTest 122、EditorGroundTest 239，全部 PASS。
