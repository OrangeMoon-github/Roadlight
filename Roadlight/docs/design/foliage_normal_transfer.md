# 落叶树法线传递（树冠椭球 + 叶团局部球）

## 概念
树叶法线传递（spherical / foliage normal transfer）不改变叶片位置与轮廓，只修改叶片网格的顶点法线：
- **树冠级代理**：在整棵树的树冠外包一个拟合椭球，所有叶片顶点先拿到“从树冠中心向外”的球面法线，让整棵树像一团完整的柔软体受光；
- **叶团级代理**：每根主枝（连同其细枝、叶片）视为一个叶团，单独拟合局部椭球，再把局部球面法线与树冠法线混合，使每个叶团有自己的圆润体积和受光面。

数学上从球/椭球表面传递法线等价于解析计算：
- 球体：`normalize(p - center)`
- 椭球：`normalize((p - center) / radii²)`
无需运行时射线检测或额外贴图；在生成 8 个缓存树网格变体时一次性计算，运行时零开销。

## 实现（`scripts/VegetationArt.gd`）
- `_ellipsoid_normal(p, c, r, fallback)`：按椭球梯度求向外法线。
- `_apply_leaf_normal_transfer(nv, nn, clusters)`：
  1. 用全部叶片顶点包围盒求整树冠中心 `gc` 与半轴 `gr`（对过平轴保证至少 52% 最大半轴，避免法线塌缩）；
  2. 先把所有叶片顶点法线设为树冠椭球法线；
  3. 对每个叶团（记录其叶片顶点区间）：用该区间的包围盒求局部中心 `cc` 与半轴 `cr`（最小半轴 = 40% 最大半轴 + 0.04 余量，保证叶团是圆润体积），逐顶点计算：
     `n_cluster = 椭球法线(p, cc, cr)`，`n_crown = 椭球法线(p, gc, gr)`，
     `n = normalize(n_cluster * w + n_crown * (1 - w))`；
     主枝叶团权重 `w = 0.74`，树梢中央领导梢叶团 `w = 0.42`（更贴近整树树冠方向）。
  4. 每张叶片卡片的 4 个顶点获得各自插值的球面法线，不再使用卡片面法线（旧 `_add_card` 的 `face_n*0.16` 不再影响落叶树）。
- 松树/灌木/花坛植物仍使用原有面法线路径，不受影响。

## 配合改动：适度补叶
球面法线让树冠受光更整体后，树冠外缘/枝梢略作加密，让轮廓更饱满：
- 细枝最外位点 (`ci==3`) 约 72% 概率增加第三张交叉叶片卡；
- 长主枝 (`L>0.72`) 的内侧与末端位点 (0.18 / 0.90) 增加第三张叶片卡；
- 树梢领导梢叶片卡 16 → 18 张。
- 每树叶片卡片由约 840–1048 提升到 **910–1120 张**，三角面约 **5.3k–6.1k**，8 个缓存变体生成约 0.1s（仅加载时一次）。

## 视觉结果
- 树冠整体呈现统一的球面受光：向光侧明亮饱和，背光侧平滑转暗，不再出现一张张卡片的平面明暗突变；
- 叶团局部球让每根主枝叶簇有柔和的团块立体感；
- 叶片贴图已完全平涂（无受光面/高光/阴影层/深浅叶混色），明暗全部来自球面法线传递 + 真实方向光阴影/SSAO，地面叶影清晰；
- 黄金时刻逆光透光、夜晚路灯光照随球面法线过渡更自然；
- 风摆与颤动只位移顶点，法线稳定不闪烁。

## 灌木法线传递
- `_get_shrub_mesh()` 同样接入 `_apply_leaf_normal_transfer(v, n, leaf_clumps, leaf_v_start)`：
  - 先记录木质茎干顶点结束位置 `leaf_v_start`（茎干保持原管状法线不受影响），之后的叶片、蕨叶、草丛与花卡全部参与法线传递；
  - 以全部灌木冠叶片顶点拟合整株椭球法线作为基础；
  - 5 个分层叶团（每团 2 张叶片卡）各自拟合局部椭球，与灌木冠法线按 0.72 / 0.28 混合；
  - 蕨叶、草丛、花卡采用整株灌木冠椭球法线，使花丛与灌木整体统一受光；
  - 仅在生成 3 种株型 × 花色的缓存网格时计算一次，运行时零开销。
- 效果：灌木呈现圆润的整体受光体积（向光侧统一明亮、背光侧平滑转暗），叶团间有柔和层次；木质茎干与地面投影保持原样。

## 叶片轻微透明（slight transparency）
- 已回退此前的叶缘透光叠加效果；
- 改为让叶片整体**稍微带点透明**：`deciduous_leaf.gdshader` 使用 `depth_prepass_alpha, blend_mix`，新增 `leaf_opacity`，各树种 0.85–0.88（白桦 0.86、山杨 0.85、椴树 0.88、花楸 0.88）；
- `ALPHA_SCISSOR_THRESHOLD = alpha_cut / leaf_opacity`，保证轮廓裁切阈值与原 `alpha_cut=0.30` 对应的剪影不变；
- `ALPHA = tex.a * leaf_opacity`，叶片内部约有 12–15% 透明度，背景/天空会轻微透出，叶缘有自然柔和过渡；
- 深度预通道（`depth_prepass_alpha`）确保同树/相邻叶片重叠时按最近叶片正确遮挡，不会产生逐卡片的透明排序错乱；阴影仍按 alpha 裁切投射。

## 预览
`docs/previews/environment/vegetation/`：
- `tree_closeup_noon.png`：近景树冠球面法线与叶团层次
- `cafe_sidewalk_noon.png`、`street_noon.png`、`plaza_street_noon.png`：街景中的整体树冠
- `golden_hour_street.png`：黄金时刻逆光下的树冠体积感
- `shrub_normal_transfer_noon.png`、`shrub_normal_transfer_golden.png`：灌木球面法线传递正午/黄金时刻效果
- `cafe_night_normals_noon.png`：夜晚路灯光下的球面法线过渡

## 回归测试
TownPhysicsTest 33、BuildGameplayTest 27、AxleTest 24、NZMapTest 42、DeepBuildTest 122、EditorGroundTest 239，全部 PASS。


