# 草地方块闪烁修复 & 山间体积雾

## 1. 草地整方块闪烁修复（`scripts/GrassField.gd`）
### 原因
- **区块远景→近景升级有缺帧**：当远处草卡区块进入近景半径时，`_stream()` 先释放旧节点（`queue_free` 帧末生效），下一帧才重建，中间一整帧该 10m 方块没有草 → 方块闪一下。
- **草卡节点的整块可见性裁剪**：草卡节点带 `visibility_range`（按 3D 距离判断整块显隐），而着色器渐变按水平距离；跳跃改变相机高度使整块草卡一次性显隐。
- 近景草丛 LOD 节点阈值处缺少迟滞边距。

### 修复
- 区块升级改为**先建后换**：保留旧远处区块直到新节点 `add_child`，同帧再 `queue_free` 旧节点；`_pump()` 允许对 `near=false` 区块重建为近景。
- **所有草卡节点取消 `visibility_range`**：主草卡、150–300m 远景裙边、280–760m 地平线裙边全部只由着色器按水平距离渐隐/边缘随机消散，跳跃不再引起整块显隐；视锥裁剪仍由 AABB 处理。
- 近景草丛 LOD0/LOD1 增加迟滞边距（begin_margin=2.5、end_margin=3.5），18–19m 保持重叠。

## 2. 山间体积雾与体积云
山体雾气分两层实现：

### L1：贴地环境雾带（FogVolume 薄雾）
- 全局 `FogVolume`（World 形状）+ `shaders/mountain_fog.gdshader` 的第一层环境雾带：
  - 贴地 42–54m 平整薄雾带、宽过渡边、极弱噪声变化（0.94+0.06·n1），低密度冷灰蓝；
  - 烘焙遮罩 `mountain_fog_mask.bin` 的高山影响范围已下探到 **30–125m 高度**，山脚/山谷低处同样有薄雾带；低地与城镇由世界高度渐变保持清澈；
  - 只保留第一层，关闭了之前容易模糊成片的 FogVolume 云团密度（`cloud_strength=0`）。

### L2：山间积云层（直接搬用天空体积云，raymarch 重做）
- 新着色器 `shaders/mountain_clouds.gdshader` + 全屏叠加层 `MountainCloudOverlay`（`scripts/MapNZ.gd`）：
  - **完全复用天空体积云的资源与模型**：同一套烘焙 3D 噪声 `cloud_shape_128.bin`（Perlin-Worley）+ `cloud_detail_64.bin`（Worley）、同一套覆盖率重映射、高度梯度（平底圆顶积云）、Worley 细节侵蚀、5 步光学厚度 Beer-Powder 自阴影、HG 前向散射与多次散射补光；
  - **山间局部化云层（不是贴山高度带，也不是死板椭球）**：在世界高度 `cloud_base=140m` 到 `+520m` 的云层空间内，用软化后的山体邻近遮罩（`fog_mask` 2.6 级 mip 模糊）把云限制在山脉与周边山谷上方；2D 天气噪声（约 2.8km 尺度）决定云堤的聚散与缺口；3D Perlin-Worley（约 1.4km 尺度）+ Worley 细节（约 280m）形成完整立体积云团块，可漂浮在山脊前、山腰两侧，也可高出山峰剪影；
  - **真实体积与遮挡**：每像素从相机向场景深度做 50 步世界空间 raymarch，读取深度纹理手动遮挡：建筑与近处山体挡住后面的云，山前的云覆盖山体，云团前后通过 Beer 透射率互相遮挡；云内受光面白亮、厚云芯与背阴面冷蓝灰自阴影；
  - **动态与天气**：覆盖率/强度随 `haze`、阴雨 mood 和天空云量变化；云随风场缓慢飘移；黄金时刻太阳光使云顶偏暖、云底偏蓝紫。

## 预览
`docs/previews/environment/mountain_mist/`：
- `lakeside_peak_mist_morning.png`
- `lakeside_peak_mist_golden.png`
- `southfield_south_mist.png`
- `southfield_near_volumetric_mist.png`
- `tussock_east_mist.png`
（`docs/previews/environment/mountains/` 已同步）

## 回归测试
TownPhysicsTest 4、BuildGameplayTest 27、AxleTest 24、NZMapTest 42、DeepBuildTest 122、EditorGroundTest 239，全部 PASS。
