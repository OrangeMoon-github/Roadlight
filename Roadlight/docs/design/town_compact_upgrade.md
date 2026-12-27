# 城镇紧凑化与酒馆级建筑升级

本次更新把三座城镇统一成更紧凑的核心街区、用酒馆级细节标准重建其余建筑，并补上地面高差、
多类型围栏、草坪覆盖与街角细节。

## 1. 紧凑布局

| 城镇 | 调整 |
|---|---|
| **湖湾镇 Lakeside** | 保留原有核心与酒馆/旅社模型；其余 5 座建筑全部改用 `TownArch` 生成；新增「湖湾面包房」「湖湾花店」两座精细建筑；新增东/西口袋公园、草坪院子与围栏 |
| **金草镇 Tussock Creek** | 从原先约 180×180m 的松散布局压缩到主街 + 横街核心（约 100×130m）：酒馆/邮局、面包房、博物馆、杂货补给、合作社、回收站/修车铺集中在主街两侧；筒仓、修车堆场、营地、铁路站台遗迹迁到核心边缘 |
| **南岸牧场 Southfield** | 同样压缩为主街 + 横街核心：牧场合作社、商店咖啡馆、兽医护林站、回收站/拖车改装、旧火车站、渡口站房与货仓集中于两条街两侧；筒仓、货仓堆场、旧营地与站台遗迹靠近核心 |

新增手绘街道覆盖层：三镇主街与横街现在都使用 `map_road.gdshader` 的手绘沥青/次街路面，
两侧人行道改为抬高的手绘石板铺装。

## 2. 酒馆级通用建筑 `scripts/TownArch.gd`

- **地基**：0.30–0.60m 石质基座（世界空间三平面手绘石材 PBR）+ 转角基石 + 明暗线脚；
  入口门廊平台与 2–3 级台阶，使地基高度清晰可见。
- **屋顶**：山墙屋顶（手绘瓦片 PBR、封檐板、屋脊盖、山墙面）或平屋顶（女儿墙压顶 + 檐口线脚）；
  烟囱、屋顶通风筒/水箱、屋顶招牌、旅店圆顶小阁楼。
- **立面**：手绘 PBR 灰泥墙（按建筑染色），转角壁柱、腰线、石质勒脚；带窗框、窗台、中梃的玻璃窗，
  可选百叶、花箱；大面积橱窗用于商店/咖啡/诊所。
- **入口**：彩色木门、门套、气窗、门把手；壁灯（仅灯具挂点光源）；条纹遮阳篷或木门廊雨棚。
- **招牌**：中英招牌自动按字数适配宽度并缩放字号，防止文字裁切；旅店/酒馆带垂直吊挂招牌；
  车库/商铺带屋顶招牌。
- **特色细节**：旅店/酒馆二层阳台栏杆、谷仓/合作社交叉木门与草垛、车库卷帘门与工具桶箱、
  店铺外长椅/花箱/菜单板。
- **碰撞**：每栋建筑包含地基高度的 layer32 碰撞盒，兼容原有物理与碰撞流程。

## 3. 手绘建筑材质（Poly Haven CC0 重绘）

`tools/adapt_polyhaven_building.py` → `assets/textures/building/`，每套含 `albedo / normal / rough / ao / height`：

| 材质 | Poly Haven 基底 | 用途 |
|---|---|---|
| `painted_plaster_*` | `white_plaster_02` | 建筑灰泥墙、烟囱、抹灰基座（中性色，按建筑染色） |
| `painted_roof_tiles_*` | `roof_tiles` | 山墙/平屋顶（按屋顶颜色染色） |
| `painted_planks_*` | `brown_planks_09` | 木门、门廊、梁柱、谷仓门、木板平台 |
| `painted_marble_*` | `marble_01` | 大理石广场、石质基座、台面 |

`scripts/PaintedBuilding.gd` 用 `StandardMaterial3D` 世界空间三平面采样统一绑定 PBR 贴图。

