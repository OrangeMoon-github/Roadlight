# 夜景真实感 A 方案（局部阴影 + 建筑溢光 + 湿路 PBR + 氛围）

对标参考图（写实夜间街道）实施的 A 方案，不启用真正的全局光照（SDFGI/VoxelGI/LightmapGI 均未开启），在保持手绘 PBR 风格和可控性能预算的前提下，重点补足：真实局部阴影、建筑立面明暗层次与窗光溢出、湿沥青微表面反光、灯具柔和光晕与氛围。

## 1. 关键局部灯真实阴影
- `_collect_night_lights()` 同时收集 `shadow_candidates`：能量 ≤0.95、范围 ≤8m、非室内的街灯/道具灯（111 盏候选）；
- 统一设置双抛物面 Omni shadow（`omni_shadow_mode=0`）、bias 0.055 / normal_bias 1.4 / blur 1.35 / opacity 0.86；
- `_update_local_shadows()` 按相机位置动态选择：
  - 最近 **4 盏**街灯（38m 内）开启 Omni 阴影；
  - 最近 **2 个**橱窗溢光 SpotLight（30m 内）开启阴影，让雨棚/柱/窗台在立面和人行道上投影；
  - 相机移动 >6m 或昼夜淡入变化时更新，白天全部关闭；
- 阴影只作用于所选灯的局部直接光，不影响太阳/月亮 4 级联阴影；实测局部阴影开销约 1–2ms/帧。

## 2. 灯光重排：从“均匀补亮”改回有方向、有层次
- **建筑组（16 组商铺）**：
  - 保留一个低能量暖色立面反弹补光（energy 0.09–0.21、range 10–13.5m、attenuation 1.30、range 缩短），不再把整栋立面平铺提亮；
  - 新增 16 个**定向窗光溢光 SpotLight**：位于底层窗带平均位置（y≈2.5m+），向下 68° 锥角、range 9.5–12.5m、energy 0.86–1.14、warm 色、`light_specular=0.25`、volume fog 0.16；
  - 建筑原有 OmniLight 夜间分层：底层灯 ×0.80，上层（世界高度 >4.6m）灯 ×0.24，形成“底层暖、上层冷暗”的立面渐变；
- **街灯/道具灯**：独立补光能量 0.26→0.11、range 15→11.5m、attenuation 1.15，保留 113 个地面光池（1 个 MultiMesh）但更克制；
- 新增 97 个**路灯柔光晕**（`NightLampHalos`，单个加法 billboard MultiMesh + `shaders/night_lamp_halo.gdshader`）：3.1m/2.1m 暖琥珀色柔光斑，微微推向相机避免被灯罩切开；白天隐藏，随 `lamp_fac` 淡入；
- 树叶/针叶/远景 LOD/花坛对局部灯进一步收敛并向暖色偏移（leaf local_k 0.40、暖色 tint `(1.10,0.88,0.58)` 等），避免路灯下荧光绿。

## 3. 建筑与橱窗材质夜间升级
- `quay.gdshader` 新增 `night_wet`：夜间砖石/石材/铺装/金属饰条粗糙度降低、朝上的窗台/檐口更亮滑，墙面底部与斑块有湿润变暗，白天为 0 完全不变；
- `quay_glass.gdshader` 新增 `night`：夜间玻璃叠加柔和暖色店铺/路灯反射（边缘更强），配合已有 SSR；
- `Quay.gd` 暴露 `quay_panes` 材质，MapNZ `_light()` 每帧驱动 `quay_finish.night_wet` 与 `quay_panes.night`；
- 夜间调色保持柔和：contrast 1.07、saturation 1.11、glow .42 / hdr .045 / bloom .046、ambient .245。

## 4. 湿沥青 PBR（`road_current.gdshader`）
- 夜间 `night_wet`（0.88×night_strength，仅沥青 mode 0/1/5）启用两层湿润：
  - 均匀潮湿膜 + 局部浅积水（puddle smoothstep 0.34–0.70）；
  - 粗糙度：湿膜 0.38+0.12×micro，积水 0.16+0.08×(1-puddle)；metallic 0.07、specular 0.56；
  - 新增 `wet_bump()` 细颗粒骨料高度（3 组 wash 叠加）并用有限差分生成湿路面微法线（随屏幕像素足迹衰减防闪烁），把路灯光/SSR 反射打碎成细碎光点；
  - 积水变暗 22–34%，SSR 负责路灯/橱窗倒影；白天 `night_wet=0` 不执行这些采样，原干爽观感不变。

## 预览
`docs/previews/environment/night_lighting_plan_a/`
- `compare_avenue_2130.png` / `compare_avenue_0030.png`：大道主视角（光晕、湿路微反光、树影/灯影、建筑立面层次）
- `compare_street_2130.png`：主街近景（树叶去荧光、橱窗暖光与立面渐变）
- `compare_farlod_2130.png`、`compare_lakeside_west_0030.png`：远景夜景
- `avenue_arch_2130.png`：拱门与沿街建筑立面（底层暖光、上层暗冷、光晕）
- `after_*.png`：Plan A 最终单张

## 已知边界
- 仍是手绘 PBR 风格：建筑几何、砖石纹理、树叶卡片和橱窗陈设的写实度达不到参考图的照片级（属于 C 方案资产精度）；
- 未启用 SDFGI / VoxelGI / LightmapGI；间接光仍是假补光 + 溢光 + 光池 + Glow；如需要可继续做 SDFGI 开关实验对比性能。

## 测试
- `NZMapTest` 新增 5 条 A 方案断言：橱窗溢光 SpotLight 构建、路灯柔光晕 MultiMesh、局部阴影数量不超过预算、夜间建筑 wet/night uniform 驱动、白天局部阴影与光晕关闭；
- 全部回归通过：TownPhysicsTest 45、BuildGameplayTest 27、AxleTest 24、NZMapTest 79、DeepBuildTest 122、EditorGroundTest 239、LidoTest 14。

