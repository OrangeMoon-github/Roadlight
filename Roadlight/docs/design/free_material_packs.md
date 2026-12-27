# 免费 / 开源材质包调研（简约手绘 · 风格化 PBR）

调研日期：2026-12-26。目标：为《余晖公路》寻找**干净、简约、手绘/风格化 PBR** 的免费或开源材质来源，配合现有
Gouache / Overwatch-like 风格与手绘色板使用。

> 注意：以下许可信息来自各素材页面当时的说明，正式商用/发行前请再次核对页面上的 License / README。

---

## 1. 最贴合当前手绘风格的免费包（优先试用）

| 素材包 | 链接 | 价格 / 许可 | 内容与规格 | 适配评价 |
|---|---|---|---|---|
| **Gouache Lite: 30 Free Hand-Painted PBR Materials** (SENDU) | https://sendudev.itch.io/gouache-lite | Name your own price（可免费下载）；个人与商业项目可用；**不可转售/再分发原始贴图**；程序化生成，无生成式 AI | 30 个手绘水粉风 PBR 材质，1024px；color / normal (OpenGL) / roughness / metalness / height / AO / ORM；涵盖砖、鹅卵石、木板、草、金属、石板、布料、瓷砖、冰、熔岩、科幻/奇幻等 | **最推荐先试**。色调干净、笔触柔和，和我们的「简约手绘」方向最接近；PBR 通道齐全，适合直接做地面、墙面、石板、木板、金属参考 |
| **Hand Painted Tiling Textures (HPTT)** (beefpuppy) | https://beefpuppy.itch.io/hptt | Name your own price（可免费下载）；**CC BY 4.0**（需署名） | 13 张无缝手绘贴图，512 与 2048 PNG；Dirt、Brick、Bark、Leaves（带 alpha）、2 种 Grass、Rocks、Tiles、Tire & Treads、2 种 Wood、Tree Rings | 体积小但非常贴合：草、树皮、树叶、木头、岩石可以直接用于地表/植被/木结构；CC BY 4.0 对开源仓库友好，只需在 Credits 署名 |
| **7 Free Seamless Stylized Ground & Wall Materials (2K PBR)** (BLOOMING UTOPIA) | https://bloomingutopia.itch.io/7-free-seamless-stylized-ground-wall-materials-2k-pbr | Name your own price（可免费下载）；个人与商业项目可用；不可转售/再分发原始文件；程序化生成，无生成式 AI | 7 个 2048px 无缝材质：flagstone、brick、wood planks、hex tiles、stone pavers、sand、gravel；每套 albedo(JPG) / normal OpenGL(PNG) / roughness(JPG) / height(JPG) | 适合城镇铺装：石板路、广场、木板、砂石、砖墙。风格干净、低细节，容易与现有手绘贴图混用 |
| **Stylized Ground PBR – Free Demo** (Pangaman Studios) | https://pangamanstudios.itch.io/stylized-ground-pbr | 页面免费 demo（完整版 40 个材质为付费）；免费 demo 可商用/修改；不可转售/再分发，不可用于训练 AI；程序化生成，无生成式 AI | 免费样本约 4 个：lush grass、mossy cobble、sand ripples、glowing lava，含完整 PBR 贴图与 **Godot 4 现成材质**（1024 / 512） | 直接提供 Godot 4 材质，很方便参考；草地样本可拿来与我们的手绘草地/草叶对比 |
| **45 Free Hand Painted Textures** (Doombeetle) | https://doombeetle.itch.io/45-hand-painted-textures | Name your own price（可免费下载）；页面称 royalty free，允许修改；但条款表述较随意、分辨率低，正式使用前需确认许可 | 45 张 128×128 无缝手绘贴图，统一色板，部分带变体与黑白 value map（可 gradient map 成自己的色板）；无 AI | 分辨率太低，不适合直接做近景地表；适合做**配色参考**、UI/小道具或超远景底图 |

## 2. 高质量 CC0 开源 PBR 素材库（不是手绘，但适合做基底/材质数据）

