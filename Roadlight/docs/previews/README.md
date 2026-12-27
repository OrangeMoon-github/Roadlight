# 自然环境重做 · 第一阶段预览（pass 1）

截图均由当前游戏实际渲染（1280×720，隐藏 HUD 便于查看环境），位置对应世界地图坐标：

| 文件 | 内容 | 世界坐标 / 机位说明 |
|---|---|---|
| pass1_01_lakeside_street.png | 湖湾镇主街街景（地面/道路/建筑受光） | 世界原点附近主街 |
| pass1_02_road_closeup.png | 沥青路面近景（骨料/标线/路肩颗粒） | 湖湾镇主街俯视近景 |
| pass1_03_grass_closeup.png | 草地近景（微颗粒/深浅变化） | 主街西侧草地 |
| pass1_04_waka_lake_aerial.png | 瓦卡湖东岸鸟瞰（平滑水岸、浅滩、卵石/湿岸带） | 地图 X≈8.0 / Y≈6.0 一带 |
| pass1_05_glacier_lake_aerial.png | 冰川湖鸟瞰（青绿色浅深渐变、岸边湿卵石带） | 地图 X≈5.0–7.0 / Y≈7.2–8.0 一带 |
| pass1_06_glacier_river.png | 冰川河鸟瞰（贴地河道、流动浅滩与河岸砾石滩） | 地图 X≈10.3 / Y≈6.5 一带 |
| pass1_07_mountains.png | 湖湾镇方向看雪峰（雪线/岩石过渡、贴地道路） | 地图中心向西北雪山 |
| pass1_08_tussock_aerial.png | 金草镇鸟瞰（城镇地表纹理 + 周边草甸过渡） | 金草镇 X≈11.2 / Y≈6.0 |
| pass1_09_southfield_aerial.png | 南岸牧场鸟瞰（牧场/田地地表） | 南岸牧场 X≈10.8 / Y≈2.7 |
| pass1_10_lakeside_aerial.png | 湖湾镇鸟瞰 | 湖湾镇 X≈7.95 / Y≈7.1 |

## 本阶段改动摘要
- **地面闪烁**：移除城镇共面底板/街道/广场/田地/RV 车位等叠层几何，改为单一地形表面 + 城镇高分辨率地表贴图；道路带按地形分块三角形精确贴地，不再与地形穿插/z-fighting；修复双面道路带背面法线翻转导致只受环境光发黑的问题。
- **水体**：湖/海/镜湖改为按真实地形网格高度裁切的平面，岸线由地形轮廓决定；河流按河谷水面高度与河道宽度重建；新水体着色器含浅深渐变、浅滩沙/卵石、岸线泡沫、风浪、云影；水岸带卵石/湿边由地形着色器绘制。
- **地形**：1 km × 1 km 分块水密高精度地形（48×48 格 ≈20.8 m），分块视锥剔除；40 块粗碰撞体；浮点高度场平滑法线（消除等高带纹），降低高度模糊保留山脊，雪线/岩石/草甸/干草 biome 遮罩融合。
- **贴图细节**：各向异性过滤 16×；草地/干草/岩石/雪程序化材质 + 微颗粒与微法线；三镇 2048×1707 地表贴图（街道、标线、广场、田地、果园、营地、车位、建筑周边碎石）并带柔和自然边缘融合。
- **道路**：道路不再挖填改造自然地形（消除所有道路尖墙/深坑），道路带贴合地形，跨水段生成桥面。

# Terrain3D 接入预览（pass 2）

已将地形渲染切换为 Terrain3D v1.0.2（Godot 4.4 兼容）：
- 160 块自研地形网格替换为 Terrain3D clipmap LOD 地形（region_size=1024，vertex_spacing=4m，4096×3072 高度/控制图，世界坐标与高度已对齐：`get_height()` 与 `GameState.height_at()` 一致）。
- 8 层 CC0 实拍 PBR 贴图（ambientCG）：草地、干草、岩石、雪、砾石、土、灌木、碎石坡；高分辨率贴图 + 法线/粗糙度 + 材质三平面投影；原“程序化着色器地形”停用，旧粗碰撞网格保留用于物理稳定性。
- 城镇地表改为 3 个 Decal 只投射到 Terrain3D 表面（render_layers/cull_mask=2），贴图 alpha 仅覆盖街道、广场、田地、营地、车位、建筑周边等人工地表，自然草地由 Terrain3D 呈现。
- 道路 v3：按坡度/水体/原走廊代价自动重排非步道/步道，加入水平路床窄幅整平（横向不再随山坡 45° 倾斜）；路面与碰撞使用水平横断面。
- 预览图：`pass2_01_lakeside_street.png`、`pass2_02_lakeside_aerial.png`、`pass2_03_waka_aerial.png`、`pass2_05_mountains.png`、`pass2_06_river.png`、`pass2_07_tussock.png`。
- 仍待继续：少数山路（云脊山口、冰川观景支线、雨林小屋末尾、风脊环线末端等）因原设计位于陡峭地形仍有大纵坡；下一步将重排/裁剪这些路线并补桥墩护栏；Terrain3D 山体高度仍来自原 10m 设计高度场，可进一步生成更高细节的岩脊高度数据。

资产来源：`assets/terrain/README.md`（全部 ambientCG CC0）。

# 道路网络 v4 与镇口/交叉口/桥梁预览（pass 3）

- 路网改为显式规划图（15 段：highway/sealed/gravel/4wd/trail），镇口共线渐缩并入主街贴花，4 个 T/Y 交叉口共享节点与整平铺装盘，3 座跨河桥（护栏/桥墩/盖梁/桥台）。
- 城镇内部街道/小径与建筑净距全部修正，无道路穿屋。
- 预览图（`pass3_*.png`）：
  - 城镇：`pass3_01_lakeside_start`、`02_lakeside_aerial`、`04b_lakeside_south_gate`、`05_tussock_aerial`、`06_tussock_street`、`08_southfield_aerial`、`09c_southfield_station`
  - 交叉口：`pass3_11_junction_j_b_high`、`j_r_high`、`j_w_high`、`j_s_high`
  - 桥梁：`pass3_13_bridge_glacier_side`、`13_bridge_rainforest_side`
  - 各类型道路：`pass3_14_road_highway`（国道）、`15_road_sealed`（密封乡道）、`16_road_gravel`（碎石土路）、`17_road_4wd`（4WD 越野路）、`18_trail_tarn`（步道）
  - 水景：`pass3_20_waka_aerial`
- 设计/校验规则详见 `docs/ROAD_NETWORK.md`。

# 关于 Godot-RealisticEnvironments 资源
按用户提供链接拉取并在临时副本中用本机 **Godot 4.4.1** 实际导入测试：
- 该仓库要求 **Godot 4.8 + Forward+**（`project.godot` features 标 4.8）；当前机器 4.4.1，GitHub release 只有 4.5–4.7，4.8 稳定版尚不存在。
- 4.4.1 导入时 `water.gdshader` 的 `stencil_mode` 等 4.8 语法报错；`ocean_system`/`sky_system` 计算着色器与 `atmosphere_*` sampler3D 全局 uniform、compositor effects、`OceanSurfaceQueries` GDScript 均无法解析/编译。
- 因此未将其强制并入当前工程（会直接导致项目无法运行）。可选项：等 4.8 稳定后升级引擎并接入 `sky_system`+`ocean_system`+`exposure_system`；或在 4.4 上移植其思路做简化版程序化天空/体积云/水面。
