# 余晖公路 · 简约手绘地面材质规范（Hand-painted Ground Style Guide）

本规范定义「广场 / 道路 / 地表」等地面材质的手绘风格标准、制作流程与代码接入方式，
目标是让不同材质看起来都来自同一张手绘插画，而不是写实素材拼贴。

## 1. 风格关键词

- **简约**：大色块、清晰形状（砖、石板、车道线、草丛），没有脏旧污渍和复杂拼贴。
- **手绘 / 水粉感（Gouache）**：柔和宽笔触、有限的明暗色阶、略暖的亮部、克制的细颗粒。
- **统一色板**：湖湾镇暖陶土 / 奶油石板 / 蓝灰沥青 / 暖砂砾 / 草绿，低到中反差。
- **哑光**：地面整体高粗糙度（0.80–0.96），只有车道漆面略平滑一点。
- **世界尺度一致**：同一块地砖/笔触不会因为模型面大小而被拉伸。

## 2. 制作规则（硬性标准）

1. **有限色阶**：每种材质只用 6–9 个色阶；由亮度梯度映射到固定色板，随后做中值/高斯简化 +
   轻度色彩量化（约 45% 混入），去掉照片杂色。
2. **低反差**：亮部不要纯白，暗部不要纯黑；缝隙/暗部保持暖灰或低饱和棕灰。
   - 陶土砖缝：`#7d4a36` ~ `#a25e44`
   - 奶油石板缝：`#a89b85` 左右
   - 沥青：`#3f4650` ~ `#646c75`
3. **笔触大于噪点**：允许宽而软的色带、少量手绘骨料/卵石点（砾石每 1m² 约 25–40 颗手绘卵石，
   沥青骨料是稀疏浅色小笔触），禁止密集写实颗粒与高频照片噪点。
4. **结构来自形状 + 适度 PBR**：每套地面材质输出 `albedo / normal / rough / ao / height` 五张图：
   - 砖缝、石板倒角、路肩由高度/法线明确表达，广场铺装在着色器中加入 **高度视差**（砖缝下沉）；
   - 着色器输出 **AO 遮蔽** 与 **粗糙度差异**（砖面略平滑、砖缝/泥土更粗糙），太阳下倒角有受光与高光；
   - 法线强度控制在清晰但不夸张的范围（法线 XY 标准差约 0.06–0.20），远看仍保持干净手绘；
   - 草地等 Terrain3D 图层：**法线贴图 alpha 通道 = 粗糙度**（保持 ≥0.8 哑光），法线强度要克制
     （XY 标准差约 0.06），避免出现塑料薄膜/水波反光。
5. **粗糙度**：
   - 陶土砖 / 石板 / 人行道：0.80–0.95
   - 沥青：0.82–0.94（轮迹略平滑）
   - 砾石 / 泥土：0.90–0.97
6. **世界空间纹理**：广场、露台、人行道、停车场等平面统一通过 `painted_ground.gdshader`
   按世界 XZ 坐标采样；道路通过 `map_road.gdshader` 的世界 XZ 采样，禁止依赖网格 UV 拉伸。
7. **统一的“手绘大气层”**：
   - 所有铺装共享同一组低频冷暖色带（`swath` 正弦叠加）；
   - 所有地面共享 MapNZ 云影参数（`cloud_receiver`），云飘过时一起变暗；
   - 所有材质共享低 SPECULAR（0.16–0.22）和偏哑光的反射。
8. **写实基底只做骨架**：Poly Haven / ambientCG 等 CC0 素材只取排布、缝隙、法线、粗糙度或色调参考；
   albedo 必须按本规范重绘（见 `tools/adapt_polyhaven_painted.py`）。

## 3. 当前地面材质色板

| 材质 | 色板（暗 → 亮） | 来源 / 用途 |
|---|---|---|
| **陶土广场砖** `painted_terracotta_tiles_*` | `7d4a36 · a25e44 · bd7452 · cf855e · dc986e · e8ad84 · f0bf9b · f6d0b2` | Poly Haven `patio_tiles` 重绘；广场外框、棋盘格嵌入砖、咖啡露台 |
| **奶油石板** `painted_stone_pavers_*` | `8f8371 · aa9c84 · c4b497 · dcc9a8 · ead7b6 · f2e3c4 · f9eed8` | Poly Haven `precast_stone_paving` 4×4 排布重绘；广场内场、人行道、露台内场、停车场（冷灰 tint） |
| **手绘沥青** `asphalt_handpainted_*` | `3f4650 · 49515c · 565f6a · 646c75 · 8b8f93 · e9e2cf`（车道漆） | 自制手绘；公路、城镇主街、路口（含 `_normal/_rough/_ao/_height`） |
| **手绘砾石** `painted_gravel_*` | `746c59 · 8a8068 · a09479 · b7a98b · d2c4a4` | Poly Haven `gravel_floor_02` 重绘；路肩、砂石路（mode 2） |
| **手绘泥土** `painted_dirt_*` | `695740 · 7d684a · 927955 · a88c64 · bfa57a` | Poly Haven `dirt` 重绘；4WD 土路（mode 3）、步道（mode 4）、镇内土路贴花重绘 |
| **手绘草地** `painted_grass_*` | `35743a · 417f3f · 4e8b42 · 5d9846 · 6ea44a · 82b24e · 9bbf59` | 自制手绘草地（与草叶色板一致）；Terrain3D pasture 图层，含 `_albedo/_normal(alpha=rough)/_rough/_ao/_height` |

草地色板与规范见 `docs/previews/ground/ground_grass_road_sheet.png` 与 `shaders/grass.gdshader`：
`35743a · 417f3f · 4e8b42 · 5d9846 · 6ea44a · 82b24e · 9bbf59`（根深、梢暖黄绿）。

