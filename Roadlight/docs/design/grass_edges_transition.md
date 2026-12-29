# 草地边缘自然渐变（方案 A → v2 增强版）

## 需求
基于地面材质生成的草地（`GrassField.gd`）在道路、铺装、水体以及地形材质（草地/岩石/碎石/土壤）衔接处原本是二元硬切换：正常高度或完全没有草，道路避让带较宽，看起来像一堵突然开始的“草墙”和一条秃边。

方案 A v1 先实现了距离场高度/宽度/密度渐变；v2 继续完成了此前约定的下一步：
1. 过渡带加宽；
2. 边缘混入轻微干草/土色；
3. `grass_mask` 从 8m 二值升级为 **4m 软权重**（来自 Terrain3D 实际 base/overlay 材质混合）；
4. 边界外偶尔生成低矮先锋草（不越过道路/铺装/水体/城镇硬地）。

## 实现（`scripts/GrassField.gd`）

### 1. 4m 软草地材质权重（`data/map/grass_mask_soft.bin`）
- 新增 `tools/bake_grass_soft_mask.py`（并在 `docs/design/bake_t3d.py` 同步追加），从 `data/map/t3d_control.bin`（Terrain3D 4m 控制图：`base<<27 | over<<22 | blend<<14`）计算每个 4m 格子的软权重：
  - 可长草层：`pasture(0) / tussock(1) / soil(5) / bush(6)`；不可长草：`rock(2) / snow(3) / shingle(4) / scree(7)`；
  - `weight = elig[base]×(1-blend) + elig[over]×blend`，再轻度高斯平滑（σ=0.6 格）得到自然渐变；
  - 4096×3072 uint8，约 12MB，比原 8m 二值 mask 分辨率提高一倍并带 0–255 连续权重；
  - 与旧 8m 二值 mask 阈值对照一致率 95.3%（旧版只看 base 层；新版把 overlay 过渡也计入）。
- `GrassField._load_masks()` 优先读取 `grass_mask_soft.bin`，不存在时回退旧 `grass_mask.bin`。
- `_grass_weight_at(x,z)` 双线性采样 0..1；`_allowed` 要求权重 ≥ `GRASS_SOFT_CUTOFF(0.30)`，避免在岩石/雪/碎石上长草；`_edge_profile` 额外乘入材质混合因子 `smoothstep(0.30, 0.86, weight)`：在混合材质带里草高/密度直接跟随实际草地材质比例，和地形 shader 的颜色过渡真正对齐。

### 2. 更宽的边缘过渡带 + 噪声毛边
- `EDGE_WIDTH 2.0 → 2.6m`，`EDGE_WIDTH_VAR 0.8 → 0.9m`，即边界向内约 **2.6–3.5m** 渐变带（由低频噪声扰动，边界不呈直线）。
- 每个草区块构建扩展占位网格（四周多采样 3m 余量），做两遍 chamfer 距离变换得到到最近不可长草格的距离；`_spot_ok_grid` 用同一网格做边界精确校验，防止草跨入路面/铺装。
- 渐变参数：高度最低 **30%**、宽度约 **66%**、草株保留约 **42%**；`t = min(t_distance, t_material)`。
- 保留确定性空间哈希筛选草株（不扰动草甸内部的随机分布）。

### 3. 边缘干草/土色倾向
- 新增 `EDGE_DRY_TINT=#b5a05f`；`_edge_dry(c, edge_h)` 根据高度因子在边缘最多混入约 22% 的暖干草/土色，越靠外越干、越靠内恢复统一的黄绿草色；近景草簇与草卡实例颜色均应用，幅度克制不改变草甸整体色相。

### 4. 边界外低矮先锋草（`PIONEER_CHANCE=0.055`）
- 在近景草簇生成循环中，对紧邻可长草格（1 格邻域）的不可长草位置，以 5.5% 稀疏概率生成一株很小的先锋草（高度约正常草 18–30%，宽度 72–98%，偏干色）；
- 先锋草仍受 `_pioneer_allowed` 严格限制：不进入水体、铺装、几何甲板、城镇贴花硬地，且道路避让半径保持 0.55m（主草为 1.4m）；材质权重低于 0.08 的纯岩石/雪地不长；坡度限制不变。
- 效果：路肩和材质边界外侧会出现零星矮小先锋草，打散“完全秃边 → 草墙”的界线。

### 5. 草卡处理（继续保持）
- 近景草簇、16m 草卡、40m 远草卡、120m 地平线草卡共用世界空间边缘/材质因子，降低 LOD 切换跳变；
- 草卡宽度按 `height_mul²` 额外收窄、边缘草卡密度 `_card_edge_keep` 降至约 30%×42%≈13%，避免草卡贴图底部实心根块在矮化后露出矩形块；
- 道路草避让带保持收窄后的 `near_road(x,z,1.4)`。

## 效果与验证
- 机位：Lakeside 北侧公路旁 z≈126（15.4 时刻、关闭胶片颗粒与 HUD），同一机位前后对比；
- 预览：`docs/previews/environment/grass_edges/`
  - `before_road_a.png` / `after_road_a.png`
  - `before_road_b.png` / `after_road_b.png`
  - `compare_road_a.png` / `compare_road_b.png`
  - `compare_edge_closeup.png`
- 观感：路缘从贴路肩的稀疏矮草 + 零星先锋草，平滑过渡到较矮干色草带（约 3m），再融入全高黄绿草甸；边界被噪声打散，无硬直切口；草不进入白线/路面。
- 构建耗时：同一近景区域首次完整流式生成约 5.3s（原版 v1 约 4.9s），后续区块构建约 0.13s；新增距离场/软权重采样为一次性区块成本，运行时无逐帧开销。
- 全部回归测试通过：TownPhysicsTest 34、BuildGameplayTest 27、AxleTest 24、NZMapTest 57、DeepBuildTest 122、EditorGroundTest 239。

## 可调参数
- 过渡宽度：`EDGE_WIDTH=2.6`、`EDGE_WIDTH_VAR=0.9`
- 边缘最低比例：`EDGE_MIN_HEIGHT=0.30`、`EDGE_MIN_WIDTH=0.66`、`EDGE_MIN_DENSITY=0.42`
- 干色：`EDGE_DRY_TINT` 与 `_edge_dry()` 的 0.22 混合量
- 先锋草：`PIONEER_CHANCE=0.055`（高度 0.18–0.30）；道路外侧安全距离 0.55m
- 软权重：`GRASS_SOFT_CUTOFF=0.30`、材质对齐范围 `smoothstep(0.30, 0.86, weight)`
- 重新烘焙：`python3 tools/bake_grass_soft_mask.py`（输入 `data/map/t3d_control.bin`）
