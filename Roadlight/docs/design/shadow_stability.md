# 阴影边缘稳定性修复（Shadow Stability）

## 为什么阴影边缘一直在动/不稳定
排查发现是多个原因叠加（均已在代码中逐项处理）：

1. **树/灌木风摆着色器同时驱动阴影贴图（主因）**
   - `deciduous_leaf.gdshader`（街道阔叶树叶片卡片）、`deciduous_bark`、`fir_needle/fir_bark`、`planter_foliage`（花坛灌木）、`poly_tree_card`（Poly Haven 针叶树卡片）、`foliage` 在 `vertex()` 中使用 `TIME` 做风摆/叶片抖动；
   - 这些树/盆栽的网格 `cast_shadow=ON`；Godot 的方向光阴影 pass 复用同一个顶点着色器（Godot 4.4.1 没有 `IN_SHADOW_PASS` 内置量，无法在着色器里只关闭阴影通道的风摆），所以叶片的阴影轮廓每帧都在颤动，阴影边缘持续"游动"。
   - 实测原始画面静态相机 0.5s 帧差：树区域 22.7% 像素差 >8，RV 受影区域 10.2%，建筑 5.3%。
2. **PCSS 软阴影噪声（`light_angular_distance=.32`）**
   - 大角度柔化 + 最高档 soft shadow filter 会产生带抖动采样的半影，在细碎叶片/建筑边缘表现为闪烁的软边。
3. **阴影偏移过大（`shadow_bias=.12` / `shadow_normal_bias=2.6`）**
   - 高法线偏移会让阴影caster沿法线滑移，视角微动时接触处/边缘来回跳动、脱离接触点。
4. **SSIL 屏幕空间间接光噪声**
   - `ssil_enabled=true`（强度 0.78、normal_rejection 1.0）没有 TAA 平滑，随镜头/树叶微动在阴影边缘产生细碎噪点，同时消耗 GPU。
5. **其他次要因素**
   - 方向光最大距离 190m + 分段 `.08/.22/.48`，近处阴影贴图密度偏低；
   - 12 分钟日周期让太阳方向以约 0.5°/s 连续变化，阴影本身会非常缓慢地自然移动（不是抖动）；待机呼吸/镜头微小晃动也会让整个画面产生亚像素位移（`bob_scale=0` 可关闭行走/待机镜头晃动）。

## 已做的优化
### 1. 冻结会投影的树/灌木风摆（稳定 80%+ 的抖动）
- `deciduous_leaf`、`deciduous_bark`、`fir_bark`、`fir_needle`、`planter_foliage`、`poly_tree_card`、`foliage` 的 `vertex()` 去掉所有 `TIME` 项，改为**静态空间姿态**（保留基于 `phase` 的自然弯曲/层次，不随时间动）；树冠和树干不再每帧改变阴影轮廓。
- 草地/草卡/草甸（`grass`、`grass_card`、`meadow`，`cast_shadow=0`，不参与阴影）仍保留风摆动画，地面植被依然有风感。
- 说明：Godot 4.4.1 无 `IN_SHADOW_PASS`，无法只冻结阴影 pass；若未来需要"叶子可见风摆 + 阴影静止"，需要额外的静态阴影代理网格（shadow proxy）方案。

### 2. 方向光阴影参数（`scripts/MapNZ.gd::_build_environment`）
| 参数 | 旧值 | 新值 | 目的 |
|---|---|---|---|
| `directional_shadow_max_distance` | 190 | **150** | 提升近处阴影像素密度，减少 texel 游动 |
| `directional_shadow_split_1/2/3` | .08/.22/.48 | **.09/.24/.50** | 近景/中景分配更均衡 |
| `shadow_bias` | .12 | **.06** | 边缘贴合接触面，减少滑移 |
| `shadow_normal_bias` | 2.6 | **1.6** | 减少沿法线的 peter-panning/脉冲 |
| `light_angular_distance` | .32 | **0.0** | 关闭噪声 PCSS 半影采样，改用稳定 PCF |
| `shadow_blur` | 1.0 | **1.6** | 更柔和平滑的 PCF 边缘 |
| `env.ssil_enabled` | true | **false** | 去掉屏幕空间间接光噪点，同时省 GPU |

（保留 `shadow_enabled`、`directional_shadow_size=8192`、`soft_shadow_filter_quality=4`、`blend_splits=true`、SSAO、SSR、MSAA 2x。）