| 素材库 | 链接 | 许可 | 适合用途 |
|---|---|---|---|
| **Poly Haven** | https://polyhaven.com/textures | **CC0**（公共领域，无需署名，可商用/修改） | 画质极高、分类齐全：木材、金属、石材、屋面、灰泥、砖、沥青、地面、树皮等；还有 HDRI 与模型。**不要直接套写实 albedo**，建议取它的 normal / roughness / height / AO 作为细节基底，再把 albedo 简化/重绘成我们的手绘色板；或者作为手绘参考 |
| **ambientCG** | https://ambientcg.com | **CC0**（全站素材，可商用/修改） | 海量 PBR 材质、贴花、图集，多种分辨率；适合找沥青、混凝土、金属、木纹、屋顶瓦、灰泥、地面等基础材质数据 |
| **3DTextures.me** | https://3dtextures.me | 免费无缝 PBR 贴图（页面通常标注 CC0，下载前逐个确认） | 补充 PBR 材质，如面料、金属、石材、地砖等 |
| **cgbookcase** | https://www.cgbookcase.com | CC0（下载前确认页面） | 自然/地面/木石类 PBR 贴图 |
| **ShareTextures** | https://www.sharetextures.com | 以 CC0 为主（下载前确认） | 地面、砖石、灰泥、屋顶等 |

建议用法：**Poly Haven / ambientCG 提供真实材质结构（normal/rough/height），我们用 `tools/` 里的手绘流程重新生成干净的 albedo + 降低对比度**，这样既保留手绘风格，又有可信的物理质感。

## 3. 免费风格化 / 低模配套资源（辅助）

- **Kenney**（https://kenney.nl）：CC0 的 UI/低模/图案/粒子素材库，适合原型、图标、贴花和参考，不是主打 PBR 地表的材质包。
- **OpenGameArt**（https://opengameart.org）：CC0 / CC-BY 混合，手绘材质包数量不多、质量参差；下载时必须逐项核对许可。
- **Poly Pizza / Quaternius** 等 CC0 低模资产：可参考手绘风格与配色，不是地表材质包。

## 4. 值得考虑的低价付费补充（不是免费/开源，但便宜）

- **Hearthwood Seamless Textures** — https://tylermurphygames.itch.io/hearthwood-seamless-textures — 约 $4.99，58 个手绘无缝材质，1K+2K，含法线，提供 Godot 4 与 Unity 版本；商业项目可用、无需署名、不可转售原贴图。
- **Stylized Textures - 32 Seamless PBR Materials** (flaceju) — 约 $4.99，32 个风格化 PBR 材质，可商用。
- **Stylized Ground PBR - 40 Seamless Materials** 及 **II** (Pangaman Studios) — 付费，1024/512，含 Godot 4 材质，低模/手绘风地表，覆盖草地、泥土、石板、砂石、雪、森林地面等。
- **Painted Ground - 60 Stylized Seamless Terrain Textures** (r1nzl3rrr) — 约 $4.99，60 张 1K+2K 地形贴图（base color / normal OpenGL / height / roughness），覆盖草、土、岩石、沙、雪、森林地面、铺装、木板等。
- **Gouache 完整包** (SENDU) — 279 个材质 + 21 色变体，和 Gouache Lite 同一风格体系，若试用水粉风合适可再升级。

## 5. 对《余晖公路》的建议

1. 先下载试用 **Gouache Lite**（风格最接近）与 **beefpuppy HPTT**（草/木/叶/岩石，CC BY 4.0 开源许可最干净）；再用 **BLOOMING UTOPIA 7 个免费材质**补充石板、木板、砂石、砖墙。
2. 把第三方材质统一放到 `assets/third_party/<pack>/`，保留原始 LICENSE/README 与来源，避免与自制 `assets/` 贴图混淆。
3. 我们的固定风格参数：1024px 或从 2K 降采样、低反差、干净色块、粗糙度偏哑光（0.8–0.95）、法线细节收敛。外部写实/2K 贴图需先做「降对比 + 调色板统一 + 简化细节」，不要直接接进地面。
4. 公开仓库注意：
   - CC0 / CC-BY（Poly Haven、ambientCG、beefpuppy HPTT）最安全；
   - "可商用但不可再分发原始贴图" 的 itch 包（Gouache Lite、BLOOMING UTOPIA 等）适合把贴图打进游戏包，但如果仓库公开原始 PNG，需确认是否构成再分发，或只保留下载链接/在构建时获取。
