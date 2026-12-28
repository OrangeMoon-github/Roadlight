# 平面远景树 LOD（由当前 3D 落叶树生成）

## 目标
1. 野外/公园/湖岸/地标树不再套小圆柱花坛，只有人行道行道树保留金属包边花坛；
2. 以当前 3D 落叶树为源生成**平面远景树 LOD**，在远距离用极低面数保持当前树的轮廓、配色与球面光照观感。

## 1. 花坛范围调整
- `VegetationArt._get_deciduous(variant, with_planter)` / `deciduous(..., with_planter:=false)` 支持带/不带花坛两套缓存网格（同一造型变体）：
  - **带花坛**（3 个表面：树皮/叶片/花坛）：仅 `TownBuilder._build_lakeside()` 的人行道行道树（`x=±6.12` 的 10 对街树，调用 `TownLife.tree(..., true)`）；
  - **不带花坛**（2 个表面：树皮/叶片）：外圈草地树行（`x≈±40`）、13 棵野外/地标树、`LakesideStyle._tree()` 的湖岸/公园/营地/地标树，以及 `LakesideStyle` 中直接调用 `TownLife.tree` 的树木；`_big_tree_planter` 自带大石花坛，内部不再套小花坛。
- 野外树网格因此少 1 个表面/约 1.2k 三角面，也更自然。

## 2. 远景树 LOD 图集（从当前 3D 树渲染）
- 工具：`tools/gen_deciduous_lod.gd` + `tools/gen_deciduous_lod.tscn`（窗口渲染运行一次即可重新生成）：
  - 取 8 个造型变体的无花坛 3D 网格（`_get_deciduous(v, false)`），用正交相机正视渲染（无光照平涂：树皮贴图 unshaded + 平整叶片图集 alpha scissor，确保贴图不带预绘阴影/光照，树皮保留手绘纹理）；
  - 统一取景框：局部树单位下高 `8.2`、宽 `8.2 * 512/768 ≈ 5.467`、底 `y=-0.25`、中心 `y=3.85`，4×2 图集，每格 512×768，输出 `assets/textures/vegetation/deciduous_lod_atlas.png`（2048×1536，透明底）；
  - 预览：`docs/previews/environment/vegetation/deciduous_tree_lod_atlas_preview.png`；8 格分别是白桦/山杨/椴树/花楸 × 2 个造型（含弯曲树干、无叶团/半透明效果，与 3D 轮廓一致）。

## 3. 运行时平面 LOD（交叉双面片）
- `VegetationArt._get_deci_lod_mesh(variant)`：
  - 每个变体生成 2 张呈 90° 交叉的竖直平面（共 **4 个三角面**，相对于完整 3D 树 5–6 千三角面大幅降低）；
  - UV 映射到图集对应 4×2 单元，局部尺寸与渲染取景框完全一致，作为 3D 树的子节点继承树的缩放/朝向，位置自然对齐。
- `deciduous()` 中：
  - 完整 3D 树：`visibility_range_end=98m`（保留近/中景球面法线、叶缘细节、花坛、投影）；
  - 子节点 `DeciduousFarLOD`：`visibility_range_begin=90m`、`end=460m`，`cast_shadow=OFF`，交叉平面 LOD 在远处接管绘制；90–98m 小范围重叠避免跳变；
- 着色器 `shaders/deciduous_tree_lod.gdshader`：
  - 采样 LOD 图集 `lod_tex`，`ALPHA_SCISSOR_THRESHOLD=0.28` 裁切透明底；
  - **相机空间球面法线重建**：按片元相对树冠中心（局部 `y=3.85`，半径约 `2.05*scale`）在相机右/上方向的偏移构造 view-space 球面法线，两张交叉平面得到一致的受光，不会出现片之间明暗分界；
  - `light()` 使用与叶片一致的软包裹漫反射 + 暖绿逆光透射 + 柔和太阳高光，随太阳/时间/夜晚路灯自动变化，无需烘焙光照。
- 性能收益：>90m 的每棵落叶树从 2–3 个表面（5.3k–6.1k / 无花坛约 4.1k–4.9k 三角面）降为 1 个平面材质表面（4 三角面），仍共享 8 个缓存网格；同时野外树因无花坛表面减少 draw call。

## 预览（`docs/previews/environment/vegetation/`）
- `deciduous_tree_lod_atlas_preview.png`：由当前 8 个 3D 树变体渲染的远景 LOD 图集
- `tree_far_lod_zoom.png`：长焦（约 95m 外）观察平面 LOD，轮廓/配色/受光与 3D 树一致
- `tree_far_lod_hill.png`：远景俯瞰湖滨镇，远处树行使用平面 LOD
- `wild_tree_no_planter.png`：野外树（原外圈树行）不再有花坛
- `street_tree_planter.png`：人行道行道树仍保留金属包边小圆柱花坛

## 回归测试
TownPhysicsTest 33、BuildGameplayTest 27、AxleTest 24、NZMapTest 42、DeepBuildTest 122、EditorGroundTest 239，全部 PASS。