## 4. 地面高差与草坪围栏（`scripts/TownLife.gd`）

- **高度层级**（从低到高）：
  - 草坪 0.03m
  - RV 石质场地 0.07m
  - 人行道/路缘 0.085–0.10m
  - 湖湾咖啡露台 0.135m
  - 湖湾陶土广场 0.16m
  - 金草/南岸大理石广场 0.24m（带石裙、压顶、台阶与碰撞）
  - 建筑地基/基座 0.30–0.48m
  - 社区花园种植床/木平台等更高
- **围栏**：`picket`（尖桩）、`ranch`（牧场双栏）、`split_rail`（交叉分栏）、`iron`（铁艺）、
  `stone`（石墙）、`hedge`（绿篱）；分布于广场、花园、草坪院子、果园/牧场、口袋公园与 RV 场周边。
- **草坪覆盖**：新增 `PaintedGround` 的 `lawn`（手绘草地 PBR）与 `marble` / `marble_warm` / `marble_cool` 材质；
  三镇旧建筑/营地/堆场残留地块大量改为带边框的草坪，并配树木、长椅、花丛、草垛。
- **3D 草叶排除**：`GrassField` 的 `exclude_rects` 加入所有新草坪、广场、露台与前院区域，
  让这些区域保持修剪草坪质感，不生长高草叶。

## 5. 预览

- 城镇更新截图：`docs/previews/towns/compact_upgrade/`
  - `lakeside_aerial.png`、`lakeside_aerial_west.png`、`lakeside_street.png`、`lakeside_street_north.png`
  - `lakeside_plaza_raised.png`、`lakeside_terrace_raised.png`、`lakeside_bakery.png`、`lakeside_florist.png`
  - `tussock_aerial.png`、`tussock_street.png`、`tussock_street_north.png`、`tussock_tavern.png`、`tussock_plaza_marble.png`
  - `southfield_aerial.png`、`southfield_street.png`、`southfield_plaza_marble.png`、`southfield_cafe.png`
- 建筑材质与城镇规范板：`docs/previews/materials/handpainted_building_sheet.png`

---

## 6. 2026-12 风格强化：卡通圆角 + 金属包边

最新升级详见 `docs/design/cartoon_metal_style.md`。摘要：
- `TownArch.gd` 加入圆柱金属包角柱、圆管腰线/檐口/屋脊、弧形金属雨棚、圆角金属招牌/徽章/竖招、
  圆管门拱与窗框、圆管防火梯、落水管与弯管、屋顶水箱/排气管/天线；
- `TownLife.gd` / `LakesideStyle.gd` / `TownBuilder.gd` 的围栏、路灯、长椅、花箱、喷泉、加油泵、牌楼改为圆管金属与圆角造型；
- 建筑材质量产脚本 `tools/adapt_polyhaven_building.py` 重做为低细节卡通大色块，并新增 `painted_metal_*`；
- 最新预览在 `docs/previews/towns/compact_upgrade/`，规范板 `docs/previews/materials/handpainted_building_sheet.png`。

---

## 7. 特色诊所重构（2026-12 第二轮）

从湖湾镇诊所开始，首个专属设计建筑已落地（`TownArch._build_clinic`）：
大跨度筒拱瓦屋顶 + 发光拱形十字立面 + 圆形玻璃疗愈塔与信标 + 屋顶无人机停机坪/医疗无人机/太阳能/通讯碟 +
弧形药草温室 + 圆角入口与滑动门 + 发光灯带；同时修复门灯、落水管、竖招支撑、门廊撑杆、防火梯支撑与门口花箱等悬空/造型问题。
详见 `docs/design/cartoon_metal_style.md` 第 6 节与 `docs/previews/towns/compact_upgrade/clinic_*.png`。
其他建筑后续可按「每栋一个主题脑洞 + 轻科幻元素」逐个重构。

