# 湖水效果优化：岸线衔接、轻微潮汐与波浪

参考目标：湖水与碎石/草地湖岸自然融合，没有硬切水线或大片死白泡沫；湖面有轻微、缓慢的水位涨落和一层层拍岸的细浪/波纹。

## 1. 湖岸衔接（`shaders/map_water.gdshader`）
- **透明浅水边缘**：水体材质改为 alpha 混合（`blend_mix, depth_draw_always`）：
  - SDF 边界不再硬 `discard`，改为 `smoothstep(0.402,0.465,shore_ch)` 淡出并继续用 `depth` 做软边；
  - 最浅处 `edge_alpha = smoothstep(-0.015, shore_softness, depth)`，瓦卡湖 `shore_softness=0.10m`，仅在贴岸极浅带透出下方 Terrain3D 的碎石/草地岸，随后快速过渡到不透明湖色；不再出现生硬的水线切割。
- **湿沙/卵石浅滩**：浅水区底色从亮沙色改为更深的湿沙色 `wet_sand = sand_color * mix(0.58,0.80,...)`，焦散强度 0.42→0.30，避免浅滩泛白；结合瓦卡湖 SDF 岸带与 Terrain3D 的 shingle/soil 岸层，形成自然湿岸。
- **拍岸泡沫重做**：
  - 泡沫带宽度 0.31→0.25（湖），强度大幅降低，从原来大片白带改为**细窄、断续的蕾丝状泡沫线**；
  - 泡沫纹路由 `foam_w + shore_ch` 边缘 + 移动浪带叠加，并随潮位 `tide` 上下移动；不再有静态粗白边；
  - 湖面零散风斑白沫减半（0.34→0.20、fleck 0.20→0.10），减少脏点感。
- 其他湖（冰川湖/雾湖/镜湖）同样获得岸线软过渡，只是幅度略小；海面保留更宽岸线与潮汐。

## 2. 轻微潮汐涨落
- 新增 uniform：`tide_amp / tide_speed / tide_phase / shore_softness`；
- 水位偏移：
  `tide = amp * (sin(t*speed+phase)*0.72 + sin(t*speed*0.53+phase*1.7+1.3)*0.28)`
  双频缓慢呼吸（约 17s 主周期，叠加约 32s 次周期），避免机械正弦感；
- 每帧水位影响实际水深、透明边缘、浅水色、浪带和泡沫位置，湖岸线随潮汐真实上涨与回落：
  - 瓦卡湖：±0.20m，speed 0.36，phase 0.4
  - 冰川湖：±0.14m，speed 0.42
  - 雾湖：±0.12m，speed 0.45
  - 镜湖：±0.055m，speed 0.50
  - 海面：±0.10m
- 额外 `lap` 拍岸涌浪（0.045m 尺度、三种频率）只作用于近岸 1.4m 以内，水线随小浪前后轻推 3–5cm。

## 3. 波浪效果
- 湖面波谱叠加一条 21m 慢涌浪（振幅 0.050、速度 0.62），并整体提升 13m/8.2m/5.1m/3.25m 波浪振幅约 20–25%；
- 法线梯度贴图权重 0.62/0.40→0.72/0.48、细节 0.20→0.24，波面起伏、阳光反光与云朵倒影更明显；
- 波峰透光归一化阈值 0.085→0.115 匹配新的波高；
- 岸边 `band/band2` 两列拍岸浪带（深度方向 30/15 频率）以 1.9/1.15 rad/s 向岸推进，并随潮位同步移动，配合泡沫蕾丝形成明显但不喧闹的波浪节奏；
- 长波、阵风明暗（gust）和近景毛细波纹保持原有多层结构，远近均有波动。

## 预览
- `docs/previews/environment/lake_water/waka_shore_high.png`
- `docs/previews/environment/lake_water/waka_shore_high_tide_later.png`（相隔约 4 秒，水位/浪带/泡沫位置变化）
- `docs/previews/environment/lake_water/waka_shore_low.png`
- `docs/previews/environment/lake_water/waka_south_shore.png`
- `docs/previews/environment/lake_water/lakeside_overview.png`

## 回归测试
TownPhysicsTest 4、BuildGameplayTest 27、AxleTest 24、NZMapTest 42、DeepBuildTest 122、EditorGroundTest 239，全部 PASS。

