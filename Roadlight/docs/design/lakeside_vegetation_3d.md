# 湖畔镇植被升级：优雅修长落叶行道树 + 精致花箱（第一阶段）

## 最新调整
- 主街、广场与镇内景观树全部改为 **优雅修长的落叶行道树**（白桦 / 山杨 / 椴树 / 花楸），不再把冷杉/针叶树放在街道上；
- 针叶树只保留在湖岸/营地等明确 `_pine` 位置（柱状桧柏/斜干山松）以及镇外远山森林远景中；
- 花箱、灌木、花丛维持上一版精致 3D 建模与材质；
- 范围：先湖畔镇，Tussock / Southfield 暂沿用旧公告牌树与旧花箱。

## 一、落叶行道树（`scripts/VegetationArt.gd` + `tools/gen_deciduous_art.py`）

### 4 个树种变体（基准高 5.9–6.8m，按目标高度缩放）
| 变体 | 树种 | 基准高 / 冠半径 | 特征 |
|---|---|---|---|
| 0 | 垂枝白桦 Silver birch | 6.8m / 1.22m | 白/奶油色带黑斑剥落树皮，细弯干、上升主枝、外梢与细枝下垂，轻盈小叶 |
| 1 | 山杨 Aspen | 6.4m / 1.02m | 灰绿/浅色树皮带“树眼”，柱状椭圆窄冠，向上直立枝，最修长，叶片颤动最强 |
| 2 | 椴树 Linden | 6.4m / 1.40m | 暖灰褐树皮，椭圆开展树冠，心形大叶、叶簇最饱满，经典行道树遮荫感 |
| 3 | 花楸 Rowan | 5.9m / 1.10m | 暖灰褐树皮，杯/卵形优雅树冠，羽状复叶 + 橙红浆果簇点缀 |

### 造型与结构（弯曲树干 + 折形枝干优化）
- **每树种 2 种造型变体（共 8 个缓存变体）**：第二变体倾斜/弯曲略强（lean ×1.22+0.03、amp ×1.12、kink ×1.10），街道/广场树按位置哈希在 8 个姿态中挑选，避免一排树长得一样直，同时不过分夸张。
- **树干**：细长锥形管不再笔直——沿 12 个树干环加入 **pow(f,0.76) 的温和不规则弯曲**（相邻环小幅交替偏移，下部可见段也有自然 S 弯/轻微肘形），叠加合理的整体 S 弯与倾斜（白桦 0.16m、山杨 0.09m、椴树 0.11m、花楸 0.14m）；已修正此前系数重复放大导致的夸张折角，保留真实自然的树干曲线。所有主枝、树梢、根盘都通过 `_trunk_at()` 插值附着到实际弯曲后的树干中心，不会脱节。
- **树干材质优化**（`shaders/deciduous_bark.gdshader` + `tools/gen_deciduous_art.py`）：
  - 重绘 4 套 512 平铺手绘树皮：白桦改为有机不规则剥落疤/卷皮高光/细长皮孔（不再是大黑方块）；山杨树眼+柔和斑驳；椴树自然分叉竖向裂隙与隆起脊；花楸细腻纵向纹理/皮孔；
  - 每种树皮生成配套 **可平铺法线贴图** `bark_*_nor.png`（由手绘高度/亮度环绕卷积求梯度），着色器采样 `bark_nor` 输出 `NORMAL_MAP`，按树种设置法线强度（白桦 1.45、山杨 1.30、椴树 1.75、花楸 1.55）与粗糙度（白桦 0.68、山杨 0.73、椴树 0.88、花楸 0.85）；
  - 新增世界/局部坐标大尺度手绘色调起伏、明暗沟脊强调，以及近根部 **潮湿/苔藓渐变**（按局部高度 0.04–0.85m 混合暗暖苔绿，白桦最轻 0.22、椴树最重 0.55），让长树干不再像平铺贴图。