5. 不建议优先使用 AI 生成材质包（如部分 "AI-Generated Hand-Painted" 包）：风格一致性与授权来源风险更高。

---

## 6. 已落地：Poly Haven 首批 CC0 起步包

已从 Poly Haven 下载 9 套 1K CC0 材质（diff / nor_gl / rough / ao / disp 共 45 张贴图，约 29 MB）到
`assets/third_party/polyhaven/1k/<id>/`，来源/作者/URL 见 `assets/third_party/polyhaven/manifest.json`，
许可文件 `assets/third_party/polyhaven/LICENSE_CC0.txt`。

| 资产 ID | 计划用途 |
|---|---|
| `patio_tiles` | 广场 / 咖啡露台赤陶方砖 |
| `precast_stone_paving` | 人行道 / 广场石板铺装 |
| `sandy_gravel` | 砂石路 / 路肩 / 房车营地 |
| `gravel_floor_02` | 细砾石地面 / 营地 / 停车场 |
| `dirt` | 菜园 / 营地泥土小径 |
| `coast_sand_02` | 湖岸沙地 / 沙滩 |
| `white_plaster_02` | 镇屋灰泥墙面 |
| `roof_tiles` | 村镇屋顶瓦片 |
| `brown_planks_09` | 木栈道 / 地板 / 家具木板 |

预览板：`docs/previews/materials/polyhaven_starter_kit.png`；候选球对比板：`docs/previews/materials/polyhaven_candidates_board.png`。

使用原则：保留/简化 normal、roughness、AO、height 作为材质骨架，**albedo 需按我们的手绘流程重绘**
（干净色块 + 克制颗粒 + 手绘笔触），不要直接贴写实 diffuse。

---

## 7. 已接入游戏：手绘广场与道路（Poly Haven CC0 基底）

已用 `tools/adapt_polyhaven_painted.py` 把 Poly Haven 基底层重绘成统一简约手绘材质，并接入：

- `patio_tiles` → `painted_terracotta_tiles_*`：湖湾镇广场外框、棋盘嵌入砖、咖啡露台
- `precast_stone_paving` → `painted_stone_pavers_*`：广场内场、人行道、露台内场、房车停车场（冷灰 tint）
- `gravel_floor_02` → `painted_gravel_*`：沥青路肩、砂石路（mode 2）
- `dirt` → `painted_dirt_*`：4WD 土路 / 步道 / 镇内土路重绘
- 既有 `asphalt_handpainted_*`：公路 / 城镇主街 / 路口（`shaders/map_road.gdshader`）
- 草地：`painted_grass_*`（自制手绘草地 albedo + PBR normal/rough/ao/height，Terrain3D pasture 层使用）
- PBR 立体感：所有手绘材质补齐 `normal/rough/ao/height`，铺装着色器加入高度视差、AO 遮蔽与粗糙度差异；
  道路着色器使用强化的法线、AO、粗糙度变化与手绘车道漆反射；PBR 生成脚本为
  `tools/adapt_polyhaven_painted.py` 与 `tools/gen_ground_pbr.py`

规范与接入说明：`docs/design/handpainted_style_guide.md`
材质规范板：`docs/previews/materials/handpainted_plaza_road_sheet.png`
游戏内预览：`docs/previews/materials/handpainted_plaza_angle.png`、`handpainted_street.png`、`handpainted_terrace.png`、`handpainted_rvlot.png`、`handpainted_overhead.png`

### 新增：手绘建筑材质（Poly Haven CC0）
已把 Poly Haven 的 `white_plaster_02`、`roof_tiles`、`brown_planks_09` 与新下载的 `marble_01`（1K 五通道）
通过 `tools/adapt_polyhaven_building.py` 重绘为 `assets/textures/building/painted_{plaster,roof_tiles,planks,marble}_*`，
用于所有非酒馆/旅社建筑的灰泥墙、屋瓦、木门木板与大理石广场/石基座。
规范与预览见 `docs/design/town_compact_upgrade.md`、`docs/previews/materials/handpainted_building_sheet.png`。

