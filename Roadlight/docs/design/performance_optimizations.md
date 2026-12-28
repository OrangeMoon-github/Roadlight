# 性能优化（不改动游戏画面）

本轮在保持画面观感不变的前提下做了三项针对性优化：

## 1. 玻璃 SSR：消除每像素两次 mat4 求逆
- 旧实现：每个玻璃像素在片元着色器中执行 `inverse(INV_VIEW_MATRIX)` 与 `inverse(INV_PROJECTION_MATRIX)` 后再进行 18 步反射射线步进，矩阵求逆的开销远高于采样本身。
- 新实现：
  - `project.godot` 新增 mat4 全局着色器参数 `glass_view_m`、`glass_proj_m`；
  - `MapNZ._process()` 每帧调用 `_update_glass_camera()`，从当前相机写入 `cam.global_transform.affine_inverse()` 与 `cam.get_camera_projection()`（每帧仅一次 CPU 矩阵运算）；
  - 4 个玻璃着色器直接使用 `glass_view_m` / `glass_proj_m`，片元中不再有任何 `inverse(mat4)`；射线步进逻辑、命中检测与采样结果与之前一致，画面不变。
- 优势：阴影/反射像素越多的场景（整排大橱窗）收益越高，降低了玻璃覆盖像素的 ALU 压力。

## 2. 树木网格合并表面，减少 draw call
- 去除树根后，将新小圆柱花坛（木条 + 金属包边 + 土面 + 石子）统一用 `planter_body.gdshader`（由 UV.x 区分木/金属 finish、顶点色供色）烘焙进**一个表面**。
- 落叶树表面数由 4（树皮 / 叶片 / 土壤 / 石子）降为 **3（树皮 / 叶片 / 花坛）**；每棵街树少 1 次 draw call，且 8 个变体网格继续共享缓存，叶片与树皮材质共享。

## 3. 夜间灯光更新跳过冗余属性写入
- `MapNZ._light()` 每帧遍历 143 盏夜间灯；此前每帧无条件写入 `light_energy` / `omni_range` / `light_volumetric_fog_energy`。
- 现在仅在目标值与当前值差超过阈值（energy 0.0005、range/fog 0.002）时才写入，白天灯光恒定/夜晚缓慢渐变时大幅减少 RenderingServer 属性更新；差异远低于可感知阈值，画面保持不变。

## 验证
- 全部测试通过：TownPhysicsTest 34、BuildGameplayTest 27、AxleTest 24、NZMapTest 57、DeepBuildTest 122、EditorGroundTest 239（全部 exit 0，无失败）。
- 捕获验证：树木花坛/玻璃画面与预期一致，着色器无编译错误。

## 4. 远景平面树 LOD + 野外树去花坛
- 落叶树 >90m 切换为 4 三角面的交叉双平面图集 LOD（由当前 3D 树渲染生成），3D 树可见距离收至 98m，远景绘制开销大幅下降且轮廓/光照连续；
- 野外/公园/地标树改用无花坛网格变体，每棵少一个 planter 表面（约 1.2k 三角面），人行道行道树保留花坛。
- 详见 `docs/design/tree_far_lod.md`。

## 5. 远景城镇 LOD、玻璃远景降级与视角外剔除（2026-12-28）
### 5.1 Quay 建筑远景 LOD
- 离线工具 `tools/bake_quay_lod.gd/.tscn` 对 10 栋主要建筑外壳做 0.6m 顶点聚类简化，生成 `assets/quay/{id}_shell_lod.res`：总面数 **326,318 → 30,793 tris（约 -90.6%）**；保留代表顶点法线/UV/顶点色，运行时复用同一 `quay.gdshader` 漆面材质，轮廓与配色一致。
- `scripts/Quay.gd`：完整外壳 0–95m，远景 LOD 88–650m 接替（仍投影以保留中远距离建筑阴影）；房间/玻璃/细节/lamp 玻璃/接触阴影显示距离收紧：room 96→72m、glass 155→105m、detail 155→125m、lamp 185→140m、contact shadow 180→140m、avenue fill 260→220m。
### 5.2 玻璃详细反射的远景降级
- 4 个玻璃着色器统一加入距离自适应 SSR：
  - <42m：完整 18 步屏幕空间倒影；
  - 42–68m：9 步、步长 ×1.55、强度 0.80（远处橱窗像素很小，倒影近似）；
  - >68m：不再执行 SSR（0 次深度步进），仅保留天空反射与阳光高光；玻璃节点本身 >105m 不绘制。
- 远景城镇橱窗因此不再进行详细镜面倒影计算。
### 5.3 城镇静态细节自动远距剔除 + 视觉层
- 地图构建完成后新增 `MapNZ._apply_town_detail_culling()`：
  - 遍历所有没有显式 `visibility_range` 的静态 MeshInstance3D，按 AABB 最大尺寸分配显示距离：≤0.55m→58m、≤1.1m→80m、≤2m→110m、≤3.5m→140m、≤6m→185m、≤11m→230m；大型建筑/道路/地形/水保持原样；
  - 室内/吧台/酒桶等命名细节（Interior/backbar/counter/keg/smoker/still/umbrella/beer_mug）按尺寸 48–90m 提前剔除；
  - 这些物件与 Quay room/glass/detail 等移动到视觉层 **16**：主相机默认包含全部 20 层，不受影响；水面反射相机 cull_mask 排除 16（`~(4|8|16)`），不再重复渲染 1.4 万多个小物件/室内陈设/玻璃；房车后视镜相机显式加回 16，保持镜中观感。
- 实测：14,742 个 MeshInstance3D 中 14,153 个具备显式显示距离；13,983 个细节对象进入层 16。
### 5.4 摄像机视角外剔除
- **Godot 内置视锥剔除**：所有 MeshInstance3D/MultiMesh 默认按 AABB 做相机视锥剔除（本来已生效，之前的远树/草/地形 LOD 也依赖它）。
- 新增/加强的自定义视角外与远景剔除：
  1. 水面反射相机的水面以上视锥门控：当主相机整个视锥都朝地平线以上（`pitch - half_fov ≥ 0.03`）时，水面平面不可能入镜，直接 `UPDATE_DISABLED` 暂停渲染额外的镜像世界视口，重新朝下时恢复 `UPDATE_ALWAYS`；
  2. 水面反射相机排除层 16（室内/玻璃/表面细节/小道具）与水体层 8、层 4，显著降低额外视口的绘制量；
  3. 远景平面树 LOD（90–460m，4 三角面）、Quay 建筑外壳远景 LOD、静态细节距离剔除与玻璃 SSR 距离降级共同降低视锥内远景开销；
  4. 草甸/草地/地形已有自己的 LOD 与流式半径（GrassField、Meadow、Terrain3D）。
- **尚未做**：真正的遮挡剔除（`OccluderInstance3D` / 深度金字塔遮挡）与逐脚本视锥剔除；当前主要依靠引擎视锥剔除 + 距离/LOD/层过滤。若后续还需要进一步压 CPU/GPU，可给主要建筑加简化 Box/墙面遮挡体或做渲染统计后再定位。

### 5.5 预览与验证
- `docs/previews/environment/performance/`：`near_full_detail.png`（近景细节不变）、`mid_town.png`（中景）、`far_town_far_lod.png`（>130m 远景：Quay 外壳已切简化 LOD，玻璃/细节不绘制）。
- 全部测试通过：TownPhysicsTest 34、BuildGameplayTest 27、AxleTest 24、NZMapTest 57、DeepBuildTest 122、EditorGroundTest 239（全部 exit 0，无失败）。