## 第二轮反馈修正（暗部/亮部对比、建筑去均匀、草地压暗、月夜天空）
针对“暗部不够暗、亮部不够亮、建筑全身一样亮、草地过亮、夜空死黑没有月光”的反馈，在 A 方案基础上做了以下重平衡：

### 更暗的暗部 + 更亮的高光
- 夜间环境光能量 `0.245 → 0.13`，环境色改为更深的蓝 `#45639f`；
- 月光方向光能量 `0.36 → 0.28`，月光方向从 `(-0.38,0.58,-0.58)` 降低到 `(-0.22,0.36,-0.68)`（仰角约 26°）：月光更可见、长月影更明显，同时减少月光对草地的均匀直射；
- 路灯基础倍率 `5.4 → 6.0`，小街灯倍率 `1.25 → 1.35`；橱窗溢光 SpotLight 能量 `0.72+0.07n → 0.96+0.09n`；建筑组补光降至 `0.038–0.086`、范围 7.6–10.4m、衰减 1.55；
- 地面光池强度 ×1.25、路灯光晕 alpha `0.26 → 0.40`、体积雾环境注入夜间 `0.55 → 0.34`；
- 夜间 Glow `intensity 0.42→0.52`、`hdr_threshold 1.045→1.02`、`bloom 0.046→0.055`；对比度 `1.07 → 1.18`、饱和度 `1.11 → 1.14`；
- 橱窗：`quay.gdshader` 夜间亮发光件 ×1.30；`lido_window.gdshader` 室内暖光核心 `vec3(1.49,.934,.52) → vec3(1.78,1.12,.62)`；`quay_glass` 暖色反射保留。

### 建筑不再全身均匀发光
- 根因是 `quay.gdshader` 里恒定的“天空反弹自发光”`vec3(.092,.096,.118)*grain` 在夜间把所有墙面平铺打亮；
- 新增 `night` uniform（由 `_light()` 驱动 `night_strength`）：夜间该自发光缩到白天的 **9%**，仅保留真正发光的窗/招牌/灯箱（并略增亮）；
- 建筑原有 OmniLight 夜间进一步分层：底层窗灯 ×0.34、上层窗灯 ×0.055；建筑组补光范围缩短、能量压低，不再把整栋立面均匀照亮；
- 结果：一楼底商/橱窗暖亮，二楼以上墙面回到深蓝冷暗，只靠月光/环境光保留轮廓，窗洞保持暖光对比。预览见 `avenue_arch` / `street2_2130` 对比。

### 草地、树叶不再过亮
- 新增全局着色器参数 `night_amount`（`project.godot [shader_globals]` + `_light()` 每帧 `RenderingServer.global_shader_parameter_set`）；
- `grass.gdshader`、`grass_card.gdshader`、`deciduous_leaf`、`fir_needle`、`deciduous_tree_lod`、`planter_foliage`、`ground.gdshader` 在 ALBEDO 上乘夜间冷暗 tint：`mix(vec3(1.0), vec3(0.58,0.70,0.84), night_amount*0.72)`，让草地/树叶在月光下呈深蓝绿而不是亮绿；局部路灯光仍能暖色提亮近灯处；
- `terrain_cloud_shadow.gdshader` 新增 `night_dark`：夜间给 Terrain3D 地形/草地底面叠加 30% 深海军蓝压暗（白天为 0，仅云影；夜间云影关闭时仍保留地形夜色），Farlod / Lakeside 俯瞰草地明显沉下去；
- 湖面（`map_water.gdshader`）夜间水体反照率乘 `(0.30,0.40,0.58)`、反射发光 ×0.58，深层湖水回到暗海军蓝；注：截图冻结 `MapNZ._process` 时需手动刷新 `_update_water_surface()` 才能看到正确夜间平面反射（实时游戏每帧自动刷新）。

### 夜空反应月光
- 夜空底色：zenith 夜间 `#101f42`、horizon 夜间 `#2c426e`、云层基色夜间 `#4a6294`（不再是 `#070d22` 死黑）；
- 月亮从画面外（原仰角 40°）降到约 26°，常见街道机位可见；月盘放大/增亮（disc ×2.5），增加宽域+中域+紧凑月晕；
- 天空云层着色器夜间把主光方向从太阳切换为 **moon_dir**（`ldir = normalize(mix(sun, moon_dir, night_factor))`），云层得到冷蓝月光直射 + 月光环境填充（`moon_tint` 环境项），云顶/云缘有银蓝色月光反射，不再只是黑剪影；
- 月球/云层光在 `_light()` 中与 `sun_tint`、`moon_tint`、`night_factor` 同步。

### 预览与测试
- 新对比预览：`docs/previews/environment/night_lighting_contrast/`
  - `compare_avenue_2130.png`、`compare_avenue_0030.png`
  - `compare_street_2130.png`、`compare_street2_2130.png`（拱门建筑立面）
  - `compare_farlod_2130.png`、`compare_lakeside_west_0030.png`
- `NZMapTest` 更新夜间断言：更暗环境光(<0.17)、更高对比(>1.12)、更强 Glow(>0.45)、`quay_finish.night` 夜间自发光压暗参数生效；
- 全量测试通过：TownPhysicsTest 45、BuildGameplayTest 27、AxleTest 24、NZMapTest 79、DeepBuildTest 122、EditorGroundTest 239、LidoTest 14。


## 第三轮：加强月光对草地和屋顶的效果
在上一轮“暗部更暗/亮部更亮”的基础上，让月光在草地和建筑屋面上有明确、可读的冷银蓝表现，同时不把街道/人行道整体洗蓝。

