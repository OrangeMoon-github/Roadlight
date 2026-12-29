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

## 阴影稳定性/性能（后续追加）
- 关闭 SSIL（`env.ssil_enabled=false`）消除屏幕空间间接光噪点并减少 GPU 开销；
- 方向光改用稳定 PCF（`light_angular_distance=0`、`shadow_blur=1.6`、`max_distance=150`、`bias=.06`、`normal_bias=1.6`）；树/盆栽风摆冻结以保证阴影稳定。详见 `docs/design/shadow_stability.md`。

## 6. 第二轮零/低观感影响优化（水面倒视口、阴影分辨率、体积雾网格、CPU 冗余写入）
目标：在不改变画面观感的前提下进一步压低 GPU/CPU 帧时间（依据实地 1280×720、vsync 关闭、Lakeside 街景暖机后基准测试，Apple M3）。

### 6.1 水面倒视口自适应调度（最大收益，待机场景约省 20ms/帧）
- 旧逻辑：`WaterReflectionVP`（42% 分辨率、独立相机渲染镜像世界）每帧 `UPDATE_ALWAYS`；即使仰视天空或站立不动也在渲染，单帧约 20ms GPU 开销。
- 新逻辑（`MapNZ._update_water_surface`）：
  - **仰视门控**：相机高于水面且整个视锥最低射线都在水平面以上（`elev - half_fov > 0.02`）时，水面不可能入镜，直接 `UPDATE_DISABLED`，0 次渲染；
  - **自适应更新频率**（渲染帧统一用 `UPDATE_ONCE`，未更新帧保持禁用、保留上一帧纹理）：
    - 快速移动/大幅转头（每帧位移 >0.28m 或转角 >0.05rad）：**每帧更新**，倒影零延迟；
    - 行走/缓慢转动（位移 >0.012m 或转角 >0.003rad 或 FOV 变化）：**每 2 帧更新**（30Hz）；
    - 待机呼吸/静止（相机变化低于阈值）：**每 8 帧更新**（约 7.5Hz，仅保留云层缓动，倒影几乎不变）；
    - 传送/切换视角/尺寸变化（>3m 或 >0.5rad 或 FOV 突变）：立即强制更新；
  - `reflect_vp` 矩阵与水纹/云层纹理始终成对更新，跳过帧沿用上一次矩阵+纹理，不会出现错位；
  - 倒视相机 `cull_mask` 补回排除层 16（Quay 室内/玻璃/表面细节 1.4 万+ 小物件），低分辨率水面倒影中不可见，同时减少倒视口 draw call。
- 验证：仰视 30 帧内倒视口渲染次数 0、模式 `DISABLED`；湖面视角 `reflection_ready=true`、倒影正常显示云层/天空/岸线（`opt_water_reflection_lake.png`）。

### 6.2 阴影贴图 8192 → 4096（约省 9.3ms/帧）
- `project.godot`: `lights_and_shadows/directional_shadow/size=4096`（配合上轮 `shadow_blur=1.6`、`light_angular_distance=0`）。
- 实测（同静帧）：8192/4 splits 19.2fps（52.1ms）→ 4096/4 splits 23.4fps（42.8ms）；4096/2 splits 24.7fps（40.5ms，额外省约 2.3ms，但保留 4 splits 更接近原观感）。
- 观感对比（`opt_shadow_8192_vs_4096.png`）：软阴影形状、半影柔和度与遮挡关系一致；像素差主要来自 PCF 采样图案轻微变化，视觉上几乎不可分辨（因此未采用 2 splits 的额外收益）。
- 显存：阴影图集从 8192² 降到 4096²，显存占用与阴影光栅化填充率降为约 1/4。

### 6.3 体积雾体素网格 128×128 → 64×64（约省 2.9ms/帧）
- `project.godot`: `environment/volumetric_fog/volume_size=64`、`volume_depth=64`（Godot 默认档；原先 128 为最高档）。
- 实测（同静帧）：128 档 19.6fps（50.9ms）→ 64 档 20.8fps（48.0ms）；画面差异极小：平均通道差 0.49/255、>8 差异像素仅 0.69%，薄雾/体积光柔和过渡观感不变（`opt_volumetric_fog_128_vs_64.png`）。

### 6.4 CPU 冗余写入削减（零画面影响）
- `MapNZ._update_glass_camera()`：缓存上次相机变换/FOV，相机未变化时跳过 `affine_inverse()` 与 `RenderingServer.global_shader_parameter_set()`（待机/静止帧不再每帧更新）。
- `Hud.update_game()`：持枪腰射大圆准星仅在半径实际变化（开火扩张/回弹）时 `queue_redraw()`，稳定状态下每帧不再重绘 Control。

### 6.5 综合基准（Lakeside 街景，1280×720，vsync 关，暖机后）
| 场景/配置 | FPS | 帧时间 |
|---|---|---|
| 优化前（旧水面调度 + 8192 阴影 + 128 雾）待机呼吸 | 17.5 | 56.8–57.3ms |
| 优化前 仰视 / 关闭倒视口 | 27.5 | 36.4ms |
| **优化后 待机呼吸**（每 8 帧倒影 + 4096 阴影 + 64 雾） | **28.7–37.3** | **26.8–34.8ms** |
| 优化后 缓慢转动视角（每 2 帧倒影） | 27.7 | 36.1ms |
| 优化后 快速转头（每帧倒影） | 25.6 | 39.1ms |
| 优化后 仰视天空 | 倒视口 0 次渲染 | 与关闭倒视口同级 |

即：待机/常规视角约 **1.6× FPS**（帧时间 -40%），即使快速转头也比原先快约 45%；所有倒影、软阴影与体积雾的观感保持一致。

### 6.6 仍可选的后续优化（需接受轻微画面/延迟权衡）
- 2 splits 阴影：再省约 2.3ms，但中远阴影精度略有下降；
- 体积雾 64 已是默认档，继续降低会明显影响体积光质感；
- 山云全屏光线步进（`mountain_clouds.gdshader`）在当前街景视角占比 <1ms，但在开阔湖面/山景会升高；可在低优先级下做半分辨率/视锥门控；
- 为城镇建筑添加 `OccluderInstance3D` 遮挡体减少背后 draw call；
- 动态分辨率/FSR 会改变画面清晰度，本轮未采用。