## 追加调整：湖水更柔和 + 强化水陆区分
- **水体更柔和**：
  - 阵风斑块对比减半（gust 0.62+0.55+0.28 → 0.74+0.34+0.14），避免湖面一块亮一块暗；
  - 波谱以 23m/14.5m/9m 长涌浪为主，3.5m 以下高频碎波振幅与法线权重削到约 1/3；
  - 法线梯度贴图权重 0.72/0.48→0.46/0.22、高频细节 0.24→0.075、微纹理法线 0.012→0.004；太阳尖锐闪点权重降低，湖面呈宽而柔的波纹与光泽；
  - 去掉湖面零散白沫点（fleck 移除、风斑白沫 0.20→0.06），焦散与水体色块起伏减半。
- **水陆交界更清晰**：
  - 透明过渡带 `shore_softness` 收窄到瓦卡湖 0.045m / 其他湖 0.04–0.042m，水线更利落；
  - 浅滩更快由湿沙切换为清亮松石绿（`eff_depth` 保底 0.38、水体混合阈值 0.78→0.26），不再拖出大片灰沙泥岸；
  - 水线处加深湿卵石色带（`wet_sand` 0.38→0.74），构成深色湿岸线；
  - 新增连续细窄的拍岸泡沫线（rim_line，depth 0–0.09m，低频断续 + 随潮汐移动），清楚分隔水面与草地/碎石岸。
- 新预览：`waka_shore_high.png`、`waka_south_shore.png`、`waka_south_shore_edge.png`、`waka_shore_low.png`

## 参考真实湖岸样式再优化（清透浅水 + 卵石沙滩 + 柔和自然水色）
对照参考图（清澈浅水透出浅色沙石湖床、岸边卵石滩自然过渡、绿青色柔和水面、无夸张白边与碎波）：
- **地形湖岸沙滩**（`docs/design/bake_t3d.py` + 重新烘焙 `t3d_control.bin`）：
  - 湖泊岸带 shingle 权重范围从 0.34–0.64 调整为约 0.43–0.57（岸线两侧约 20–30m 自然宽度）、权重 ×2.7，使浅岸与浅水湖床以碎石/卵石层为主、与草地形成明确自然岸线；
  - shingle 层 tint 从 `(0.82,0.80,0.74)` 调为柔和暖灰沙石 `(1.10,1.03,0.88)`；
  - 重新烘焙的 grass_mask 自动避开更宽的卵石滩，草簇不再长到水里。
- **湖水清透浅水带**（`shaders/map_water.gdshader`）：
  - 新增 `shallow_clear = mix(0.46,1.0,smoothstep(0.03,0.68,depth))` 与边缘 alpha 相乘：水深 0–0.68m 内水体半透明，可直接看到下方 shingle 卵石/沙石湖床（类似参考图浅滩），超过约 0.7m 渐变回不透明湖水；
  - 浅水底色调改为柔和浅沙石色，深水仍保持清澈层次。
- **自然柔和的水色**：
  - 瓦卡湖 `shallow #7eaf9c`、`deep #275d62`、`sand #a9a48f`（绿青色调，替代高饱和青蓝）；冰川湖/雾湖/镜湖同步柔和化；
  - 湖面 `reflection_strength` 降到 0.78–0.82，减少刺眼天空蓝反光；
  - 波纹进一步柔化：梯度贴图权重 0.42/0.15、细节 0.045，保留 23m/14.5m/9m 长涌浪与轻微潮汐。
- **更克制的岸边泡沫**：
  - 岸边泡沫强度约减半、水线泡沫线变为很细的淡奶白蕾丝（0.07+0.15*rim_break），靠卵石滩 + 湿沙 + 清透水体自然区分水陆，不再依赖粗白边。
- 新预览覆盖：
  - `docs/previews/environment/lake_water/waka_shore_high.png`
  - `docs/previews/environment/lake_water/waka_south_shore.png`
  - `docs/previews/environment/lake_water/waka_shore_low.png`

## 第三阶段：真实几何波浪 + 平面场景反射
### 1. 真实波浪起伏（不再用贴图假装波浪）
- **跟随相机的径向细分水面网格**（`MapNZ._make_water_disc_mesh`）：
  - 取代原来的 1×1 巨幅平面，围绕当前相机生成约 3 万个三角形的同心环网格（近处 0.8–5m 间距，远处逐渐变粗到地平线）；
  - 每个水面节点每帧跟随相机 XZ（`_update_water_surface`），波函数按世界坐标采样，因此近处网格足够细以真实表现波长 5.6–23m 的几何起伏。