### 草地月光
- `grass.gdshader` / `grass_card.gdshader` 的 `light()` 新增 `moon_k = LIGHT_IS_DIRECTIONAL ? night_amount : 0`：
  - 方向光（夜间即月光）直射漫反射 ×(1 + 0.60×moon_k)，逆光/透光项 ×(1 + 0.95×moon_k)；
  - 叶尖/逆光色从白天暖金 `vec3(1.10,1.06,0.68)` 切到夜间冷银蓝 `vec3(0.66,0.86,1.58)`，并新增银蓝叶尖高光项；
  - 镜面叶尖闪光 ×(1 + 1.75×moon_k) 并换冷银蓝 tint；
  - 草地反照率夜间冷暗 tint 从 `(0.58,0.70,0.84)@0.72` 微调为 `(0.56,0.70,0.90)@0.66`，保持夜间暗度但更偏冷蓝，使月光高光跳出来；
  - 远景草地卡片（grass_card）月光增益约为近景草叶的 55%（避免远处卡片出现大片浅蓝斑块）。
- Terrain3D 地形上的草坪底面：`terrain_cloud_shadow.gdshader` 夜间压暗 alpha `0.30 → 0.24`，让草地底面保留月光层次；`ground.gdshader` 等同样受全局 `night_amount` 影响。
- 预览：`after_grass_low_2130.png`（近景路边草地叶尖冷银蓝月光）与 `compare_farlod_2130.png`（远景草甸月光斑驳）。

### 屋顶月光
- `quay.gdshader` 新增三个由 `MapNZ._light()` 驱动的 uniform：
  - `moon_amount`（夜间 0→1）、`moon_dir`（真实月亮方向）、`moon_tint`（冷银蓝）；
  - 顶点新增 `world_pos` / `world_n` 世界空间位置与法线。
- 片元中**仅屋面/屋面收边/金属屋面材质**（finish_id 4/7/10/12/15/1/16）叠加强月光项，墙体、铺装、自发光面板几乎不受影响（权重仅 0.025/0，避免整个人行道和街道被洗成白蓝）：
  - **sky_moon**：背月坡面也受月光天空洗亮（冷蓝漫射膜）；
  - **wash_w**：沿真实月光方向的冷蓝漫射；
  - **rim_w**：掠射角轮廓光（月光勾边）；
  - **moon_glint**：视线反射对准月亮时的宽/紧高光（pow 8 / pow 64）；
  - **broad_sheen**：独立于深色屋面漆面的冷银蓝薄膜反光；
  - 潮湿屋面（`wet`）进一步放大高光，和夜雨/湿路氛围一致；
  - 这些项先累加到 `moon_extra`，最终与基础 `EMISSION` 相加（修复了中途测试时被后续 EMISSION 赋值覆盖导致屋顶无效果的 bug）。
- 月光方向光能量 `0.28 → 0.29`、颜色夜间向 `#b6caf8` 偏移（从 `#b4c9f5` 微升至 `#b6caf8` 避免路面过曝）；屋顶月光由方向光漫反射 + 上述屋面冷银蓝项共同构成。
- 预览：`compare_roof_2130.png`（砖楼斜屋顶由死黑变为冷蓝银屋面）、`compare_street2_2130.png`、`compare_avenue_2130.png`、`compare_farlod_2130.png`（联排屋顶/镇上屋顶月光）。

### 预览与测试
- 新对比预览：`docs/previews/environment/night_lighting_moonlight/`
  - `compare_avenue_2130.png`、`compare_street2_2130.png`、`compare_street_2130.png`
  - `compare_roof_2130.png`、`compare_farlod_2130.png`
  - `after_grass_low_2130.png`（低机位草叶月光）
- `NZMapTest` 新增断言：`quay_finish.moon_amount > 0.5` 且 `moon_dir` 绑定，夜间屋顶月光参数生效；
- 全量测试：TownPhysicsTest 45、BuildGameplayTest 27、AxleTest 24、NZMapTest 80、DeepBuildTest 122、EditorGroundTest 239、LidoTest 14。

## 第四轮：全城镇夜间地面雾 + 门窗暖光外溢加强

### 全城镇夜间雾气
- **修复原有错误坐标**：原 `_build_ground_fog()` 中 Tussock / Southfield 的雾体积中心用了 `t.x + 150`，而 TownBuilder 的真实主街锚点是 `main_x / main_z`，两道雾走廊实际偏到城东约 150m 的野地，因此玩家此前只在最初的 Lakeside 看到有效夜雾；
- **重写雾体积生成**：
  - 保留并修正原有街道走廊（Lakeside 主街+横街+侧街、Tussock 主街/横街、Southfield 主街/横街），密度 `0.22 → 0.12`；
  - 新增 8 个城镇/街区大范围雾毯（低密度叠加，避免主街过浓）：
    - `WestDistrictBlanket`（涵盖整个西侧新街区）d=0.078
    - `LidoTerrace` d=0.085、`RivaPort` d=0.095、`BorgoOldTown` d=0.090、`BorgoSouth` d=0.090
    - `LakesideEast`（Lakeside/Quay/LidoInn 核心）d=0.080
    - `TussockTown` d=0.12、`SouthfieldTown` d=0.12（中心改到真实 `main_x/main_z`）
  - 共 18 个 `FogVolume`，白天隐藏，夜间按原时间窗（约 22:30 起淡入、00:00-06:00 全量、08:30 后消失）由 `_light()` 统一驱动 amount/drift/wind；
  - 每个体积的垂直范围根据其范围内地形高度采样结果自动计算（`bottom = min_h - 3m`，高度 = `max_h - min_h + 26m`）。
- **雾着色器按地形贴合**：`ground_fog.gdshader` 新增 `height_tex` + `map_rect`，在 `fog()` 中按世界坐标采样高度场得到真实 `base_y`（越界回退 `ground_y`），雾从真实地面向上按 `height_falloff=2.6` 指数沉降；Lido 坡地、Riva 港口、Borgo 老城高低落差不再让雾漂浮或陷入地下。
- 预览：`docs/previews/environment/night_fog_windows/`
  - `lakeside_avenue_0030.png`、`lakeside_street2_0030.png`
  - `lido_lane_0030.png`、`borgo_court_0030.png`、`riva_0030.png`
  - `tussock_main_0030.png`、`southfield_main_0030.png`