## 验证（静态相机 0.5s 帧差，关闭胶片颗粒；区域像素最大通道差 >8 的比例）
| 阶段 | 全画面 mean / >8% | 树区域 | RV 受影区 | 建筑 | 路面 |
|---|---|---|---|---|---|
| 修复前（风摆树 + 旧阴影参数） | 3.648 / 11.06% | 12.64 / 22.7% | 5.97 / 10.2% | 2.93 / 5.3% | 1.04 / 0.1% |
| 仅冻结树风摆（旧阴影参数） | 1.848 / 4.19% | 1.09 / 1.7% | 0.70 / 0.3% | 0.66 / 0.1% | 0.86 / 0.0% |
| **最终（冻结 + 新阴影参数 + 关 SSIL）** | **1.813 / 3.98%** | **1.13 / 1.8%** | **0.64 / 0.0%** | **0.65 / 0.1%** | **0.85 / 0.0%** |

- 最终剩余 3.98% 差异几乎全部来自**天空云层动画**（天空区域 27.7%）；树/建筑/路面阴影边缘的帧差已降到接近 0。
- 待机呼吸镜头（Main 正常处理、站立不动）时整画面会有 13.5% 的像素差（mean≈5.97），这是镜头呼吸微动带来的全画面亚像素位移，不是阴影贴图抖动；如需要完全静止，可在视角设置把「行走晃动」调到 0%（`bob_scale=0`）或关闭日周期。
- 视觉检查：`after_stable_static.png` 中远景树影/RV 阴影没有闪烁噪边或明显阴影痤疮，边缘柔和。

## 如果仍然想进一步处理
- **太阳自然移动**：日周期 720s/天 → 太阳约 0.5°/s，阴影会缓慢平移（自然现象）；想完全静止可 `desert.set_day_cycle_enabled(false)` 或把 `day_length` 调大。
- **静态阴影代理**：若必须保留树叶风摆同时阴影稳定，可为树冠生成低面数静态 shadow-only proxy（可见叶片 `cast_shadow=OFF`，代理仅投影）。
- **更强柔化**：`sun.shadow_blur` 可提高到 2.0–2.5、`directional_shadow_max_distance` 可降到 120，但过软会失去接触感。
- **性能**：SSIL 关闭本身已节省一部分开销；若仍觉得阴影开销高，可把 `directional_shadow/size` 从 8192 降到 4096 并配合 blur 1.6–2.0。

## 预览（`docs/previews/shadow_stability/`）
- `before_unstable.png`：修复前（风摆树影 + 旧参数）
- `after_stable_static.png`：修复后（静态树冠 + 新阴影参数 + SSIL 关闭）
- `before_after_compare.png`：同一区域局部对比（BEFORE / AFTER）

## 阴影绘制距离与树木阴影延伸（150m → 200m → 220m + 阴影代理）
- 太阳平行光 `directional_shadow_max_distance`: **150 → 200 → 220m**；
- 前三段级联的实际分裂距离保持约 **13.5m / 36m / 75m**（`split_1=.06136`、`split_2=.16364`、`split_3=.34091`，相对 220m 最大距离）；仅第 4 段级联从 75–150m 延伸到 **75–220m**；
- 阴影偏移、法线偏移、blur、过渡起点比例（`fade_start=.85`，约 **187–220m** 淡出）与 4096 阴影图集保持不变；
- **树木阴影代理（解决“稍微远一点就没树影”）**：
  - 之前近景 3D 树在 LOD 切换后会停止投射阴影：落叶树近景网格在约 86m 截止、针叶约 64m，之后只剩不投影的 billboard LOD，导致 86m 外树木完全没有阴影，即使太阳阴影距离已到 200m；
  - 新增低成本 **shadows-only 代理几何**（`GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY`，仅进入阴影图、不参与颜色绘制/反射）：
    - 行道树：`VegetationArt._add_tree_shadow_proxy()`，按树 AABB 生成低模球冠（落叶）/圆锥（针叶）；
    - 森林：`MeadowGrove` 新增 `ShadowCanopy`（低模球体）与 `ShadowCone`（8 边圆锥）两个 MultiMesh 阴影批次，按树种类本地变换批量投射；
  - 代理可见距离：落叶 **78–220m**、针叶 **56–220m**，与近景网格截止（86m/64m）保留约 8m 重叠避免阴影断层；代理低位/低面数，实测山谷视角约 161 + 31 个代理实例，性能开销很小；
- 前后对比预览：`docs/previews/environment/shadow_distance/`
  - `compare_valley.png`、`compare_farlod.png`（150m → 200m 阴影距离）
  - `compare_tree_shadow_valley.png`、`compare_tree_shadow_farlod.png`（近景截止 → 220m 代理阴影）
  - `tree_shadow_proxy_on_off.png`（冻结云层同帧开关阴影代理：远处树列在草地上出现对应斜向树影）
- 回归测试全部通过（TownPhysicsTest 34、BuildGameplayTest 27、AxleTest 24、NZMapTest 66、DeepBuildTest 122、EditorGroundTest 239）。
