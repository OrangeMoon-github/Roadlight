# 昼夜循环（Day-Night Cycle）

## 功能
- 游戏内时间自动推进，形成完整 24 小时昼夜循环（默认 **12 分钟现实时间 = 一天**，1 游戏小时 = 30 秒；可在代码中调整）。
- HUD 右上角新增小型时钟与时段显示（如 `09:13 白昼`、`18:36 黄昏`、`22:30 夜晚`）。
- 视觉包含：清晨/白昼/黄昏（日落）/蓝调夜晚/深夜；太阳→月亮光照切换、星空与月亮、夜晚云/山雾调色、城镇商店与路灯自动亮起。

## 时间推进与接口（`scripts/MapNZ.gd`）
- 新增状态：
  - `day_hour:float=9.0`（初始 09:00，保留原有起始时间）
  - `day_cycle_enabled:bool=true`
  - `day_length:float=720.0`（现实秒/24h）
- `_process(dt)`：窗口模式下按 `day_hour += dt*24.0/day_length` 自动推进；无头测试模式不推进，保持测试确定性。
- 新增接口：
  - `set_time_of_day(hour)`（立即刷新光照）
  - `set_day_cycle_enabled(bool)`
  - `set_day_length(seconds)`
  - `get_clock_text()` / `get_day_phase()`：`清晨 / 白昼 / 黄昏 / 夜晚`
- HUD（`scripts/Hud.gd`）：右上角新增独立小时钟面板（`clock_label`），每帧从 `GameState.map_node.get_clock_text()` 刷新。

## 光照与大气循环（`_light()`）
- **太阳 / 月亮方向与颜色**：
  - 白天：沿用原太阳轨迹、色温（蓝白→暖白→日落橙）与能量（正午约 1.10）。
  - 夜晚：方向平滑切换为月亮方向 `(-0.38,0.58,-0.58)`，方向光变为冷银蓝月光（#a9c1f2，能量约 0.30），并保留阴影。
- **晨昏时段**：
  - 白昼/暖色/暮光因子沿用原有公式；新增 `night_strength = 1-smoothstep(-0.52,-0.06,h)`，延长了蓝调黄昏/黎明过渡（约 18:30–20:00 与 04:00–05:30）。
  - `lamp_fac = 1-smoothstep(-0.02,0.18,h)`：傍晚太阳接近地平线时逐渐点亮城镇灯光，白天熄灭。
- **夜空调色**：
  - 夜空天顶深蓝 `#070d22`，地平线蓝灰；夜晚雾密度降至白天 78%、体积雾 76%；环境光降为冷蓝但保持可读（约 0.205）。
  - 山间 L1 雾：夜晚混合深蓝 `#33466b`，发光强度 0.03→0.012，避免夜晚雾带发亮。
  - 山间 L2 雷马尔云：夜晚云色/暗部/地平线反射全部压暗为 `#6f84aa`/`#26395c`/`#2a3d60`，强度降至 64%，呈月光下的暗蓝云影而非白亮积云。
  - 水面：`sun_dir/sun_color/sun_power` 随太阳/月亮切换，夜里保留 0.22 强度冷色月光高光；平面反射相机共享 Environment，夜间自动倒映星月与暗夜山体。

## 星空与月亮（`shaders/sky.gdshader`）
- 新增 uniform：`night_factor`、`moon_dir`、`moon_tint`。
- **星空**：两层球面哈希星点（细密小星 + 稍大亮星），带随机亮度与轻微闪烁；由 `night_factor` 与仰角渐隐控制，在云层之前绘制（云可遮挡星星）。
- **月亮**：在云层之后绘制，保持手绘清晰圆月：冷银蓝月面 + 轻微月海明暗（由 `cloud_noise` 采样）、紧致柔光晕；不受云边撕裂影响，保证夜空观感干净。

## 夜间城镇与车辆灯光
- 新增 `night_lights` 收集 MapNZ 下全部 `OmniLight3D`（Quay 商铺/室内、汽车工坊、路灯、Tussock/Southfield 路灯与灯具，共 133 个），记录基能量/范围/体积雾能量。
- 夜间统一系数 `lamp_base = lerp(0.04, 5.4, lamp_fac)`：
  - 白天灯光几乎熄灭（4%），不抢日光；
  - 黄昏/夜晚平滑升到 5.4×，并提升体积雾能量；
  - 低能量小路灯（≤0.95、范围≤7m，如街边双头灯）夜间额外 ×1.25 并且照明范围扩到 1.85×，暖光能铺到马路上，路面/人行道出现暖光光池。
- 霓虹招牌、橱窗、灯箱沿用原有 emissive/自发光材质，在暗夜与辉光（Glow）下自然成为视觉焦点。
- 车辆前灯仍由玩家 `L` 键控制（`VehicleController.headlights`），夜间可自行开启；HUD 状态栏继续显示灯亮/灯灭。

## 预览（`docs/previews/environment/day_night/`）
- `lake_sunrise_06.2.png`（清晨粉紫天色）
- `lake_noon_12.0.png`（正午，保持原有白天观感）
- `lake_sunset_17.8.png`（日落暖橙与日盘倒影）
- `lake_dusk_18.8.png`（暮色/初星）
- `lake_night_22.5.png`、`lake_night_22.5_fair_clouds.png`（星夜与暗蓝山云）
- `night_moon_stars_clear.png`（晴夜圆月、星野）
- `lake_night_22.8_meadow.png`（夜间草甸/湖面）
- `town_dusk_18.6_hud.png`（黄昏 18:36、暖灯初上、HUD 时钟）
- `town_night_22.5_hud.png`（夜晚 22:30、街灯暖光、橱窗与霓虹、HUD 时钟）

## 回归测试
TownPhysicsTest 33、BuildGameplayTest 27、AxleTest 24、NZMapTest 42、DeepBuildTest 122、EditorGroundTest 239，全部 PASS。
