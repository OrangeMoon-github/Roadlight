# 树轮廓黑边修复 + 远景 LOD 优化 + 远近 LOD 自然过渡

## 问题
1. 树叶轮廓有黑边感，近距离已可见，远距离更明显；
2. 远处树 LOD 轮廓更重、观感更硬、效果粗糙；
3. 近景 3D 树与远景 billboard LOD 切换生硬，远处森林/行道树有跳变感。

## 根因
1. **图集透明区与半透明边缘被黑底预乘**：
   - `orchard_sprays.png`：91% 透明像素 RGB≈黑（均值 5.4），半透明边缘亮度只有不透明叶片的约 0.5 倍（alpha=0.25 的像素 RGB 恰为参考色的 1/4），是黑底预乘导出；
   - 新 `deciduous_lod_atlas.png` / `conifer_lod_atlas.png`：透明像素 RGB 100% 纯黑（均值 0）；
   - 线性过滤/mipmap 把黑色透明像素混入 alpha-cutout 边缘，直接形成一圈暗边；距离越远 mip 越低，暗边越重。
2. **远景 LOD 着色器与网格问题**：
   - LOD 网格是两片 90° 交叉面片：双倍过绘、俯视时有“X 翼”外扩轮廓；
   - LOD 法线使用整棵树一个球面场且边缘 `sx/sy` clamp 到 ±1.35，树冠轮廓处法线过度侧向 → 背光变暗，整圈成为深色轮廓；
   - LOD 自定义光照与近景叶团着色器不一致（缺少近景的宽柔光/暖透光/天空填充模型），阴影侧更暗。
3. **LOD 切换硬切**：
   - 行道树：近景 `visibility_range_end=98`、LOD `begin=90`，90–98m 两套网格同时完整绘制（重影/密度变厚），98m 后突然只剩 LOD；
   - MeadowGrove 远景林：按 58m（针叶）/78m（阔叶）硬切换 MultiMesh，无任何混合。

## 修复内容
### 1. 图集去黑边（`tools/bleed_tree_atlas_rgb.py`）
- 保持 alpha 通道完全不变；
- 对所有 `alpha < 230` 的像素（半透明抗锯齿边 + 全透明区），用**最近的不透明像素 RGB** 填充（distance transform 最近邻外扩），彻底消除黑底预乘暗边；
- 处理后 `orchard_sprays.png` / `deciduous_lod_atlas.png` / `conifer_lod_atlas.png` 的透明区平均 RGB 从 ~0–5 提升到 89–138，半透明边缘亮度恢复与不透明叶片一致；重新执行 `--headless --import` 更新 ctex。
- 工具可重复运行：`python3 tools/bleed_tree_atlas_rgb.py`。

### 2. 远景 LOD 重构（`shaders/deciduous_tree_lod.gdshader` + `VegetationArt.gd`）
- **单面 Y-billboard**：LOD 网格从两片交叉面片改为**一张面片**，顶点着色器用相机水平朝向将其转为面向相机的圆柱 billboard（树保持竖直）；消除交叉面重影/“X 翼”轮廓，几何与过绘减半；
- **柔和球体法线**：球面法线 clamp 到 ±1.0，压缩侧向分量并增加向上偏置：
  `NORMAL = normalize(vec3(sx*0.58, sy*0.34+0.42, nz*0.86))`；避免轮廓边缘法线过度侧向导致的一圈暗边；
- **光影与近景叶团统一**：LOD `light()` 改为与 `deciduous_leaf.gdshader` 相同的宽柔光 + 叶尖受光 + 暖色逆光 + 通过 `ATTENUATION` 透传的天空填充，并保留微量高光；LOD 不再比近景更暗/更硬；
- 纹理过滤改为 `filter_linear_mipmap_anisotropic`，`ALPHA_SCISSOR_THRESHOLD=0.32`，配合去黑边图集得到干净柔和的林冠轮廓。

### 3. 远近 LOD 互补抖动交叉淡出
- 近景落叶/针叶着色器与远景 LOD 着色器都根据树根到相机的距离计算同一 `lod_fade = 1 - smoothstep(fade_start, fade_end, d)`；
- 使用相同的屏幕空间抖动噪声（IGN dither）：
  - 近景：`noise > lod_fade` 的像素丢弃（保留比例 = `lod_fade`）；
  - 远景 LOD：`noise <= lod_fade` 的像素丢弃（保留比例 = `1 - lod_fade`）；
  - 每像素严格互补：过渡带内同一个像素只由近景或 LOD 之一绘制，避免两套叠加变暗/变厚，也避免跳变；
- 过渡距离：
  - 阔叶树：`58m → 82m` 交叉淡出（近景网格可见到 86m，LOD 从 54m 起可见）；
  - 针叶树：`42m → 60m` 交叉淡出（近景网格可见到 64m，LOD 从 38m 起可见）；
- `VegetationArt._attach_tree_lod()` 与 `MeadowGrove._update()` 同步改为**重叠可见范围**：过渡区间内近景与远景两套同时提交，由着色器互补抖动完成逐像素交接；
- 近景 `deciduous_leaf.gdshader` / `fir_needle.gdshader` 新增对应 uniforms，`_deci_leaf_material` / `_needle_material` / `_tree_lod_material` 设置对应距离参数。

## 效果与预览
- `docs/previews/environment/tree_lod_optimization/`
  - `before_street.png` / `after_street.png` / `compare_street.png`：近景街树叶轮廓（黑边消失、叶片更干净透亮）
  - `before_farlod.png` / `after_farlod.png` / `compare_farlod.png`：约 100m 远景城镇树列（LOD 轮廓黑圈消失、颜色与近景统一、单面 billboard 无交叉翼影）
  - `before_valley.png` / `after_valley.png` / `compare_valley.png`：湖岸远景树群与森林
  - `transition_42_58_72_88m.png`：开阔方向同一街树 42/58/72/88m 的过渡效果
  - `transition_50_62_70_78_88m.png`：50–88m 过渡序列
- 全部回归测试通过：TownPhysicsTest 34、BuildGameplayTest 27、AxleTest 24、NZMapTest 63、DeepBuildTest 122、EditorGroundTest 239。
- `NZMapTest` 同步更新森林测试：验证过渡带外每棵树只提交一次、过渡带内近景/LOD 成对重叠（互补抖动所需），远离后实例清空。
