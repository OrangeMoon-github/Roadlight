# 大气感与丁达尔光柱（Atmosphere & Tyndall Light Shafts）

## 目标
让画面更有空气感：晨昏/清晨低角度阳光穿过街道、建筑间空隙、路灯、树木时，出现可见的丁达尔光柱（体积光/耶稣光），同时保持手绘色调分离风格与夜晚氛围，不洗白白天场景。

## 1. 真实体积雾（Godot Volumetric Fog）
- **环境配置**（`scripts/MapNZ.gd` `_build_environment()`）：
  - `volumetric_fog_length` 3200 → **2800m**，`detail_spread` 1.35 → **1.45**，`anisotropy` 0.62 → **0.74**（更强前向散射，逆光光柱更亮、顺光更柔）。
  - `volumetric_fog_ambient_inject` 0.76 → **0.55**，降低均匀环境填充，让受光光柱与建筑阴影区域的明暗层次更清晰。
  - `volumetric_fog_sky_affect` 0.13 → **0.12**，`volumetric_fog_temporal_reprojection_amount` 0.93 → **0.92**。
  - 项目级体积雾网格（`project.godot`）：已有 `volume_depth=128`，新增 **`volume_size=128`**，提升光柱边缘与近景细节。
- **体积雾密度与光照**（`_light()`）：
  - 基础密度提升到约 0.0005–0.0009（原约 0.00002–0.00004，视觉上从几乎不可见变成柔和空气透视），随晨昏/黄金时刻/湿度 `haze`、暖色 `amber` 增加，并保留 `volumetric_scale` 倍率（默认 1.0）便于整体调节。
  - 方向光体积散射能量：`(1.15 + 0.55*amber + 0.12*twilight*f) * lerp(1.0, 0.55, night_strength)`；黄金时刻/日落显著增强，夜里月光只保留柔和冷色体积光。
  - 体积雾反照率随色温变化：白天 `#f1f6ff` → 黄金时刻暖雾 `#ffe9cf` → 夜晚冷蓝 `#c3d3f2`。
  - 普通远景雾密度同步小幅提升（`fog_density` 约 0.00002–0.00004），增强湖面/远山的空气透视与层次。
  - 夜间路灯/橱窗 OmniLight 体积雾能量从 1.25× 提到 **2.0×**，在薄雾中形成柔和的光晕与体积光锥。

## 2. 屏幕空间丁达尔光柱后处理（`shaders/god_rays.gdshader`）
真实体积雾提供柔和空气感与体积散射；为让“光射过建筑物”的丁达尔现象在城镇里更清晰可读，加入轻量屏幕空间径向亮部散射（经典 god rays）：
- **算法**：
  - 每帧由 `MapNZ._update_god_rays()` 将白天太阳方向投影到屏幕（`sun_uv`），计算相机朝向因子（太阳在视野前方才会启用）与靠近屏幕边缘的淡出。
  - 以当前像素向太阳屏幕位置做 24 步径向采样（带逐像素时域抖动，避免条带）；采样只累积超过阈值的亮部（太阳光晕、明亮天空/云层），乘上沿路径衰减权重。
  - 建筑、雨棚、路灯杆、树木等前景剪影会遮住亮部采样，从而在光柱经过处切出明暗分明的暖色光束。
  - 叠加很轻的角向微尘起伏与时间漂移，让光柱有空气流动感而非静态贴图。
- **强度与时段**：
  - 仅白天太阳在地平线以上启用：`smoothstep(-0.08, 0.04, h)`；
  - 黄金时刻/清晨（`warm`、`twilight`）增强，正午较弱；夜晚完全淡出（0），不改动夜景与星空；
  - 亮度阈值 0.72、强度 0.62、暖色 `ray_color`（正午偏象牙白 `#fff2d8`，晨昏过渡到暖金 `#ffd39a`），并随天气云量 `mood` 衰减（阴天光柱变柔）。
- **合成顺序**：
  - `GodRaysLayer`（CanvasLayer 0，先添加）→ 色调分离 `ToneSeparationLayer`（CanvasLayer 0，后添加）→ HUD（CanvasLayer 1）。
  - 光柱先叠加到 3D 画面上，再统一经过牌面化色调分离滤镜，最后绘制 HUD，保证手绘色块风格一致且界面文字不受影响。
- **可调参数**（`shaders/god_rays.gdshader`）：`threshold`、`intensity`、`reach`（固定步长系数 0.88）、`ray_color`；`MapNZ.gd`：`volumetric_scale`。

## 预览（`docs/previews/environment/atmosphere/`）
- `golden_street_shafts.png`：黄金时刻（16:48）街道望向低太阳，暖色丁达尔光柱穿过建筑间空隙落在人行道与马路
- `golden_intersection_shafts.png`：黄金时刻路口，建筑/路灯/树木剪影切开光柱
- `morning_intersection_shafts.png`：清晨（08:00）路口逆光光柱与柔和空气雾
- `sunset_lake_atmosphere.png`：日落湖面暖雾与空气透视
- `gameplay_morning_08.0_hud.png`、`gameplay_noon_12.0_hud.png`、`gameplay_golden_16.8_hud.png`、`gameplay_night_22.5_hud.png`：游戏内主街常规视角（带 HUD），对比清晨/正午/黄金时刻/夜晚

## 回归测试
TownPhysicsTest 33、BuildGameplayTest 27、AxleTest 24、NZMapTest 42、DeepBuildTest 122、EditorGroundTest 239，全部 PASS。
