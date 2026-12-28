# 旧版遗留物清理、拐角空隙修复、全道路材质更新

## 1. 删除旧版主街测试减速带（图一）
- 图一道路中央的蓝金“铲状”遗留物实际是旧版为悬挂测试留在 Lakeside 主街的 `_test_hump` 减速带（`TownBuilder.gd` 中 `(1.41, 0, -11)` 与 `(-1.41, 0, -15)`）。
- 已从 `TownBuilder._build_lakeside()` 删除两处 `_test_hump` 调用，并移除 `TownBuilder._test_hump` 函数；游戏世界不再出现该遗留物。
- `tests/AxleTest.gd` 中的悬挂测试改为测试内部自行创建临时 hump（只存在于测试场景，不进入游戏世界），保持 24 项测试继续通过。
- 标题场景 `Desert.gd` 的旧沙漠道路/减速带属于旧版标题背景素材，按“旧的素材保留”未改动。

## 2. 修复 Quay 人行道圆角处的绿色空隙（图二）
- 原因：Quay `avenue` 的铺装块为圆角矩形（圆角半径 2.53m），柏油主街/横街只有矩形路面，圆角切掉的“角部三角区”没有地面几何，直接露出下方草地。
- 修复（`scripts/Quay.gd` 新增 `_build_avenue_corner_fill`）：
  - 在 `Quay.build()` 中按 `district.py` 相同的 pavement block 坐标，为所有临路交叉口的圆角生成补全三角扇面（24 处圆角，每处 14 段圆弧）；
  - 使用与 avenue 柏油完全相同的 Quay 材质实例（`quay.gdshader`）、相同 finish id=8、相同顶点色 `#55505b`、相同高度 `y=0.0402`，顶点坐标与 avenue shell 同处世界原点 → 程序颗粒 `wash(p*...)` 连续，和原马路无缝衔接、不割裂；
  - 填充网格位于圆角铺装块下方（铺装顶面 y≈0.05–0.06），只露出缺失的圆角三角区；`cast_shadow=off`。

## 3. 全部道路材质更新为当前 Quay 风格（旧素材保留）
- 新增 `shaders/road_current.gdshader`，完全沿用新版 Quay `quay.gdshader` finish 8 柏油的语言：
  - 同样的 sRGB→线性转换、broad/tooth/fine `wash` 颗粒公式、粗糙度 0.87、金属度 0.04；
  - 同样的天光反弹自发光 `paint * vec3(0.092, 0.096, 0.118) * grain`，并叠加云影；
  - 高速公路主色 `#55505b`（同 Quay 主街），sealed 城镇街道 `#5d5861`，junction 路口 `#575361`，与 Quay avenue 柏油像素颜色一致（实测 RGB 约 103,93,114 vs 城镇 105,93,112）；
  - 干净路肩（Quay 铺装色 `#897a6f`，窄边、无旧磨损贴图）；
  - 车道线改为 Quay 同款：奶白边线 `#f4e6c9` + 暖黄中心虚线 `#f3c679`（highway 有中心虚线与边线，sealed 有边线，junction 无标线）；
  - 碎石路/4WD/步道采用 Quay 外圈配色（砾石 `#9a886f`、土路 `#8b7a66`、步道 `#a08e76`）+ 程序颗粒、车辙、草色路缘与草边；全部带云影接收。
- `MapNZ._road_material()` 与 `_junction_material()` 统一切换到 `road_current.gdshader`，覆盖：
  - 地图全部公路/铺装路/碎石路/4WD/步道/路口补丁（`Road_*`、`Junction_*`）；
  - `LakesideMainStreet` 物理延长段；
  - Tussock / Southfield 的 `TussockStreet`、`TussockCross`、`SouthfieldStreet`、`SouthfieldCross` 街道缎带。
- 显式在片元中设置朝上法线，保证道路接受与 Quay 地面一致的日光照明（否则仅受偏蓝环境光、发暗）。
- **旧素材保留**：`shaders/map_road.gdshader`、旧沥青/砾石/土路 PBR 贴图、`PaintedGround.configure_road()` 以及旧标题道路 `shaders/road.gdshader` 均原样保留，未删除。

## 预览（`docs/previews/environment/town_road_update/`）
- `lakeside_street_no_hump.png`（原减速带位置已清空）
- `corner_gap_filled.png`、`corner_gap_filled_top.png`（圆角空隙已用同款柏油填满）
- `highway_transition.png`、`highway_far.png`（城镇柏油与外部公路无缝同色）
- `lakeside_street.png`、`tussock_street.png`、`southfield_street.png`

## 回归测试
TownPhysicsTest 33、BuildGameplayTest 27、AxleTest 24、NZMapTest 42、DeepBuildTest 122、EditorGroundTest 239，全部 PASS。
