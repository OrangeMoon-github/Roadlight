# 草与地表材质绑定（修复草长在道路/铺装上）

## 需求
完整更新小镇后，Lakeside 改为 Quay 实体街道/人行道/院落（无旧贴花），草仍然长在新铺装、车道、人行道和旧主街延长段上；同时原先生成逻辑按粗网格（1.6–15m）预采样，草叶/草卡会越过道路与铺装边缘。

## 方案：草只长在真正的草地面材质上
### 1. 从真实地面网格烘焙 Lakeside 铺装掩码
- 新增 `tools/bake_quay_ground_mask.gd`：
  - 加载 `assets/quay/district.json` 与全部 `assets/quay/*.res` 实际网格；
  - 筛选**朝上（法线 Y>0.55）且位于地面层（Y≤0.34m）**的三角面：柏油主街、服务车道、人行道铺装块、横街、广场、码头坡道、碎石院/营地车道、建筑地坪等（共约 5,961 个地面三角面）；
  - 栅格化为 0.5m 网格（原点 -80,-140，450×440，覆盖 x -80..145、z -140..80），并外扩 1 格（0.5m）防止草贴到铺装边缘；
  - 输出 `data/map/lakeside_paved.bin`（198KB）与 `data/map/lakeside_paved.json`。
  - 以后小镇网格更新后重新运行：
    `godot --headless --path . --script res://tools/bake_quay_ground_mask.gd`
- `MapNZ.is_paved_ground(x,z)`：
  - 查询 Quay 铺装掩码；另外覆盖物理 `LakesideMainStreet` 缎带延长段（|x|≤5.3，z∈[-168.8, 88.8]）。

### 2. GrassField 绑定地面材质（`scripts/GrassField.gd`）
- `_allowed(x,z)` 新顺序/绑定：
  1. **地形材质掩码 `grass_mask.bin` 全局生效**（不再只在郊外检查）：只有 Terrain3D 地表材质为 tea pasture / tussock / soil 才长草；岩石、雪、碎石滩、烧结砾石湖岸、湖床等材质不长草；城镇内同样遵循。
  2. 水域判定 `map.is_water_any`。
  3. **铺装/硬地判定 `map.is_paved_ground`**：新 Quay 所有柏油路、服务车道、人行道、广场、院落、建筑地坪以及 Lakeside 主街全段不长草。
  4. 几何专属甲板/场地 `exclude_rects`。
  5. 道路网络 `near_road(x,z,2.6)`（公路/铺装路/碎石路/4WD/步道）。
  6. Tussock / Southfield 城镇贴花 alpha 掩码（built 区域），采样外扩从 5 点±0.42m 增到 9 点±0.55m 对角，防止草叶探入路缘。
- **细化采样 + 边界精确校验 `_spot_ok`**：
  - 每块预采样网格加密：近景 16m 块 16×16（1m）、中远景卡 16m 块 12×12、外圈 40m 块 20×20（2m）、地平线 120m 块 30×30（4m）；
  - 每个实际草叶/草卡落点先查所在格；若格子位于块边或任一相邻格不可长草（道路/铺装/水岸边界），则以该落点精确调用 `_allowed(x,z)` 再判定，彻底杜绝草跨到路面/铺装边缘；
  - 草甸内部格子（四周都可长草）直接通过，保持流式生成性能。

## 验证
- 新 Lakeside 主街、全线人行道、斑马线、广场、服务车道、Outskirts 营地/碎石院无任何草叶或草卡；
- Lakeside 全景中铺装/柏油与草地边界干净，草地只出现在非铺装草地上；
- Tussock、Southfield 主街/人行道/路缘同样无草。
- 预览：`docs/previews/environment/town_grass/`
  - `lakeside_street.png`
  - `lakeside_overview.png`
  - `lakeside_outskirts.png`
  - `tussock_street.png`
  - `southfield_street.png`

## 回归测试
TownPhysicsTest 4、BuildGameplayTest 27、AxleTest 24、NZMapTest 42、DeepBuildTest 122、EditorGroundTest 239，全部 PASS。

## 后续：边缘自然渐变（方案 A → v2）
在保持草不跨入道路/铺装的前提下，新增距离场边缘过渡：靠近不可长草边界约 2.6–3.5m 内草高度最低 30%、更窄、密度约 42%，噪声打散毛边，近景草/卡片/远草/地平线统一使用；道路避让带由 2.6m 收窄到 1.4m 让短草贴近路肩。
v2 进一步：`grass_mask` 升级为 4m 软材质权重（`data/map/grass_mask_soft.bin`，`tools/bake_grass_soft_mask.py`），按地形材质混合比例进一步缩放边缘草；边缘混入轻微干草/土色；在软边界外稀疏生成低矮先锋草（0.055 概率，不进入道路/铺装/水/城镇硬地）。详见 `docs/design/grass_edges_transition.md`，前后对比见 `docs/previews/environment/grass_edges/`。
