# 大片云影与云隙光 / 上帝光

## 需求
- 让天空云层在城镇、草地、地形、树木、建筑与道路上投下持续移动的**大片云影**；
- 在清晨/黄昏太阳接近地平线时，让阳光从云隙漏出形成明显的**云隙光柱 / 上帝光**。

## 实现

### 1. 统一云影场（共享天空云天气噪声）
- 现有云影场：沿太阳方向把地面点投影到云层中层高度（`cloud_shadow.z`），用 2D 天气噪声 `cloud_noise` 采样。
- 调整：
  - `_light()` 每帧把 `cloud_sun` 更新为**真实太阳方向**（之前材质里是固定常量），云影随日出日落方向变化；
  - 云影形状调整为 `weather*0.72 + detail*0.56 - 0.12`（提高 3.7× 细节噪声权重），云影斑块更接近天空云团尺度、边界更自然；
  - 云影强度 `cloud_shadow.w` 在原有天气预设 shadow 基础上 ×1.22（阴天/暴风更明显，晴空/夜晚自动收敛）。
- 所有材质统一从 `cloud_receiver()` 获取：`cloud_noise / cloud_wind / cloud_time / cloud_sun / cloud_shadow`，随天气、风、云演化实时更新。

### 2. 云影覆盖所有主要表面
- **Terrain3D 地形**（占据画面主体的草地/山坡）：Terrain3D 使用插件自有着色器，无法直接采云影，因此新增 **贴合地形的云影叠加网格**：
  - `_update_terrain_cloud_shadow()` 在相机周围生成 672m 见方、24m 网格（29×29=841 顶点）的世界空间网格，顶点高度用 `Terrain3D.data.get_height()` 贴合真实视觉地形 +0.10m；
  - `shaders/terrain_cloud_shadow.gdshader` 在顶点采样云影场，片元以冷色半透明（`shade_color=0.06,0.08,0.13`，最大混合 0.46）压暗地形/贴花草坪；
  - 网格位于道路/草叶/建筑之下，深度测试让它们保持自身着色，不重复压暗；相机移动超过 18m 才重建，平时零开销；层 20 从水面反射相机剔除，战斗测试场随 MapNZ 子节点一起隐藏。
- **树木/远景 LOD/花坛**：`deciduous_leaf`、`fir_needle`、`deciduous_tree_lod`、`planter_foliage` 新增顶点云影采样，片元冷色压暗 + 自定义光照中削弱直射/逆光（云影下树叶保持天空漫射填充，不发黑）。
- **城镇建筑/道具**：`quay.gdshader`（Quay 全部建筑）、`finish.gdshader`（车辆/道具涂装）接入云影；MapNZ 启动完成后 `_register_cloud_shadow_materials()` 自动遍历注册所有相关材质（当前约 31 个）。
- **道路/草地/涂装地面/水面/旧 ground/meadow**：原有 `cloud_cover()` 着色器增强响应（草地太阳衰减 0.38→0.58、反照率 0.11→0.20；道路/地形/草坪冷色压暗加强）。
- 云影完全跟随 `cloud_preset`（fair/clear/cloudy/overcast/storm/golden）、`weather_time` 风向演化；夜里随 `f` 系数淡出。

### 3. 云隙光 / 上帝光（`shaders/god_rays.gdshader`）
- 在现有屏幕空间径向散射层上扩展：
  - 每 4 条径向采样步（共 7 次）沿当前采样屏幕坐标反算世界视线方向，与云层中层求交，采样同一套 2D 云天气场（`cloud_cover_at_q`）；
  - 取当前点云量与相邻偏移点云量，只在**云边缘/云隙**处产生光源：`edge = smoothstep(0.12,0.55,neighbor_cloud) * smoothstep(0.35,0.85,gap)`，清晰天空不会产生整体泛光；
  - 径向累积生成从太阳放射出来的暖色光柱（`gap_color=1.0,0.86,0.62`，`gap_intensity=0.62`）；
  - 同时用云隙因子调制原有亮部采样（云下压暗、云隙增亮），保留原有建筑/树/山脊遮挡的径向光柱；
  - `_update_god_rays()` 每帧写入相机基向量/位置/tan(fov)/云参数；`cloud_gap_strength` 随太阳高度/金色时刻/天气 mood 变化（清晨黄昏最强，阴雨/夜晚降低/关闭）。
- 性能：云隙场以 1/4 采样频率、每次 4 次低分辨率纹理采样，总计开销很小；不新增体积步进 pass。

## 预览
`docs/previews/environment/cloud_shadows_rays/`
- `compare_cloud_shadow_lakeside_west.png`：同一云场快照下关闭/开启云影（湖岸草甸的大片云影边界与冷色压暗）
- `compare_cloud_shadow_road_north.png`：公路/路肩草地云影（阴影覆盖区明显变冷变暗）
- `compare_cloud_shadow_farlod.png`：城镇边缘/树列云影
- `compare_golden_cloud_gap.png`：金色时刻关闭/开启云隙光柱
- `golden_without_gap_rays.png` / `golden_with_gap_rays.png`
- `cloud_shadow_valley_on.png`：倾斜山谷地形上的云影叠加网格贴合验证

## 测试
- `NZMapTest` 新增：云影接收器覆盖树木/城镇建筑/道路/水面；地形云影过渡网格已生成并可见；云隙光 uniform 已绑定。
- 全部回归测试：TownPhysicsTest 34、BuildGameplayTest 27、AxleTest 24、NZMapTest 69、DeepBuildTest 122、EditorGroundTest 239 PASS。
