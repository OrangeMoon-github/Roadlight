# 路灯玻璃灯罩 + 灯芯 + 黄昏亮灯 & 午夜/凌晨街道沉降雾

## 一、路灯玻璃材质、内部灯芯与傍晚亮灯
### 1. 剥离旧常亮灯罩
- 原 Lakeside（Quay）路灯的灯罩是合并烘焙在 `assets/quay/lamps0_detail.res` / `lamps1_detail.res` 中的 `ivory` finish-2 发光 lathe（`lathe(a*.9,4.41,0,...,ivory,2)`），白天也自发光发白。
- `scripts/Quay.gd` 在运行时（`_strip_rigid_flag_panels` 内）按材质/高度/位置识别并剔除旧的常亮灯罩三角面（`_in_old_lamp_globe`：ivory 色、finish 2、y≈3.86–4.39、|x|≈5.0/6.8、z 为 10 个灯杆位置）；金属灯杆、灯臂、深蓝灯帽、金色底环和旗杆横杆等原几何全部保留，磁盘旧素材未修改。

### 2. 新玻璃灯罩与内部灯芯
- 为全部 **20 根灯杆 × 2 个灯头 = 40 个灯头** 生成新灯具（`Quay._build_lamp_fixtures`）：
  - **玻璃灯罩**（`shaders/lamp_glass.gdshader`）：20 段 lathe 轮廓复刻原灯罩弧线；透明混合、双面渲染、不写深度、不投影；Fresnel 边缘反射、细微手绘玻璃曲率纹；白天呈清透玻璃质感，能看见里面灯芯；夜晚由内部暖光填充并自发光。
  - **内部灯芯**（`shaders/lamp_wick.gdshader`）：灯罩内新增灯芯/灯丝球泡（磨砂暖色陶瓷/钨丝质感）+ 深色金属支杆与底座；网格顶点色 `COLOR.a` 区分发光灯芯（1）与暗色支架（0）；点亮时发出温暖黄橙光（HDR 自发光），透过玻璃清晰可见。
  - 两套共享材质（`lamp_glass_mat` / `lamp_wick_mat`）通过 meta 暴露给 `MapNZ`，按 `glow` 参数统一控制。
- **补全街灯真实光源**：原场景只有 5 处旗杆灯位带 OmniLight；新增 10 个缺失灯位的 OmniLight（`StreetLampLight_*`，与原有街灯同色/能量/范围/衰减/距离淡出），夜间灯光总数 133 → **143**，所有 20 根灯杆都会实际照亮路面。

### 3. 只在傍晚/夜晚亮灯
- `MapNZ._light()` 中灯光系数改为 `lamp_fac = 1.0 - smoothstep(0.0, 0.16, h)`：
  - 白天完全熄灭（玻璃透明、灯芯暗色，不再发白光）；
  - 傍晚约 17:30 开始微亮，**18:00 日落时完全点亮**；
  - 清晨 06:00 开始变暗，约 06:37 完全熄灭。
- 同步驱动：
  - 玻璃/灯芯材质 `glow = lamp_fac`（玻璃内暖光 + 灯芯自发光）；
  - 夜间 OmniLight 能量与范围（见昼夜循环文档）；
  - 街灯体积雾散射能量在夜晚升到 1.6，使灯光在雾中形成柔和光晕。

## 二、半夜与凌晨街道沉降雾
### 1. 局部街道雾体积（`shaders/ground_fog.gdshader`）
- 在街道走廊内放置 **10 个局部 FogVolume**（`MapNZ._build_ground_fog`）：
  - 湖湾镇：主街 1 个、三条横街 3 个、两侧辅路 2 个（共 6 个街道走廊）；
  - 金草镇：主街 + 横街 2 个；
  - 南岸牧场：主街 + 横街 2 个。
- **物理沉降形态**：
  - 密度随高度从地面指数衰减：`settle = exp(-h / 2.4m)`，叠加更贴地的薄层 `hug = exp(-h / 0.816m)`（权重 60% + 40%），形成贴地浓、上方薄的沉降雾；
  - 密度 = `amount * density(0.22) * layers * edge * wisp`；FogVolume 盒边缘用平滑水平淡出（`smoothstep`），不会出现雾墙硬边，建筑内部基本不受影响（走廊范围仅覆盖街道/人行道）；
  - 风驱动缓慢飘动的噪声絮流（2D 天气噪声叠加双层，随 `weather_time` 平移与演变），整体沉降高度和范围保持稳定，无漂移/增长 bug。
- **照度与灯光弥散**：
  - 雾气 `EMISSION=0`（`self_glow` 默认 0），完全由真实体积光照亮：环境冷蓝月光 + 街灯/橱窗暖光；
  - 街灯 `light_volumetric_fog_energy` 夜晚提升至 **1.6**，灯光在雾中自然晕开，形成暖色光雾/光锥；商店橱窗与霓虹也在低层雾中产生柔和弥散；
  - 雾色 `#9fb4dc` 冷蓝灰，与夜色协调，同时保留灯光暖色对比。

### 2. 时间曲线
- 以凌晨 03:00 为中心：`dh = 距 03:00 的小时数`，`amount = 1 - smoothstep(2.8, 5.6, dh)`：
  - **22:30 左右开始起雾**（约 22:30≈0.34、23:00≈0.61）；
  - **00:00–06:00 满强度**（午夜与凌晨街道雾最明显）；
  - **06:00–08:30 逐渐散去**（07:00≈0.61、08:00≈0.11、08:30 归零）；
  - 白天完全无雾，保持原有晴天/正午观感。
- 可通过 `MapNZ.ground_fog_strength` 调整整体浓度，`ground_fog_mats` 可细调密度/高度衰减。

## 预览（`docs/previews/environment/lamp_glass_ground_fog/`）
- `lamp_day_glass_wick.png`：正午路灯——透明玻璃 + 可见暗色灯芯，不发光
- `lamp_dusk_1733.png`：17:33 傍晚微亮，灯芯开始泛暖
- `lamp_dusk_1824.png`：18:24 日落点亮，玻璃内暖光充盈
- `lamp_night_2230.png`：22:30 夜晚玻璃灯罩与发光灯芯
- `street_day_12.0.png`、`street_noon_12.0.png`：白天主街，路灯均为玻璃灯罩、不发白光
- `street_dusk_17.5.png`、`street_dusk_18.3.png`：黄昏前/刚亮灯对比
- `street_midnight_00.0.png`：午夜 00:00 街道沉降雾与街灯扩散
- `street_deep_night_03.5.png`：凌晨 03:30 浓雾与暖色灯雾
- `street_dawn_06.0.png`：清晨 06:00 破晓时分的街道雾
- `cross_street_fog_03.5.png`：凌晨横街视角的贴地雾与灯光弥散

## 回归测试
TownPhysicsTest 33、BuildGameplayTest 27、AxleTest 24、NZMapTest 42、DeepBuildTest 122、EditorGroundTest 239，全部 PASS。