### 房屋亮光门窗对周围环境的光照影响加强
- **底商/商铺组（16 组）**：
  - `BounceSpill` 暖色溢光从建筑均值高度移到**底层窗带高度**（`low_pos.y - 0.45m`），能量 `0.038–0.086 → 0.15–0.282`，范围 `7.6–10.4m → 10.5–15m`，衰减 `1.55 → 1.28`，体积雾能量 `0.04 → 0.08`，让门窗附近墙面、遮阳棚、门框和人行道被暖光洗亮；
  - 向下的 `WindowSpill` SpotLight：能量 `0.96–1.50 → 1.25–1.91`，范围 `9.5–12.5m → 11.0–14.5m`，角度 `68° → 73°`，衰减 `1.15 → 1.05`，角度衰减 `0.75 → 0.68`，体积雾能量 `0.20 → 0.28`，照亮更多人行道并在夜雾中形成暖光散射；
  - 对应地面光池尺寸 `12–14.6m → 14–16.8m`，alpha `0.38 → 0.46`。
- **全街区住宅窗光溢出**：遍历 `SouthernQuay` 下 274 个带 `shell` 的住宅/街区建筑节点，以 24m 网格聚类（避开已有商铺组中心 13m 范围），最多生成 **72 个 `HouseSpill` 暖光 OmniLight** + 对应地面光池：
  - 位置在建筑群中心、地面以上约 1.4m；range 11–14.5m、energy 0.16–0.30、attenuation 1.32、无高光/无阴影、体积雾能量 0.16，让 Lido/Riva/Borgo 及各处住宅的亮窗对邻近墙面、庭院、街道和雾气产生可见暖光；
  - 光池 11–15m、alpha 0.40，合并进同一个 `NightLightPools` MultiMesh（现共 185 个光池、1 次 draw call）。
- 仍保持阴影预算不变：最近 4 盏街灯 Omni + 最近 2 个橱窗溢光 SpotLight 开启阴影，HouseSpill 不开阴影。

### 测试
- `NZMapTest` 新增断言：夜雾体积覆盖 Tussock/Southfield/Lido/Borgo/Riva 且绑定地形高度纹理；住宅窗光溢出 ≥40 个、补光总数 >150、光池数与补光数一致、橱窗溢光强度已加强；
- 全量测试：TownPhysicsTest 45、BuildGameplayTest 27、AxleTest 24、NZMapTest 83、DeepBuildTest 122、EditorGroundTest 239、LidoTest 14。

## 第五轮：树冠透光/缝隙光与月光照雾

### 树叶透光与缝隙光
- 新增全局着色器参数（`project.godot [shader_globals]`，由 `MapNZ._light()` 每帧驱动）：
  - `night_moon_dir`（月亮方向）、`night_moon_color`（冷银蓝月光填充）、`night_sky_color`（月夜天光填充）；
- `deciduous_leaf.gdshader`、`fir_needle.gdshader`、`deciduous_tree_lod.gdshader`、`planter_foliage.gdshader` 同步升级：
  1. **树冠透光填充**（fragment `EMISSION`）：用球状树冠法线换算世界法线，取月光 wrap（`dot(n, moon_dir)*0.5+0.5`）与天光向上因子，乘叶片明暗/纹素变化（`wash` / `tx.g`）形成轻微透光填充；填充强度收敛到 `0.62×`，颜色为低饱和冷银蓝（`(0.21,0.27,0.39)` + 天光 `(0.07,0.10,0.15)`），避免树冠死黑同时不泛青发光；
  2. **方向光穿透树冠**：不再直接用 `ATTENUATION` 全遮断，改为 `mix(mix(0.10,0.26,night), 1.0, ATTENUATION)`（针叶/花坛 0.12–0.28）：阳光/月光下被树冠遮挡的叶片仍收到约 26% 的透射光；局部路灯仍完全按阴影/遮挡衰减（`ATTENUATION`），避免灯穿树；
  3. **逆光与缝隙透射**：叶片逆光（`through`）在夜间切为冷银蓝并适度增强；新增按叶片亮部/薄部（`wash` gap mask）加权的缝隙透射项，让叶簇薄处与叶片缝隙接住月光；
  4. **远景 LOD/针叶/花坛** 同步获得相同填充、透射与逆光，近远景过渡不断层。
- 白天保留原有阳光背光/透射模型，仅阴影中增加很弱的透光（0.10），不改变晴天观感；夜间树下不再是纯黑剪影。

### 月光照亮雾气 + 月光树缝光柱
- `ground_fog.gdshader` 新增 `moon_glow` 与 `moon_tint`：
  - `EMISSION = fog_tint*self_glow*... + moon_tint * moon_glow * amount * moon_layer * edge`，其中 `moon_layer` 以贴地 `hug` 雾层为主、`settle` 为辅并乘以 `wisp` 噪声，使低处薄雾被月光染成冷蓝银色；
  - `MapNZ._light()` 每帧给全部 18 个地面雾材质写入 `moon_glow = night_strength² × (0.55+0.45×moon_up) × 0.032` 与冷蓝 `moon_tint=#9fb9e8`；
- 夜间**全局体积雾**增强月光方向散射：
  - `sun.light_volumetric_fog_energy` 夜间系数 `0.55 → 1.12`（月光穿过雾气产生体积散射光晕/光柱）；
  - `env.volumetric_fog_density` 夜间系数 `0.85 → 0.96`；
