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
- 全部测试通过：TownPhysicsTest 33、BuildGameplayTest 27、AxleTest 24、NZMapTest 42、DeepBuildTest 122、EditorGroundTest 239。
- 捕获验证：树木花坛/玻璃画面与预期一致，着色器无编译错误。

## 4. 远景平面树 LOD + 野外树去花坛
- 落叶树 >90m 切换为 4 三角面的交叉双平面图集 LOD（由当前 3D 树渲染生成），3D 树可见距离收至 98m，远景绘制开销大幅下降且轮廓/光照连续；
- 野外/公园/地标树改用无花坛网格变体，每棵少一个 planter 表面（约 1.2k 三角面），人行道行道树保留花坛。
- 详见 `docs/design/tree_far_lod.md`。