## 4. 代码结构与接入点

| 文件 | 作用 |
|---|---|
| `shaders/painted_ground.gdshader` | 平面铺装着色器：世界 XZ 采样 albedo/normal/rough + 手绘色带 + 云影 + 哑光 |
| `scripts/PaintedGround.gd` | 手绘地面材质库：`terracotta / terracotta_warm / stone / stone_cool / stone_cool_dark / sidewalk / sidewalk_edge`；以及 `configure_road()` 为道路材质绑定手绘纹理 |
| `shaders/map_road.gdshader` | 道路着色器：手绘沥青 / 砾石 / 泥土 + 车道线 + 路肩 + 车辙/草心 + 云影 |
| `scripts/LakesideStyle.gd` | 湖湾镇广场、咖啡露台、房车停车场、人行道、车道入口改用 `PaintedGround` |
| `scripts/MapNZ.gd` | 所有公路/主街/路口/砾石路/土路/步道材质通过 `PaintedGround.configure_road()` 接入手绘贴图 |
| `tools/adapt_polyhaven_painted.py` | Poly Haven → 手绘 albedo/normal/rough/ao/height 转换脚本（含高度法线/AO/粗糙度变化） |
| `tools/repaint_town_decal_handpainted.py` | 把湖湾镇地表贴花中遗留的土路/砂石区域重绘成手绘泥土色块 |
| `tools/gen_ground_art.py` | 手绘草地/沥青 albedo 生成器 |
| `tools/gen_ground_pbr.py` | 为草地/沥青生成强 PBR 贴图（normal/rough/ao/height）；Terrain3D 草地的 normal alpha=roughness |
| `tools/gen_grass_card_art.py` | 静态远景草丛卡片生成器 |
| `assets/third_party/polyhaven/` | Poly Haven CC0 原始基底（1K × 5 maps × 9 套），附 manifest 与许可 |

## 5. 后续扩展清单

- 草地材质已统一为 `painted_grass_*` 并由 Terrain3D pasture 图层使用；
- 其他两个城镇（金草镇 / 南岸牧场）的地表贴花可沿用同一套重绘流程；
- 建筑灰泥墙（`white_plaster_02`）、屋顶瓦（`roof_tiles`）、木板（`brown_planks_09`）已经下载基底，
  可按相同规则产出 `painted_plaster_* / painted_roof_* / painted_planks_*`；
- 新增地面材质时：先确认色板与粗糙度范围，再进 `PaintedGround.DEFS` 或 `map_road.gdshader`，
  最后用本规范预览板与游戏内截图双重检查。

---

## 6. 手绘建筑与城镇组件（新增）

建筑材质与三镇布局规范见 `docs/design/town_compact_upgrade.md` 与规范板
`docs/previews/materials/handpainted_building_sheet.png`。

### 建筑材质
- `PaintedBuilding.gd` 基于 `StandardMaterial3D` 世界空间三平面采样，绑定
  `assets/textures/building/painted_{plaster,roof_tiles,planks,marble}_{albedo,normal,rough,ao,height}.png`；
- 贴图来自 Poly Haven CC0 `white_plaster_02 / roof_tiles / brown_planks_09 / marble_01`，
  经 `tools/adapt_polyhaven_building.py` 重绘为中性手绘色板，再按建筑调色板染色。

### 通用建筑 `TownArch.gd`
石质抬高基座（0.30–0.60m）+ 台阶、山墙瓦屋顶/平屋顶女儿墙、手绘灰泥墙、窗框/百叶/花箱、
门套/气窗/壁灯、条纹遮阳篷或门廊、自动适配的招牌、旅店吊牌/阳台、谷仓门、屋顶通风/烟囱/招牌。
所有城镇建筑（除保留的酒馆/旅社 GLB 模型外）均使用该生成器。

### 地面高度与城镇生活 `TownLife.gd`
- 高度层级：草坪 `0.03` < RV 场地 `0.07` < 人行道 `0.085–0.10` < 露台 `0.135` < 陶土广场 `0.16`
  < 大理石广场 `0.24` < 建筑基座 `0.30–0.60`（新增大理石广场均有石裙、压顶、台阶和碰撞）；
- 围栏类型：`picket / ranch / split_rail / iron / stone / hedge`；
- 空地/旧建筑/旧营地残迹用 `PaintedGround("lawn")` 与 `marble*` 覆盖，并在 `GrassField.exclude_rects`
  中排除对应矩形避免长出高草叶。
- 道路：三镇主街/横街加手绘道路覆盖层（`TownBuilder._town_ribbon`），人行道使用抬高石材铺装。

---

## 7. 卡通圆角 + 金属包边方向（最新）

建筑与街道已进一步向「卡通圆角 + 大量金属立体包边/结构 + 低细节强 PBR」升级，详见
`docs/design/cartoon_metal_style.md` 与规范板 `docs/previews/materials/handpainted_building_sheet.png`：

- 圆角优先：圆柱金属包角柱、圆管腰线/檐口/屋脊/封檐板、圆角窗框/门框/招牌框、门拱、圆窗、圆形徽章、弧形圆筒雨棚；
- 金属结构：落水管/弯头/管箍/横管/阀门、圆管防火梯、屋顶水箱/弯头排气管/天线、竖式招牌；
- 材质更卡通：灰泥/扇贝大瓦/宽木板/大块大理石/拉丝金属五套贴图重做，去掉高频噪点与污渍；
- 立体感来源：模型凹凸层 + 金属圆管高光 + 强法线/AO/粗糙度（normal_scale 1.25–1.95）+ 三平面世界采样；
- 街道家具同步圆角化：弧臂路灯、圆管六类围栏、圆管长椅、圆桶花箱、金属包边广场与圆鼻台阶、金属边喷泉。

