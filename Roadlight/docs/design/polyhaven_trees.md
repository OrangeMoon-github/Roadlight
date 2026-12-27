# Poly Haven 寒带/寒温带树木（冬末春初冷色调）

## 资源（全部 CC0）
- 来源：Poly Haven（CC0 1.0 Universal，许可证见 `assets/vegetation/polyhaven/LICENSE.txt`）
- 选用寒带/寒温带针叶树与枯木：
  - `fir_sapling_medium`（3 棵中高冷杉，源模型 8.8m / 7.8m / 5.9m，原始 42–68 万面/棵）
  - `fir_sapling`（3 棵幼杉，0.7–1.3m，用作林下及可放大的幼树）
  - `pine_sapling_small`（3 棵幼松，0.96–1.3m，稀疏松林/幼松）
  - `dead_tree_trunk_02`（倒木，原始 8.3 万面）
  - `dry_branches_medium_01`（3 种枯枝，原始 1.7 万面）
- 许可证与来源说明：`assets/vegetation/polyhaven/README.md`

## 管线
### 针叶树：Poly Haven 全精度源模型 → 离线树精灵公告板
- 原始 Poly Haven 针叶树每棵 40–150 万三角面（针叶为几何卡片/细枝），直接减面会破坏针叶卡片 UV/透明遮罩导致“光杆”（已实测对比：Collapse 减面与保留卡片减面都不够饱满）；
- 因此改用游戏行业标准的环境树 impostor 管线：
  1. 用 Godot SubViewport 直接加载完整高精度 Poly Haven glTF 源模型 + 原始 PBR 贴图（针叶 twig 用 Poly Haven 的 alpha 遮罩与 diffuse 合成的 RGBA 贴图）；
  2. 正交相机 + 冷暖双方向光 + 透明背景离屏渲染，输出 768×1024（冷杉）/ 512×768（幼杉、幼松）RGBA 精灵 `assets/vegetation/polyhaven/sprites/*.png`；
  3. 游戏内使用 Y-billboard 四边形 + `shaders/poly_tree_card.gdshader`，通过 MultiMesh 批量绘制，每棵树仅 2 个三角面，完全保留 Poly Haven 针叶树的真实枝叶细节。
- 着色器 `poly_tree_card.gdshader`（冷色冬末春初处理）：
  - 降饱和 20% + 冷蓝绿调 `cold_tint (0.90,0.99,0.97)`，下部偏冷蓝、上部略暖；
  - 透明 alpha scissor 保留针叶细碎轮廓；
  - 边缘轻微霜色（`frost_amount 0.08`）贴合冬末春初；
  - 冬季轻风摆：顶部随 `TIME` 与位置风浪轻摆（`UV.y³` 权重），不改变底部位置；
  - 柔包裹漫反射 + 轻微冷色逆光；全局色调分离滤镜继续把画面统一成插画感。
- 保留的实测样张：单棵近景、冷杉树林线、树种排排看（`species_lineup.png`）。

### 枯木：Blender 减面 3D 网格
- 倒木与枯枝用 Blender 无头脚本按材质分离后 Collapse 减面：
  - `dead_log_lod0/1.glb`：4,499 / 900 面（源 83,128 面）
  - `dry_branch_{a,b,c}_lod0/1.glb`：约 2,200 / 450 面（源约 5,600 面）
- 保留原始 Poly Haven PBR 贴图（diff/normal），在 Godot 中用冷灰褐 StandardMaterial 覆盖，MultiMesh 铺在草甸/林缘。

## 场景布置（`scripts/MapNZ.gd`）
- 主散点：42,000 棵（区域密度西部 0.92 / 中西部 0.56 / 东部 0.26，叠加树丛噪声、城镇周边增强，海拔 >420m 减弱，排除城镇 170m、道路 6.5m、水体）；
- 林下幼树：9,000 棵幼杉/幼松（1.6–4.2m）；
- 成片林带：3 个城镇外围各 16 个林带 + 78 个全图林带中心，约 18,000 棵，形成可见的冷杉/幼松树林；
- 树种高度：高冷杉 8.6–14.8m、幼松 5.0–10.2m、幼杉/幼松林下 1.6–5.4m，冷杉占 46%，幼松 26%，幼杉 28%；
- 枯木：约 460 根倒木 + 3 种枯枝各约 200 个，只放在平缓、非道路/水体/城镇区域；
- 总计呈现 **约 6.9 万个 Poly Haven 树公告板实例**，9 个 MultiMesh 节点（每个精灵变体一个），启动时间约 12s（含原有世界构建）。
- 镇内树木替换：
  - `scripts/LakesideStyle.gd` `_tree/_pine` 与 `scripts/TownLife.gd` `tree` 改为 Poly Haven 冷杉/幼松公告板；
  - `scripts/Meadow.gd` 的镇内树也切换为同一套公告板（`PolyTrees`）。
- 原生 ponga/cabbage/flax 灌木保留作湖岸/林下点缀。

## 文件
- `scripts/PolyTrees.gd`：精灵表信息、共享 quad 网格、材质缓存、实例节点辅助；
- `shaders/poly_tree_card.gdshader`：树公告板着色器；
- `assets/vegetation/polyhaven/sprites/*.png`：9 个树精灵（3 高冷杉 + 3 幼杉 + 3 幼松）；
- `assets/vegetation/polyhaven/meshes/*.glb`：倒木、枯枝 LOD；
- `assets/vegetation/polyhaven/textures/*`：枯木 PBR 贴图（针叶精灵已烘焙进 PNG）。

## 预览
- `docs/previews/environment/polyhaven_trees/conifer_closeup.png`
- `docs/previews/environment/polyhaven_trees/lakeside_groves.png`
- `docs/previews/environment/polyhaven_trees/lakeside_overview.png`
- `docs/previews/environment/polyhaven_trees/tussock_street.png`
- `docs/previews/environment/polyhaven_trees/southfield_foothills.png`
- `docs/previews/environment/polyhaven_trees/species_lineup.png`

## 回归测试
TownPhysicsTest 4、BuildGameplayTest 27、AxleTest 24、NZMapTest 42、DeepBuildTest 122、EditorGroundTest 239，全部 PASS。
