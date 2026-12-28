# 光线/阴影/接触阴影/山间第二层雾修复

## 1. 太阳光晕过大
- `shaders/sky.gdshader`：太阳宽光晕项大幅收紧：
  - 由 `0.22*pow(sd,5) + 0.55*pow(sd,28) + 0.50*pow(sd,140) + 0.55*pow(sd,900)` 改为 `0.035*pow(sd,14) + 0.10*pow(sd,62) + 0.22*pow(sd,220) + 0.38*pow(sd,1200)`，保留原有清晰日盘。
- `scripts/MapNZ.gd`：
  - Glow/Bloom 收紧：`glow_intensity .44→.30`、`glow_bloom .045→.026`、`glow_hdr_threshold 1.02→1.12`；
  - 太阳体积雾散射能量：`(1.15+.55*amber+.12*twilight*f)` → `(.95+.34*amber+.08*twilight*f)`，降低太阳周围雾中泛白光团；
  - 丁达尔光柱强度 `.62→.54`（阈值 0.72 不变），保留建筑间光柱但减小太阳附近叠加亮度。
- 夜晚霓虹/路灯发光依然清晰（`night_after_glow_tuning.png`）。

## 2. 阴影闪烁
- **项目渲染设置**（`project.godot`）：
  - 方向光阴影图集 `lights_and_shadows/directional_shadow/size = 8192`（原默认 4096）；
  - `directional_shadow/16_bits = false`（32 位阴影深度，减少精度抖动）；
  - `soft_shadow_filter_quality = 4`；
  - SSAO：`environment/ssao/quality = 3`、`half_size = false`、`blur_passes = 3`，消除半分辨率噪声/闪烁；
  - SSIL：`environment/ssil/quality = 3`、`half_size = false`。
- **太阳阴影视锥与偏置**（`scripts/MapNZ.gd`）：
  - `directional_shadow_max_distance 260→190m`、级联分割 `.08/.22/.48`，提高城镇近景阴影纹素密度；
  - `shadow_bias .12`、`shadow_normal_bias 2.6`（原 0.1 / 2.0），低角度太阳下抑制自阴影抖动/acne；
  - `light_angular_distance .65→.32`（减小软阴影滤波噪声）；
  - `directional_shadow_fade_start = .85`，级联混合保持不变。
- **God rays 后处理去闪烁**：
  - `shaders/god_rays.gdshader` 移除了随时间变化的逐像素抖动（原 `hash(FRAGCOORD+time)` 每帧改变噪声，会造成画面细碎闪烁）；
  - 改为静态空间抖动（固定哈希坐标）并把径向采样步数 24→28，静态帧差分确认画面仅剩树叶/旗帜等主动画元素变化，光柱与地面阴影不再闪烁。

## 3. 建筑底部与地面接触阴影加强
- **SSAO/SSIL 增强**：
  - `ssao_radius 1.2→1.65`、`ssao_intensity 1.8→2.7`、`ssao_power 2.1`、`ssao_light_affect .1→.34`（让接触 AO 在直射阳光下也可见）；
  - `ssil_radius 2.0→2.2`、`ssil_intensity .65→.78`。
- **建筑底脚手绘接触阴影裙边**（`shaders/contact_shadow.gdshader` + `scripts/Quay.gd`）：
  - 对 10 栋主要建筑（coffee、clinic、cinema、record、market、book、post、boat、supply、motor）在运行时生成贴合墙脚的软阴影条；
  - 轮廓取自 shell 网格 `y≤0.55m` 的底部墙体顶点（避免雨棚/阳台/屋顶包围盒把阴影推离墙面），沿四边向外延伸 **1.35m**；
  - **街角修复（2026-12-28）**：旧实现用 4 条独立矩形阴影条，四角互相重叠、透明混合二次加深，在人行道街角出现一块脱节的方形黑块；现改为一条**连续斜接环形裙边**（内边贴墙 u=0、外边扩展 1.35m 且为斜接外角 u=1），相邻两边共享斜接对角边，无重叠、无二次变黑，街角过渡平滑自然；
  - 放置在压过地面/人行道 0.0085m 的高度（世界 y≈0.0735），`cast_shadow=OFF`、透明混合、不写深度；
  - 片元使用 `smoothstep + pow` 柔和衰减、深蓝紫暗色 `#0a0b10` 邻近色和轻微笔触起伏，强度 0.88，随距离 180m 可见；手绘牌面化风格下形成自然接地感；
  - 渲染层级在建筑下、地面之上，不影响碰撞与旧素材。

## 4. 远处山峰第二层雾气随时间“变大/变近” Bug
- **原因**：`shaders/mountain_clouds.gdshader` 的 `cloud_density()` 中，`pd = p + woff`（`woff = cloud_wind * cloud_time * 0.30`，随游戏时间无限累积）同时被用于采样**山体邻近遮罩** `soft_mountain(pd.xz)` 和噪声。随着 `cloud_time` 增大，遮罩相对于固定山体不断滑动，云层范围逐渐脱离山峰并向玩家/城镇方向漂移扩散，看起来像第二层雾越来越大/越来越近。
- **修复**：`soft_mountain(p.xz)` 改用未受风偏移的真实世界坐标，使云区始终锚定在山脉上；`pd = p + woff` 只继续驱动 3D 形状/细节噪声和天气图的风吹演化。
- **不改变原有观感**：`t=0` 时 `woff=0`，与修改前完全一致；之后云层保持同样形态与位置，只是内部云气继续随风飘动。已用模拟 10 小时（`weather_time=36000`）对比验证云团仍紧贴山峰，无扩散/靠近现象（`mountain_cloud_t0.png` / `mountain_cloud_simulated_10h.png`）。

## 预览（`docs/previews/environment/polish_fixes/`）
- `sun_halo_golden_shafts.png`：收紧后的黄金时刻太阳光晕与建筑间丁达尔光柱
- `sun_halo_sunset_lake.png`：日落湖面光晕明显缩小
- `contact_shadow_building_base.png`：咖啡馆底脚接触阴影近景
- `contact_shadow_noon_street.png`：正午主街建筑与地面接触层次
- `contact_shadow_corner_fixed.png` / `contact_shadow_corner_fixed_close.png`：修复后的咖啡馆街角接触阴影（无方形黑块）
- `night_after_glow_tuning.png`：Bloom 收紧后的夜景（霓虹/路灯仍清晰）
- `mountain_cloud_t0.png` / `mountain_cloud_simulated_10h.png`：山间第二层云在模拟 10 小时前后仍锚定山峰

## 回归测试
TownPhysicsTest 33、BuildGameplayTest 27、AxleTest 24、NZMapTest 42、DeepBuildTest 122、EditorGroundTest 239，全部 PASS。