- **夜间月光缝隙光柱**（`_update_god_rays()` + `god_rays.gdshader`）：
  - `_light()` 设置 `moon_toward_dir`、`moon_godray_strength = 0.24 × night_strength × moon_up × mood`；
  - 夜间无日光光柱时自动切换到月亮作为径向光源：`threshold=0.44`、`intensity=0.34`、`ray_color=#b8d0ff`，关闭云隙项；
  - 屏幕空间径向亮部散射会被树冠/叶片镂空/建筑剪影遮挡，因此在树冠缝隙、邻近树之间和屋檐间形成月光光柱；白天逻辑不变。

### 预览与测试
- 新预览：`docs/previews/environment/night_trees_moonfog/`
  - `compare_street2_0030.png`（原死黑树冠 + 弱雾 → 透光树冠 + 月照夜雾）
  - `compare_avenue_0030.png`、`compare_street2_2130.png`
  - `avenue_0030.png`、`street2_0030.png`、`farlod_0030.png`、`grass_low_0030.png`、`street2_2130.png`
- `NZMapTest` 新增断言：夜间地面雾 `moon_glow > 0.015`、月光体积雾能量 >0.9、月光缝隙光柱强度 >0.05；
- 全量测试：TownPhysicsTest 45、BuildGameplayTest 27、AxleTest 24、NZMapTest 84、DeepBuildTest 122、EditorGroundTest 239、LidoTest 14。

## 第六轮：夜晚建筑阴影面深蓝填充（避免死黑）

### 思路
不直接大幅提高全局环境光（会连带把草地、路面、远山整体提亮），而是给建筑材质增加**仅在夜间生效的深蓝天空半球填充**，让未被月光或路灯直接照到的墙面/屋面呈现深海军蓝，而不是死黑；被灯光照亮的面仍由直接光主导。

### 实现
1. **Quay / Lido / Riva / Borgo 建筑（`quay.gdshader` 共用材质）**
   - 利用已有的 `world_n` 世界法线、`local.y` 高度与 `night`（夜间强度）在最终 `EMISSION` 上叠加 `blue_sky_fill`：
     - 基础深蓝线性色 `vec3(0.0048, 0.0105, 0.0270)`；
     - 按法线朝上程度 `mix(0.62,1.05,up)` 与高度 `0.72+0.28*smoothstep(0,6.5,local.y)` 渐变（屋顶更亮、墙脚更暗）；
     - 自发光窗/招牌/灯箱 finish（2/9/11/22）只给 14% 权重，避免窗户泛蓝；
     - 白天 `night=0` 完全关闭。
   - 强度经过实拍校正：首版 `vec3(0.020,0.044,0.108)` 过蓝，最终降到约 1/4。
2. **Tussock / Southfield / TownArch 建筑（`PaintedBuilding.gd` 的 StandardMaterial3D 缓存）**
   - 新增 `apply_night_fill(amount)` / `night_fill_active()`：
     - 夜间给所有缓存的墙面/屋面/木板/石材/金属 StandardMaterial 打开 `emission_enabled`，`emission=#1e3566`、`emission_energy_multiplier=0.15×night_amount`；
     - `night_amount` 由 `MapNZ._light()` 每帧驱动（含 mood 衰减），变化 <0.004 时跳过批量写入；
     - 白天关闭 emission，不影响日景。
3. **保留现有层次**
   - 建筑底层橱窗暖光、屋顶月光冷银蓝反光、上层压暗逻辑不变；深蓝填充只负责把“无光暗面”从近黑提到深海军蓝；
   - 夜空、草地、道路材质不参与该填充，避免整体泛蓝或暗部被洗亮。

### 预览与测试
- 新预览：`docs/previews/environment/night_blue_shadows/`
  - `compare_street2_2130.png`（同一机位：阴影墙面由近黑变深蓝）
  - `street2_2130.png`、`avenue_2130.png`、`borgo_court_2130.png`、`southfield_2130.png`
- `NZMapTest` 新增断言：夜间 PaintedBuilding 深蓝填充处于激活状态；恢复到白天后自动关闭；
- 全量测试：TownPhysicsTest 45、BuildGameplayTest 27、AxleTest 24、NZMapTest 86、DeepBuildTest 122、EditorGroundTest 239、LidoTest 14。

## 第七轮：新城区/新城镇灯光偏弱原因修复

排查发现并修复了以下问题：

### 1. TownLife 7.5m 路灯漏掉夜间增强分支
- 原条件 `be<=0.95 and br<=7.0` 把 Tussock/Southfield 的 `TownLife.lamp_post()` 路灯（energy 0.85, range 7.5, attenuation 1.35）全部漏掉，共 20 盏；
- 放宽为 `be<=1.0 and br<=8.0`，并统一夜间目标：
  - 范围 `min(br×1.85, 12.5m)`（原 7.5m → 12.5m，旧 Quay 5.8m 仍约 10.7m）；
  - 衰减向 `min(原衰减, 1.05)` 收敛（TownLife 1.35 → 1.05），消除“衰减太快”；
  - 体积雾能量取 `max(1.6, 原值×2)`，TownLife 默认 1.0 → 2.0；
  - 实测 20 盏路灯：范围 12.5m、能量 5.2→6.8、衰减 1.05，照明/地面光池恢复到旧城区水平。

### 2. 楼层判断用世界 y 导致丘陵新区误判
- `_collect_night_lights()` 为每盏灯记录：原始衰减 `rec[5]`、相对地形高度 `rec[6] = global_y - height_at(x,z)`；
- `_light()` 的上层压暗改用 `rel_h <= 4.6` 判断，而不是世界 y；
- 结果：
  - Riva 高坡上的 `Solarium`（世界 y≈7.1，但离地约 3.9m）从被误压到 0.39 → 恢复为 **2.4**；
  - Borgo 低洼老城搬运的原型灯（coffee/cinema 等）上层灯（离地 6.6m）恢复按上层 0.055 压暗、底层灯按 0.34，不再上下颠倒。

