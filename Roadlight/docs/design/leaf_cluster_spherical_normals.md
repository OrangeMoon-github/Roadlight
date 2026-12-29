# 叶团球体法线（Leaf-cluster spherical normals）

## 需求
新树冠由多个叶团（`_crown`）组成，原本叶片法线主要来自各 frond 的法线提示 + 整树径向混合，叶团内部明暗仍偏碎、叶团之间的圆润体积感不足。加入**叶团球体法线**：每个叶团按自己中心/半径生成椭球梯度法线，让整个叶团像一颗柔软球体一样受光。

## 实现（`scripts/VegetationArt.gd`）
### 1. `_frond()` 增加叶团中心与半径参数
```
_frond(..., normal, tone, sphere_center, sphere_r)
```
对每个叶片顶点 `p` 计算叶团局部椭球方向：
```
sph = normalize( (p.x - c.x)/r.x, (p.y - c.y)/r.y, (p.z - c.z)/r.z )
detail = 原 frond 细节法线
normal = normalize( sph * 0.88 + detail * 0.12 + UP * 0.04 )
```
- 88% 球面法线保证整个叶团共享连续渐变（顶部迎光、侧面过渡、底部背光）；
- 12% frond 细节保留叶片方向感与层次，不至于完全塑料球；
- 4% 向上偏置让树冠/灌木更易读、柔和。
### 2. `_crown()` 所有叶团调用传入各自中心/半径
- 核心闭合叶、外层放射叶、二层 tip 叶都使用同一个 `(center, r)` 椭球；
- 相邻/补缝叶团（如 `end.lerp(pivot,.55)... crown_r*.75`）使用自己的中心/半径；
- Rowan 额外 frond 也传入对应叶团中心与 `crown_r`；
- 灌木/花坛的 `_crown`（`planter_foliage` 着色器）也自动获得同样的叶团球体法线。
### 3. `_soften_normals()` 保留叶团球体主调
原来将法线与整树径向大量混合（0.71/0.49），现在改为：
```
normals[i] = normalize( cluster_normal * 0.84 + whole_tree_radial * 0.16 + UP * 0.05 )
```
只保留少量整树径向统一光照方向，避免不同叶团各照各的；颜色天空暴露烘培保持不变。
### 4. 着色器
- `shaders/deciduous_leaf.gdshader`：继续通过 `MODELVIEW_NORMAL_MATRIX * NORMAL` 使用烘焙好的叶团球体法线（注释已说明）；
- 远景落叶树 LOD (`deciduous_tree_lod.gdshader`) 原本已有 view-space 球形法线场；针叶树保持现有 canopy normal hints。

## 效果与预览
- 机位：Lakeside 主街同一树冠，16.1 晚午侧光，关闭 HUD/胶片颗粒；
- 预览：`docs/previews/environment/leaf_cluster_normals/`
  - `before_street.png` / `after_street.png`
  - `compare_street.png`（左右对比）
  - `before_under_crown.png` / `after_under_crown.png`
- 观感：树冠各叶团明暗由碎卡片状变为连续的圆润球面渐变，受光面更整、暗部更稳定，整体更蓬松柔和；灌木/花坛叶团同步受益。
- 全部回归测试通过：TownPhysicsTest 34、BuildGameplayTest 27、AxleTest 24、NZMapTest 62、DeepBuildTest 122、EditorGroundTest 239。
