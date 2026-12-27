# 茶色草地与平地—山地材质过渡

参考目标：参考图中的**茶褐/麦金色干草地**（不是鲜绿色草坪），以及平缓草地→金色草丘→碎石坡→岩壁/雪山的自然渐变过渡。

## 1. 茶色草地系统
- 贴图重生成（`tools/gen_ground_art.py` + `tools/gen_ground_pbr.py`）：
  - `grass_handpainted_albedo.png` / `painted_grass_albedo.png` 改为低饱和茶褐/麦金色系：深茶褐 `#62573a`、茶棕 `#87764a`、麦金 `#a08a57` / `#b89e63`、橄榄茶 `#807c4d`；
  - 草叶笔触降低明暗对比，避免远景出现脏乱深色草叶图案；保留少量奶白/淡黄野花作点缀。
  - 该贴图同时驱动地形 pasture 图层与城镇草坪贴花（`PaintedGround` 的 `lawn`），因此野外草地与镇内草坪统一为茶色。
- `assets/terrain/layers/tussock_alb.png` 同步调暖调柔为茶金草丘，tint 与 pasture 协调；`T3D_LAYER_TINTS` 中 pasture/tussock 调为中性偏暖的茶色，scree 略暖以贴合土色山脚。
- 草叶与草卡：
  - `scripts/GrassField.gd` 的 `PALETTE` 改为 7 阶茶褐→麦金渐变；
  - `shaders/grass.gdshader` 与 `shaders/grass_card.gdshader` 的色块漂移改为橄榄茶/麦金漂移，逆光透光改为暖金而非绿色；
  - `tools/gen_grass_card_art.py` 重绘草卡为茶色系（`grass_card_tuft.png`）。
- `scripts/Meadow.gd` 溪边草丛的干/湿色板也同步为茶色与橄榄茶色，避免镇边残留绿色草丛。
- 树木、灌木保持原有绿色，作为茶色原野上的自然对比。

## 2. 平地与山地衔接优化
### 几何过渡
- 三片远景雪山（南/东/东北）的起始坡度带加宽（约 700m+ 缓坡山脚），山体不再直接从平地陡起；
- 岩层阶地只作用于山体中上部（`sstep(hn,210,410)`），山脚保持圆润缓坡。

### 材质过渡（`docs/design/bake_t3d.py` 控制图）
由原来“草地直接切到岩石”的双层硬过渡，改为连续重叠的四段式渐变：
1. **茶色草地/草甸**（低地缓坡）；
2. **茶金 tussock 草丘**：山脚 20–118m 的宽缓地带有更强 tussock 裙带，并平滑淡出 pasture；
3. **碎石裙（scree/talus）**：山脚 38–135m 与中等坡度形成扇形碎石过渡带，随后被岩石覆盖；
4. **岩石/积雪**：`mid_rock`、`cliff_rock` 采用宽高/坡度平滑坡道，不再有瞬间切岩的硬边。
- `blend_sharpness` 降至 0.030，让雪/岩/土交界更柔和。
- 削弱岩层阶地与扰动波长（step 46m、warp 20m+9m、混合强度降低），避免雪/岩出现规则“斑马条纹”。

## 预览
- `docs/previews/environment/tea_grass/`
  - `lakeside_plain_mountains_tea.png`
  - `lakeside_field_tea.png`
  - `tussock_street_tea.png`
  - `southfield_foothill_tea.png`
  - `mountain_foot_transition.png`
  - `lakeside_plain_golden_tea.png`
- `docs/previews/environment/mountains/` 已同步为茶色草地背景下的最新山体截图。

## 回归测试
TownPhysicsTest 4、BuildGameplayTest 27、AxleTest 24、NZMapTest 42、DeepBuildTest 122、EditorGroundTest 239，全部 PASS。

## 后续更新：远景草地 LOD
草卡可见距离 bug、流式构建速度、300/760m 远景草卡裙边及基于地形材质的草地范围掩码已修复，详见 `docs/design/grass_lod_far_field.md`。