### 3. 长排/单灯高能灯组被跳过补光
- `_build_bounce_lights()` 原逻辑：父节点组 `spread>=22m` 或单灯且 raw_e>0.95 直接跳过（如 Solarium、长排灯组）；
- 新增长排/单灯高能灯兜底：对彼此相距 >7m 的局部簇生成 `BounceSpillW` 暖色立面补光 + `WindowSpillW` 向下溢光 SpotLight + 地面光池（受 `spill_lights<56` 保护）；
- 结果：`spill_lights` 16 → 17，Solarium 与宽排灯组获得完整的门窗溢光/光池。

### 4. HouseSpill 覆盖与强度提升
- 覆盖上限 72 → **140**（24m 网格，排除已有商铺中心 13m），实际生成 62→**102** 个住宅门窗外溢补光；
- 单灯参数：能量 `0.16–0.30 → 0.24–0.46`，范围 `11–14.5 → 12–16.5m`，衰减 `1.32 → 1.22`，体积雾 `0.16 → 0.22`；
- 对应地面光池 `11–15m/alpha .40 → 12.5–16.5m/alpha .44`；
- 总补光/光池数：113/185 → **216** 个（单 MultiMesh 仍 1 次 draw call），仍全部无阴影并带距离衰减。

### 预览与测试
- 预览：`docs/previews/environment/night_light_fix/`
  - `compare_tussock_main_0030.png`、`compare_southfield_main_0030.png`（街灯照明与雾中光锥明显恢复）
  - `compare_lido_lane_0030.png`、`compare_borgo_court_0030.png`
  - `riva_0030.png`、`tussock_main_0030.png`、`southfield_main_0030.png`、`lido_lane_0030.png`、`borgo_court_0030.png`
- `NZMapTest` 新增断言：TownLife 7.5m 路灯获得夜间范围/能量/衰减增强；丘陵高能灯 Solarium 按相对地形高度正确分类；被跳过的单灯/宽排灯获得溢光（spill_lights>=17）；HouseSpill 覆盖 >=80；
- 全量测试：TownPhysicsTest 45、BuildGameplayTest 27、AxleTest 24、NZMapTest 88、DeepBuildTest 122、EditorGroundTest 239、LidoTest 14。

## 第八轮：补齐缺少真实光源的灯罩站点

### 原因
- `Quay.gd` 每个站点按 `spec.batches` 生成网格；`lampglass`/`wick` 使用共享发光材质 `lamp_glass_mat` / `lamp_wick_mat`，所有灯罩/灯芯夜间都会**看起来发光**；
- 但很多新城区/新城镇站点的 `district.json` 里只有 `lampglass`/`wick` 批次，**没有 `lights` 数组**，例如：
  - `LanternRow2`、`LanternRow3`、`LanternRow5`
  - `SolariaGarden`
  - `boulevard37/90/196/249`、`ViaWaka`
  - Lido/Riva 的 `villa8–13`、`residence11/32`、`PortLife0`、`DeckKiosk`、`Alba`、`Nora`、`PortTrimvilla*`
  - Borgo 的 `Fonderia`、`Bianca`、`Albaia`、`Mora`、`Garda`、`Fico`、`Officina`、`Cedro`、`Oliva`、`Rame`、`CourtBikeport`、`CourtCanopy`、`CourtPastry` 等
  - 旧城区 `arcade`、`rivoli` 等
- 共统计到 **166 个带 lampglass/wick 的站点**，其中 **139 个站点完全没有 OmniLight**，所以出现“有的灯有灯光效果、有的灯只有灯罩在亮”的现象。

### 修复
- `Quay.gd` 新增 `_wick_centers(mesh)`：读取 `wick` 网格顶点，按 0.85m 半径聚类（取质心，过滤零散顶点），得到每个实际灯芯/灯罩的位置；
- 站点 `spec.lights` 为空时，为该站点每个灯芯位置自动生成 `AutoFixtureLight_<id>_<n>` 暖色 OmniLight（最多 12 个/站点）：
  - `light_energy=0.72`、`omni_range=5.6`、`omni_attenuation=1.0`、颜色 `#ffcf90`、体积雾 0.08；
  - 随后会自动进入夜间小灯增强（能量×1.35、范围至约 10.4m、体积雾 1.6），并与普通小灯一样有 `BounceLamp` 补光、地面光池和灯罩光晕；
- 已有作者灯光的站点不重复补灯，避免老城区/核心商铺过曝；
- 自补灯光节点使用唯一名称；`_build_bounce_lights` 个体灯处理上限 150→280，光晕上限 120→200。

### 结果与预览
- 166 个灯罩站点缺失光源数：`139 → 0`；
- 自动补齐 OmniLight 共 **286 盏**（例如 `LanternRow2:2`、`LanternRow3:1`、`LanternRow5:2`、`SolariaGarden:6`、`ViaWaka:2`、`Fonderia:2`、`villa12:12`），总灯光 451→475；补光/光池 356 个；自动灯组同时成为商铺式溢光组，`spill_lights` 增至 56 个，HouseSpill 76 个（部分住宅由更近的自动灯溢光替代）；
- 预览：`docs/previews/environment/night_lamp_fix/`
  - `compare_lido_lane_0030.png`、`compare_borgo_court_0030.png`
  - `compare_riva_0030.png`、`compare_southfield_main_0030.png`
  - 以及修复后单张 `lido_lane_0030.png`、`borgo_court_0030.png`、`riva_0030.png`、`southfield_main_0030.png`
- `NZMapTest` 新增断言：所有带 `lampglass/wick` 的站点至少拥有一个真实 OmniLight，自动补齐灯光数 >=100；
- 全量测试：TownPhysicsTest 45、BuildGameplayTest 27、AxleTest 24、NZMapTest 89、DeepBuildTest 122、EditorGroundTest 239、LidoTest 14。

## 第九轮：增加月光对路面的高光