- **顶点位移真实波浪**（`shaders/map_water.gdshader` vertex）：
  - 8 组方向波叠加（23m/14.5m/9m/5.6m/3.5m/2.2m/1.4m/0.85m），振幅合计约 ±0.3m，真实抬高/压低水面顶点；
  - 近岸浅水（深度 0–1.8m）自动衰减波幅，避免岸边几何穿插；距相机 35m 以内全幅、150m 外几何渐平，靠法线维持远景波动；
  - 潮汐水位直接加在顶点几何上，水线随潮汐与波浪真实推进/后退。
- **解析法线 + 波浪自然明暗**：
  - 片元用同一波场的解析导数计算每像素法线，**完全移除 `wave_grad` 贴图法线、噪声微法线、gust 贴图斑块**；
  - 新增波浪自阴影：沿太阳方向比较 3.2m 外的波高，波峰迎光面/背光面、波谷产生自然明暗（`wave_shadow`），结合法线受光面/波峰高度 `relief`、背光透射 crest 等，全部由真实波场推导；
  - 仅保留极少量解析毛细波项；浅水湖床焦散仍为程序噪声，不参与水面波浪。

### 2. 平面场景反射（草、雪山、云等真实反射）
- 新增半分辨率（约 0.42×视口）平面反射系统（`MapNZ._build_water_reflection / _update_water_surface`）：
  - 独立 `SubViewport` + 镜像 `Camera3D` 沿当前最近湖泊水位镜像主相机，使用与主场景相同的 `Environment` 渲染；
  - 反射相机 `cull_mask` 排除水面自身（水面节点 layer 8）和山间云全屏叠加层（layer 4），因此反射中包含：真实雪山、天空云层、草地、Poly Haven 树林、城镇等地形/物体；
  - 通过反射相机的投影-视图矩阵把水面世界坐标投影到反射纹理，采样 5 点柔化+按真实法线扭曲，形成随波浪晃动的倒影；菲涅尔控制反射比例（上限 0.72、增益 0.86），保留水体绿青色；
  - 波峰/波谷的自然明暗同样调制倒影（`wave_shadow`/`relief`），倒影不会像死板镜面；
  - `tarn_mask` 圆形范围遮罩修复高山镜湖的径向水面范围。
- 反射相机自动在瓦卡湖、冰川湖、雾湖、镜湖之间选择最近水位平面；海面沿用同一水面着色器。
- 性能：反射视口为 0.42×分辨率并 5 点模糊，实测（本机 1280×720）反射约增加 30% 帧耗时（56.6ms vs 39.1ms，受系统负载影响绝对值仅作参考）。

### 新预览（`docs/previews/environment/lake_water/`）
- `waka_shore_high.png`（真实几何波浪 + 雪山/云/岸线倒影）
- `waka_shore_high_waves_later.png`（约 1 秒后：波面与倒影动态变化）
- `waka_south_shore.png`（浅滩透视卵石湖床 + 倒影）
- `waka_shore_low.png`（低视角倒影与波浪起伏）

### 回归测试
TownPhysicsTest 4、BuildGameplayTest 27、AxleTest 24、NZMapTest 42、DeepBuildTest 122、EditorGroundTest 239，全部 PASS。

## 第四阶段：加深湖水颜色 + 浅滩折射/色散 + 白色水线泡沫
针对“湖水偏浅、浅滩缺少色散/折射、水岸衔接处无白沫不易分辨”：
### 1. 湖水颜色加深
- 瓦卡湖配色进一步加深：`shallow #2a6f62`、`deep #072b36`、`sand #888472`，`depth_scale 1.56`；冰川湖/雾湖/镜湖同步加深；
- 水体混合改为 `pow(k,0.78)` 让深水更快进入深色；
- 反射增益降到 0.62、菲涅尔上限 0.58，并对中深水倒影做青绿染色（`mix(vec3(1), vec3(0.66,0.86,0.90), ...)`），避免天空反光把湖水洗白；浅水区额外降低反射强度（`depth_fres 0.40→1.0`）以突出浅滩水体本色；
- 干沙石滩 tint 调为暖砂 `(0.80,0.75,0.62)`，减少苍白刺眼感。

