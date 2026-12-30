# 夜景灯光优化（1-4：调色/Glow + 假反弹光 + 地面光池 + 湿路反射）

## 背景
当前没有 SDFGI / VoxelGI / LightmapGI，夜景依赖环境光、月光平行光、约 189 个无阴影 OmniLight、自发光窗/灯和体积雾；缺少间接反弹光，导致灯间过暗、暖光只停留在小范围、树叶被局部灯照成荧光绿、深夜整体过暗、路面缺少反射。

按确认的 1-4 方案完成以下优化（未启用真 GI / 未新增阴影灯，保持手绘风格与性能）：

## 1. 夜间曝光 / 调色 / Glow 动态
`MapNZ._light()` 随 `night_strength` 动态调整：
- 夜间环境光能量 `+0.005 → +0.040`（约 0.21 → 0.245），夜间环境色 `#5268a4@38% → #5d7ab8@48%`，暗部略抬亮并偏柔和蓝紫；
- 月光方向光夜间基础能量 `0.30 → 0.34`；
- 夜间后期：`adjustment_contrast 1.14→1.06`、`adjustment_saturation 1.18→1.10`（减少死黑硬对比）；
- 夜间 Bloom：`glow_intensity .30→.44`、`glow_hdr_threshold 1.12→1.04`、`glow_bloom .026→.048`，让路灯、灯芯、橱窗和玻璃出现柔和光晕。

## 2. 假反弹光（Fake GI）
`MapNZ._build_bounce_lights()` 在夜间灯光收集后生成约 113 个低成本、无阴影、无高光（`light_specular=0`）的暖色补光：
- **建筑/商铺组**：按同一父节点成组的 OmniLight 自动聚类（组内灯距 <22m），在立面/门前生成一个大范围暖色 overflow/spill 补光（range 14–19m、attenuation .85、base energy 0.30–0.57）；
- **独立街灯/道具灯**：对能量 ≤0.95 的小灯（街灯、TownLife 路灯）在更低位置生成一个宽范围补光（range 15m、base energy .26）；
- 全部带 `distance_fade`（44–64m 渐隐）、日间隐藏，仅在 `lamp_fac > 0.01` 时按 smoothstep 淡入，并随 `_light()` 每帧更新亮度；
- 这些补光模拟暖光在街道/立面上的柔和反弹，不产生额外高光和阴影开销。
- 同时降低落叶/针叶/远景 LOD/花坛/草地自定义光照对**非方向局部灯**的响应（叶/针叶/LOD `local_k` 0.40–0.46，草地 0.52），避免路灯下树叶荧光绿；方向光/月光不受影响。

## 3. 地面光池与窗光外溢
- 新增 `shaders/night_light_pool.gdshader`：纯加法混合（`blend_add`）贴地柔光斑，径向平方衰减、无阴影、无深度写入；
- 所有补光对应位置（商铺组 13–16m 光池、街灯 9.5m 光池）合并为一个 `MultiMeshInstance3D`（`NightLightPools`，113 个实例，1 次 draw call），颜色/强度存于实例颜色；
- 光池随 `lamp_fac` 淡入淡出，位于道路/地形上方 0.11m，受深度测试遮挡，不会盖住车辆和建筑；排除在水面反射相机之外，并在白天隐藏。

## 4. 夜间湿路反射
- `shaders/road_current.gdshader` 新增 `night_wet` 参数（仅沥青/铺装 mode 0/1/5 生效，日间 `0` 完全不影响原观感）；
- 夜间由 `MapNZ._light()` 将 `night_wet = night_strength*0.88` 写入所有道路材质；
- 片段中按世界坐标低频 `wash` 噪声生成湿润/积水分布：湿润区域变暗（最多 24%）、粗糙度从 0.62–0.99 降到约 0.14–0.32、metallic/specular 略升（0.04→0.10 / 0.5→0.68）；
- 配合已有环境 SSR 和路灯/补光高光，夜间路面出现柔和倒影与湿漉漉的反光，白天保持干爽哑光。

## 预览
`docs/previews/environment/night_lighting/`
- `compare_street_2130.png` / `compare_street_0030.png`：主街近景（树叶不再荧光绿，地面/橱窗暖光更柔和）
- `compare_avenue_2130.png` / `compare_avenue_0030.png`：大道透视（暖光外溢、地面光池、路缘/路面亮度更平衡）
- `compare_farlod_2130.png`：城镇边缘远景（夜晚草地/建筑不再死黑）
- `compare_lakeside_west_2130.png` / `compare_lakeside_west_0030.png`：湖畔俯瞰（夜间整体能见度提升、远景小镇暖光层次）
- before_*.png / after_*.png 单张保存。

## 性能与测试
- 新增 113 个无阴影低能量补光 + 1 个 MultiMesh（113 个实例）光池；无新增阴影灯、无新增 post-process pass；日间全部隐藏；
- 湿路只增加少量噪声采样，SSR 复用现有环境设置；
- `NZMapTest` 新增断言：夜间补光/地面光池构建，MultiMesh 实例数与补光数一致，夜间 `night_wet` 参数生效，夜间调色/Glow/环境光抬升，日间自动隐藏。
- 全部回归测试：TownPhysicsTest 45、BuildGameplayTest 27、AxleTest 24、NZMapTest 74、DeepBuildTest 122、EditorGroundTest 239、LidoTest 14 全部 PASS。