- `road_current.gdshader` 新增 `moon_strength / moon_dir / moon_tint`，由 `MapNZ._light()` 每帧写入所有道路材质：
  - 仅对铺装路面（mode 0/1/5 沥青/主街/路口）生效；
  - 使用沿路面的湿骨料微法线 `road_bump` 反射视线到月亮的夹角，合成三层高光：
    - `broad = pow(rmd, 4) × 0.055` 宽银色反光带；
    - `mid = pow(rmd, 24) × 0.16` 中等反光路径；
    - `crisp = pow(rmd, 120) × 0.45 × sparkle` 细碎颗粒月光闪点；
  - 冷银蓝色 `moon_tint=(0.62,0.80,1.15)`，掠射角 `graze` 与湿度 `wet` 增强（干地 0.55 → 湿/积水 1.30）；
  - 直接叠加到 `EMISSION`，与原有湿路 SSR/路灯高光叠加；
  - 白天 `moon_strength=0` 完全关闭，不影响日景；初始版本过亮（Tussock/Southfield 整条路发白），已收敛为更明确的反射带 + 闪点。
- 预览：`docs/previews/environment/night_moon_road/`
  - `compare_avenue_0030.png`、`compare_tussock_0030.png`、`compare_southfield_0030.png`
  - 修复后单张 `avenue_0030.png`、`tussock_0030.png`、`southfield_0030.png`
- `NZMapTest` 更新断言：道路夜间 `night_wet > 0.5` 且 `moon_strength > 0.5`；
- 全量测试：TownPhysicsTest 45、BuildGameplayTest 27、AxleTest 24、NZMapTest 89、DeepBuildTest 122、EditorGroundTest 239、LidoTest 14。

## 第十轮：统一湖畔镇与其它城镇的道路材质

### 原因（为何之前湖畔镇路面看起来不同）
- Tussock / Southfield 镇内道路和湖畔镇 `LakesideMainStreet` 本身都使用 `road_current.gdshader`（mode 0 主街 / mode 1 横街）；
- 但湖畔镇/Quay 中心还有一块 Quay 地面网格 `SouthernQuay/avenue/shell`（`quay.gdshader`，覆盖 x≈-51..73、z≈-132.5..56.5，高度 y≈0.04–0.05），它**正好压在 `LakesideMainStreet`（y=0.032）上方**；
- 通过网格射线覆盖测试确认：湖畔主街车道点 (0,20)、(0,-40)、(2,0)、(-2.5,-20) 的最高可见表面都是 `avenue/shell` 的 `quay.gdshader finish_id=8`，而不是 `road_current`；
- 于是：
  - Tussock / Southfield 路面吃到 `road_current` 的完整夜间湿路 PBR（水膜+积水、骨料微法线、粗糙度/SSR、月光高光 `moon_spec`）；
  - 湖畔镇实际可见的 `quay.gdshader finish_id=8` 之前只有简单颗粒 `rough=.87` 与通用轻微 damp，没有积水/微法线/路面月光高光 —— 所以两者视觉材质确实不一致。

### 统一方案
- 保留 Quay 地面网格（避免破坏路缘、人行道、街角与碰撞），把 `road_current` 的夜间路面逻辑移植到 `quay.gdshader` 的 `finish_id==8` 沥青分支：
  - 与 `road_current` 相同的湿路水膜/积水分布（`puddle smoothstep(0.34,0.70)`）、变暗权重、粗糙度 `mix(0.32+0.10×micro, 0.085+0.055×puddle)`、`metallic/specular` 保持；
  - 新增同样的 `road_bump_h()` 骨料高度 + 有限差分微法线，写入 `NORMAL`，让 SSR 和月光倒影产生细碎颗粒反光；
  - 新增同款 `moon_spec` 月光高光路径（broad/mid/crisp 三层 + 湿路/掠射增强，冷银蓝 `(0.62,0.80,1.15)`）；
  - finish 8 跳过通用立面 damp 分支，避免二次处理；`night_wet=0` 的白天完全不执行这些采样，日景不变。
- 统一后湖畔镇大道/街口夜景呈现与 Tussock / Southfield 一致的湿润沥青颗粒、路灯倒影与银色月光反射带；旧 `LakesideMainStreet` 保留为不足 1cm 下的底层备份（无视觉影响）。

### 预览与测试
- 预览：`docs/previews/environment/night_lakeside_road_unify/`
  - `compare_lakeside_vs_tussock.png`（湖畔大道 vs Tussock 主街，材质观感一致）
  - `lakeside_avenue_0030.png`、`lakeside_street2_0030.png`、`tussock_0030.png`、`lakeside_avenue_day.png`（白天原干爽观感不变）
- 全量测试：TownPhysicsTest 45、BuildGameplayTest 27、AxleTest 24、NZMapTest 89、DeepBuildTest 122、EditorGroundTest 239、LidoTest 14。

## 第十一轮：树叶、灌木、草等植被的月光边缘高光

### 实现
覆盖所有夜间可见植被着色器：
- `deciduous_leaf.gdshader`（近景阔叶树卡片）
- `deciduous_tree_lod.gdshader`（远景树 LOD）
- `fir_needle.gdshader`（针叶树）
- `planter_foliage.gdshader`（花坛灌木/野花/花圃）
- `grass.gdshader`（近景 3D 草叶）
- `grass_card.gdshader`（远景草地卡片）
- `poly_tree_card.gdshader`（远景 PolyTrees 树广告牌）