### 材质方向更新（卡通低细节 + 金属）
建筑贴图已从「保留较多照片纹理结构」进一步简化为程序化/手绘卡通大形状：
`painted_plaster`（干净抹灰色块）、`painted_roof_tiles`（圆角扇贝大瓦）、`painted_planks`（宽木板）、
`painted_marble`（大块石板）、`painted_metal`（手绘拉丝金属），均输出 `albedo/normal/rough/ao/height`；
Poly Haven CC0 基底用于配色/尺度参考。详见 `docs/design/cartoon_metal_style.md`。

---

## 8. 水与云：Godot-RealisticEnvironments（MIT 开源）

- 仓库：https://github.com/itzMeerkat/Godot-RealisticEnvironments （会跳转到 itzMarmota/Godot-RealisticEnvironments）
- 许可：**代码 MIT**（© 2026 itzMeerkat；海浪模拟源自 2Retr0/GodotOceanWaves，MIT）；demo 模型为 CC BY 4.0（addons/examples 不使用）；星空/银河为公开数据与 NASA 公共领域素材。
- 内容：一组 Godot 4 addons
  - `ocean_system`：FFT 波浪谱与 GPU 计算、LOD 网格到地平线、水面着色/泡沫/反射/船只尾迹/水位查询；
  - `sky_system`：天文日月、物理大气、体积云、星空/行星、云预设（clear/fair/cloudy/overcast/rain/storm/sea_fog）；
  - `wind_system`：统一阵风，波浪与云随风；
  - `exposure_system`：相机自动曝光；
  - `buoyancy_system`、`boat_template`、`core` 等。
- 要求：**Godot 4.8 + Forward+ 渲染器**，需要 compute shaders 与桌面 GPU（开发环境 RTX 4070 Ti）；Compatibility 与 headless 无水面/天空；关闭物理光照单位。
- 当前项目为 Godot 4.4.1 + 卡通手绘/轻科幻风格、湖湾镇是平静内陆湖；不宜整套直接塞入：
  1. 引擎版本/计算着色器 API 不匹配，升级 4.8 风险高且 headless 测试无法渲染水/天；
  2. 写实物理海洋/大气与我们「卡通手绘 + 银金金属 + 轻科幻」风格冲突，性能开销也偏大。
- 推荐用法：**MIT 代码参考 + 轻量化手绘改编**
  - 水面：借鉴 `ocean_system` 的多层波谱/法线叠加、泡沫与岸边混合、平面反射/水位查询，重写为湖面轻量手绘着色器；
  - 天空/云：借鉴 `sky_system` 的云预设与 `wind_system` 风驱云速逻辑，用现有手绘云带/片云系统实现天气预设与层次；
  - 若将来需要浮力/船只交互，可单独移植 MIT 的 `core/water_surface` 查询接口与 `buoyancy_system`。

### 实际应用（已完成，第二版）
- 直接用仓库的 `cloud_noise_bake.glsl` 计算着色器烘焙 128³ Perlin-Worley 云形状噪声与 64³ Worley 细节噪声（保存在 `data/map/cloud_shape_128.bin`、`cloud_detail_64.bin`，MIT 署名见文档）；
- `shaders/sky.gdshader` 移植 `cloud_common` 的云密度/高度轮廓/细节侵蚀、5 段光程自阴影与 HG 相函数光照，支持 fair/clear/cloudy/overcast/storm/golden 预设与 `set_time_of_day`；
- `shaders/map_water.gdshader` 使用无缝风浪坡度贴图、菲涅耳天空/云体积反射、太阳闪光、深度吸收/焦散/泡沫，并与天气预设的覆盖/云影/风力同步；
- 详见 `docs/design/water_cloud_upgrade.md` 与 `docs/previews/environment/water_cloud/`。