- **树根移除去 + 金属包边小圆柱花坛**：
  - 已按反馈**完全移除露出土面的树根/分叉根几何**，树干基部保持简洁自然（首环半径 ×1.20、小根盘 `lobe=0.22`）；
  - 仅**人行道行道树**（`TownBuilder` 中 x=±6.12 的街树，调用 `TownLife.tree(..., true)`）底部带**金属包边风格的小圆柱花坛**（`_add_tree_planter()`，尺寸随树高缩放，街树实际约直径 0.82m、高 0.2m）；野外/公园/湖岸/地标树使用无花坛网格变体（`with_planter=false`，仅树皮+叶片 2 个表面）：
    - 14 块青绿木条 (#256462) 围成小圆柱 + 深色内衬；
    - **黄铜/金色金属包边**：模制金属顶缘、金属底带、带 14 颗铆钉的金属箍，使用与湖畔花箱一致的 `planter_body.gdshader`（金属 `finish=1` 高光/金属度 0.58）；
    - 抬高土面 + 7 颗小石子（土丘/石子与花坛合并为**单个 planter_body 表面**，整树表面数由 4 降为 3：树皮 + 叶片 + 花坛）；
  - 松树仍保留原土壤树池。
- **叶片卡片**（`deciduous_leaf_atlas.png`，2×3）：
  - 白桦、山杨、椴树、花楸叶簇全部重绘为 **无描边、无任何预绘阴影的平涂叶形**：每个树种统一单一平涂叶色，去掉深色轮廓边、粗重叶脉、暗面阴影层、受光面多边形、高光条以及逐叶深浅混色；仅保留极低对比同色叶脉提示叶形结构；浆果簇也改为单一平涂橙红色；叶簇内叶片数量增加 20–40%，重叠成连续叶团，所有明暗完全由真实光照 + 球面法线传递 + 阴影/SSAO 产生；
  - 卡片密度大幅提升：每根细枝 4 个位点 × 2–3 角度（约 8–10 张/细枝），主枝 5 个位点 × 2–3 角度 + 双内层补密卡 + 16 片领导梢新叶；每树约 **910–1120 张叶片卡片**（5.3k–6.1k 三角面，含法线传递后的适度补叶），叶团之间高度重叠；
  - **统一材质思路**（`deciduous_leaf.gdshader`）：
    - **不绘制任何阴影**：叶图集去除暗面阴影层，着色器不再加入顶-底暗渐变、阵风亮度压暗、UV 透光压暗或树冠 AO；所有叶片卡片顶点色统一为白色（不再按树冠内外/枝位预压暗），整棵树同色 `leaf_tint`；
    - 叶片明暗完全交给真实太阳/天空光照、方向阴影贴图、SSAO/SSIL 与自阴影，仅保留光照响应（软包裹漫反射 + 暖绿逆光透射 + 朝向太阳的少量高光闪点）；
    - **轻微透明**：叶材质使用 `depth_prepass_alpha, blend_mix`，`leaf_opacity` 0.85–0.88（白桦 .86、山杨 .85、椴树 .88、花楸 .88），阈值按 `alpha_cut/leaf_opacity` 保持原剪影，叶片呈现轻微透光感、背景微微透出但不产生透明排序错乱；
    - 取消叶片描边式 alpha 膨胀：`ALPHA = tx.a`（阈值 0.30，仅保留 10% 距离抗衰减）；
    - 风摆与颤动保持（山杨 1.85×、白桦 1.45×）。
  - **法线传递（树冠椭球 + 每叶团局部球）**：`_apply_leaf_normal_transfer()` 为每个叶片顶点写入从树冠拟合椭球中心向外的法线，再按主枝叶团（权重 0.74）与树梢叶团（权重 0.42）的局部椭球法线混合；每张卡片 4 个顶点各自插值球面法线（不再用面法线），让树冠成为统一受光体积、各叶团有圆润层次；仅在生成 8 个缓存变体时计算一次，运行时零额外开销。详见 `docs/design/foliage_normal_transfer.md`；
  - 配合球面法线适度补叶：细枝末端/长主枝内外位点增加第三张交叉卡、树梢 16→18 张；每树约 910–1120 张叶片卡（5.3k–6.1k 三角面）；
  - alpha-scissor 投影；`leaf_tint` 压低亮度/饱和度，避免夜晚路灯下过分荧光。
- **灌木法线传递**：`Veg.shrub` 同样接入树冠椭球 + 每叶团局部椭球的球面法线传递（木质茎干保留管状法线，蕨叶/草丛/花卡使用灌木冠法线），灌木与花丛呈现统一的圆润受光体积；仅生成缓存网格时计算一次。
- **花楸浆果**：细枝末端随机挂橙红浆果卡片（每树约 5–8 簇），与城镇金/珊瑚色点缀呼应。
- **树池**：每树脚下保留小土堆；4 个树种缓存生成约 41ms，实例共享网格。
- 目标高度：湖畔街道树 `5.35*s`（约 4.6–5.6m），外圈/地标树及 `LakesideStyle` 景观树 `5.55*s`（外圈约 7–10m）；树位 `x=±6.12`，与橱窗和雨棚留出空间。

### 接入
- `TownLife.tree()` 在湖畔区域改调 `Veg.deciduous()`（街道树、外圈树、地标树）；
- `LakesideStyle._tree()` 直接调用 `Veg.deciduous()`；
- `LakesideStyle._pine()` 与特定松树位保留 `Veg.pine()`（3D 针叶桧柏/山松）；旧针叶树生成器与 `slender_spray_atlas.png` 保留备用。

## 二、花箱与灌木/花丛（保持精致 3D）
- `VegetationArt.planter()`：16 根竖向木条 + 内衬 + 基座环 + 三层顶沿 + 两道金属箍 + 24 颗铆钉 + 土面微丘；植物约 30 张卡片（5 组阔叶、3 蕨、6 草、7 花穗、3 垂藤），按种子轮换奶油/珊瑚/薰衣草/金黄花配色。
- `VegetationArt.shrub()` / `flower_clump()` 替换湖畔灌木与花丛；广场大花坛用 5 株小灌木。
- `planter_body.gdshader` / `planter_foliage.gdshader` 保持手绘颗粒、金属箍高光、透光与风摆。

## 新增资源
- `tools/gen_deciduous_art.py`：
  - `assets/textures/vegetation/deciduous_leaf_atlas.png`（2×3 落叶/浆果图集）
  - `assets/textures/vegetation/bark_birch.png`、`bark_aspen.png`、`bark_linden.png`、`bark_rowan.png`
- 着色器：`deciduous_bark.gdshader`、`deciduous_leaf.gdshader`（另有花箱/针叶树着色器保留）
- 图集/树皮预览：`deciduous_leaf_atlas_preview.png`、`deciduous_bark_preview.png`

## 预览（`docs/previews/environment/vegetation/`）
- `deciduous_leaf_atlas_preview.png`（无描边柔和叶簇）、`deciduous_bark_preview.png`（4 套树皮平铺：原色/平铺/法线）
- `tree_closeup_noon.png`：落叶行道树近景（球面法线传递树冠/叶团层次/折形枝干/树皮）
- `tree_base_closeup_noon.png`：树基特写（简洁树干基部 + 金属包边青绿小圆柱花坛）
- `cafe_sidewalk_noon.png`：咖啡馆前落叶树与花箱
- `planter_closeup_noon.png`：青绿木条花箱近景
- `street_noon.png`：正午主街（白桦/山杨/椴树/花楸混植，叶团饱满整体）
- `plaza_street_noon.png`：书店/广场一侧
- `golden_hour_street.png`：黄金时刻逆光叶影
- `night_street.png`：夜晚路灯下的落叶树
- （保留）`slender_sprays_preview.png`、`foliage_atlases_preview.png` 为针叶树/花园旧图集参考

## 回归测试
TownPhysicsTest 33、BuildGameplayTest 27、AxleTest 24、NZMapTest 42、DeepBuildTest 122、EditorGroundTest 239，全部 PASS。


## 平面远景树 LOD（由当前 3D 树生成）
- `tools/gen_deciduous_lod.gd/.tscn` 将当前 8 个无花坛 3D 树变体的无光照平涂正视图渲染为 4×2 图集 `assets/textures/vegetation/deciduous_lod_atlas.png`（每格 512×768，取景框高 8.2、宽 5.467 局部单位）。
- `VegetationArt._get_deci_lod_mesh()` 为每个变体生成 90° 交叉双平面（4 三角面）远景 LOD，`deciduous()` 中 3D 树 `visibility_range_end=98m`，子节点 `DeciduousFarLOD` 在 90–460m 接替显示，不投影；`shaders/deciduous_tree_lod.gdshader` 重建相机空间球面法线并使用相同的软包裹漫反射 + 逆光透射，两交叉平面受光一致、随时间/太阳/夜灯变化。
- 详见 `docs/design/tree_far_lod.md`；预览：`deciduous_tree_lod_atlas_preview.png`、`tree_far_lod_zoom.png`、`tree_far_lod_hill.png`、`wild_tree_no_planter.png`、`street_tree_planter.png`。