统一加入冷银蓝色月光边缘项（写入 `EMISSION`，白天 `night_amount=0` 完全关闭）：
```
rim_fres = pow(1 - dot(world_normal, view_dir), 2.8)             // 视线掠射轮廓
rim_back = pow(dot(-view_dir, moon_dir), 1.8)                   // 朝月逆光轮廓
rim_moon = dot(world_normal, moon_dir) * 0.5 + 0.5              // 月光朝向
rim_side = rim_fres*(0.30+0.70*rim_moon)
         + rim_back*0.85*(0.35+0.65*rim_moon)*mix(0.20,1.0,rim_fres)
EMISSION += vec3(0.40,0.58,0.98) * night_amount * shape * rim_side * strength
```
- 逆光项乘 `mix(0.20,1.0,rim_fres)`，只作用于掠射边缘，避免正对镜头的叶面整体泛白；
- 各材质边缘/叶尖遮罩：
  - 阔叶/LOD/针叶/灌木：纹理 alpha 过渡带 `smoothstep(0.05,0.30,a)*(1-smoothstep(0.38,0.85,a))` + 针叶尖端 `(1-UV.y)`，灌木木质茎干（`COLOR.a<0.5`）抑制到 0.12；
  - 3D 草叶：草尖遮罩 `smoothstep(0.34,0.95,blade)`；
  - 草地卡片：alpha 边缘 + 卡片上部 `smoothstep(0.42,0.96,h)`；
  - 远景树卡片：alpha 边缘 + 树冠上部 `(1-UV.y)`；
- 强度经过三轮调校：
  1. 初版（0.36–0.55，逆光不乘菲涅尔）整片草地和树冠发白结霜，作废；
  2. 降 5–10 倍后几乎看不见；
  3. 改为“轮廓聚焦 + 逆光乘菲涅尔”后升回可读强度：阔叶 0.42、LOD/针叶/灌木 0.36、草叶 0.225、草地卡片 0.155、远景树卡片 0.28。

### 预览与测试
- 预览：`docs/previews/environment/night_foliage_rim/`
  - `compare_street2_0030.png`、`compare_borgo_planter_0030.png`、`compare_tussock_0030.png`
  - 修复后单张 `street2_0030.png`、`grass_avenue_0030.png`、`borgo_planter_0030.png`、`tussock_0030.png`
- 全量测试：TownPhysicsTest 45、BuildGameplayTest 27、AxleTest 24、NZMapTest 89、DeepBuildTest 122、EditorGroundTest 239、LidoTest 14。

## 第十二轮：边缘高光优化 —— 只保留整株最外/最上层轮廓

用户反馈上一轮“给每个树叶团的四周都加了高光边”，不符合“最外层、最靠上的边才有”的观感。重做如下：

### 问题根源
- 上一轮使用 `leaf.a` 的纹理 alpha 过渡带作为叶缘遮罩，导致每片叶团/每簇叶片周围都有一圈描边；
- 阔叶树 `deciduous_leaf` 的顶点法线是**每个叶团自己的球形法线**，用它对 `NORMAL` 做菲涅尔会把每个叶团都当成一个球来描边；
- 逆光项未乘边缘掩码时，正对镜头的叶面也会整体泛白。

### 新做法
- **整株树冠椭球法线**（vertex 计算，不再用叶团法线做轮廓）：
  - 阔叶树：中心 `(0, tree_height*0.70, 0)`，半径 `(0.36, 0.42, 0.36)*tree_height`，由本地顶点相对椭球中心求外法线并转换到世界空间；
  - 针叶树：锥/椭球近似中心 `(0, 0.48*th, 0)`，半径 `(0.30, 0.55, 0.30)*th`；
  - 灌木/花坛：以 `plant_height` 构造灌木径向椭球法线；
  - 远景树 LOD：使用其整树圆润法线的上/左上/右上外缘掩码；
  - 远景 PolyTrees 卡片：由 UV 生成整树冠法线；
- **极窄掠射轮廓带**：
  ```
  rim_sil = smoothstep(-0.02, 0.02, ndv) * (1 - smoothstep(0.05, 0.24, ndv))
  ```
  只选法线几乎与视线垂直的近侧外轮廓；背向镜头的树冠法线（`ndv<0`）被压掉，避免从树下看上去树顶整块发白；
- **只保留上半部/顶部**：`rim_top = smoothstep(0.26, 0.66, canopy_n.y)`，不再有顶部整块亮盖；
- 阴影面/逆光仅在窄轮廓带内生效，强度统一提高以补偿变窄后的面积：树/灌木 0.90、LOD 0.55（自定义外缘掩码）、PolyTrees 0.80；
- **草**：去掉逐叶/逐草团描边，只保留最顶端草尖高光：
  - 3D 草叶 `smoothstep(0.86, 0.999, blade)`，强度 0.58；
  - 草地卡片 `smoothstep(0.84, 0.999, h)`，强度 0.42；
- 灌木/野花纹理 alpha 边缘不再参与高光；白天 `night_amount=0` 仍完全关闭。

### 预览与测试
- 预览：`docs/previews/environment/night_foliage_rim_v2/`
  - `compare_street2.png`、`compare_borgo_planter.png`（旧逐叶团描边 vs 新整株上外缘）
  - `borgo_tree_side_0030.png`、`borgo_planter_0030.png`、`street2_0030.png`、`grass_avenue_0030.png`
- 全量测试：TownPhysicsTest 45、BuildGameplayTest 27、AxleTest 24、NZMapTest 89、DeepBuildTest 122、EditorGroundTest 239、LidoTest 14。

## 第十三轮：按反馈暂时关闭植被月光边缘高光

- 应用户反馈：“先不要这个吧，远处看着还行近距离没眼看”；
- 已将第十一、十二轮涉及的 7 个着色器完整回退到加入边缘高光之前的版本：
  - `deciduous_leaf.gdshader`
  - `deciduous_tree_lod.gdshader`
  - `fir_needle.gdshader`
  - `planter_foliage.gdshader`
  - `grass.gdshader`
  - `grass_card.gdshader`
  - `poly_tree_card.gdshader`
- 保留此前已有的植被夜间冷色补光、叶片透光/缝隙光、草丛月光增益等机制，仅移除新增的边缘 `EMISSION` 高光；
- 第十一、十二轮的预览目录保留作历史参考，当前游戏内已不生效；
- 全量测试：TownPhysicsTest 45、BuildGameplayTest 27、AxleTest 24、NZMapTest 89、DeepBuildTest 122、EditorGroundTest 239、LidoTest 14。