### 2. 浅滩折射 + 色散（`shaders/map_water.gdshader`）
- 新增 `screen_tex`（`hint_screen_texture`）屏幕空间折射：浅水区直接采样水下真实地形/草/卵石；
- 折射方向使用**未衰减的完整解析波浪坡度**（即使浅水法线被压平，折射仍随真实波场晃动），偏移系数 `0.195+0.070*wave_scale`，并叠加程序细波折射；
- **RGB 三通道分别以 0.48 / 1.00 / 1.66 倍偏移采样**，产生真实色散色边（青/蓝/紫外缘），再叠加 `fr_r - fr_b` 的色散强调；
- 水体吸收加强：`exp(-depth * depth_scale * (2.35,0.70,0.45))` + 青绿散射，使浅水呈现清澈玉青色并透出折射卵石，而非苍白泥色；
- 修复了着色器此前反向 `smoothstep(高,低,x)` 未定义问题（`refr_fac`、`disp_w`、`geo_atten`），确保折射与波浪衰减真正生效。

### 3. 白色水线泡沫
- 新增**按真实水深与局部湖床坡度缩放的白色拍岸泡沫带**：
  - 局部坡度越小（极平缓浅滩），深度阈值按比例缩小，使泡沫在空间上保持约 1–2m 宽的清晰白线，而不是铺成大片泛白；
  - 连续亮白水线泡沫 + 断续蕾丝浪花 + 随潮汐/波浪摆动的浪宽；
  - 水线内侧叠加较宽的**深青湿边光晕**（随坡度缩放），与纯白泡沫形成强对比；
  - 泡沫单独抬高 alpha 并加一点自发光，确保在岸线处不被透明过渡或阴影吞掉；
- 旧的大范围 `eff_depth` 泡沫带收窄并减弱，避免整片浅滩发白。

### 预览（`docs/previews/environment/lake_water/`）
- `waka_shore_high.png`（深色湖水 + 倒影 + 连续白沫岸线）
- `waka_south_shore.png`（浅滩色散、白沫与暖砂滩）
- `waka_south_shore_closeup.png`（水线白沫/青色折射/蓝紫色散放大）
- `waka_south_shore_edge.png`
- `waka_shore_low.png`

### 回归测试
TownPhysicsTest 4、BuildGameplayTest 27、AxleTest 24、NZMapTest 42、DeepBuildTest 122、EditorGroundTest 239，全部 PASS。

## 第五阶段：湖水略微提亮、更清透
- 色调小幅回提（避免上一阶段过深）：
  - 瓦卡湖 `shallow #3b897a`、`deep #0d3b48`、`sand #969180`，`depth_scale 1.36`；冰川湖/雾湖同步略提亮；
- 更透明清澈：
  - 水体吸收 `vec3(1.88,0.52,0.33)`（原 2.35/0.70/0.45），青绿散射 0.80→0.64；
  - 折射可视深度从约 2.0m 延长到 2.7m，浅滩水体混合淡出推迟到 0.85–2.30m，水底折射/色散在更深水域仍可见；
  - 浅水反射最低系数 0.40→0.48、菲涅尔上限 0.58→0.63、反射增益 0.62→0.68；
  - 水线湿边光晕减弱（0.84→0.76、颜色略亮），保留白色泡沫对比但整体更轻盈。
- 新预览覆盖 `docs/previews/environment/lake_water/` 的 `waka_shore_high.png`、`waka_south_shore.png`、`waka_south_shore_edge.png`。

### 回归测试
TownPhysicsTest 4、BuildGameplayTest 27、AxleTest 24、NZMapTest 42、DeepBuildTest 122、EditorGroundTest 239，全部 PASS。

## 第六阶段：湖水再提亮一档、更透明
- 配色再提亮：瓦卡湖 `shallow #4c9b8b`、`deep #134a57`、`sand #9e9988`，`depth_scale 1.16`；冰川湖/雾湖 `#59a99b / #175964`、`#56a093 / #15505b`，`depth_scale 1.08`；
- 更透明：
  - 吸收进一步降到 `vec3(1.42,0.38,0.24)`，青绿散射 0.64→0.48，浅水底色叠加 0.13→0.09；
  - 折射可视深度 2.7m→约 **3.5m**，折射混合淡出推迟到 1.15–3.0m（衰减 0.40）；
  - 浅水最低反射 0.48→0.56、菲涅尔上限 0.63→0.66、反射增益 0.68→0.72；
  - 湿边光晕进一步减弱提亮（0.76→0.62，色值 0.58/0.78/0.80）。
- 预览已覆盖 `docs/previews/environment/lake_water/` 的 `waka_shore_high.png`、`waka_south_shore.png`、`waka_south_shore_edge.png`、`waka_shore_low.png`。

### 回归测试
TownPhysicsTest 4、BuildGameplayTest 27、AxleTest 24、NZMapTest 42、DeepBuildTest 122、EditorGroundTest 239，全部 PASS。
