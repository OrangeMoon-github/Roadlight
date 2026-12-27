# 世界地图设计（巫师式无缝地图块 + 剧情解锁）

## 设计原则
- 每一张大地图是一整块连续、无缝的世界空间，不切场景、不读条；道路、地形、植被、回收站都沿同一连续坐标生成。
- 地图之间通过**剧情解锁**：初始只开放第一张图，后续地图在 `MapDB.MAPS` 中登记并标记锁定，由剧情/任务调用 `GameState.unlock_map(id)` 解锁；`GameState.current_map` 记录当前所在图。
- 地图状态随存档保存（`SaveSystem` 顶层可选 `"maps"` 字段：`{current, unlocked}`），旧存档缺失时默认回到第一张图且只解锁第一张。

## 地图注册表 `scripts/MapDB.gd`
| id | 名称 | 状态 | 解锁条件 |
| --- | --- | --- | --- |
| `nz_south` | 新西兰 · 南岛湖岭 | 默认解锁（已生成） | 序章初始开放 |
| `nz_north` | 新西兰 · 北岛火山地热 | 锁定（预留） | 完成「南岛湖岭」主线后 `unlock_map("nz_north")` |
| `nz_fiord` | 新西兰 · 峡湾秘境 | 锁定（预留） | 完成「北岛火山」主线后解锁 |

HUD 左上角路线标签会显示当前地图简称（如「单人 / 南岛湖岭」）。

> **已实现版本：地图 v2（16×10 km / 三镇 / 房车基地+步行）。** 当前游戏内由 `scripts/MapNZ.gd` 读取 `data/map/` 下由 `docs/design/bake_game_map.py` 烘焙的高度场、地表贴图、水域遮罩与路网/城镇/POI JSON，并由 `scripts/TownBuilder.gd` 生成三座城镇的三维建筑、街道、营地与碰撞。下方部分早期描述（如 12.8×8 km、旧越野环线命名）已被 v2 取代，设计依据见 `docs/design/MAP_DESIGN_v2.md`。

## 第一张图：新西兰 · 南岛湖岭（Aotearoa · Southern Lakes）——开放地图 v2
整张图是一块无缝连续、可自由驾车离开公路的开放地图，不是单一路线。地图范围 `x∈[-27,88]`、`z∈[-600,72]`（`GameState.WORLD_MIN_X/MAX_X/MIN_Z/MAX_Z`），除主干公路外还有三条越野碎石环线/支线、山脊小屋、高地小屋与湖边栈桥等可自由探索的地点；三座回收站仍分布在同一片冰川湖谷中，保持主线剧情/玩法坐标兼容。

### 开放地图与路网
- **整张地形可驾驶**：`Meadow.build_terrain_collision()` 为整张开放地图生成与可视地形一致的 `TerrainCollision` 三角网格高度场（约 4.1 万个三角面），车辆/玩家都可以离开公路驶入草甸、山坡与湖岸；公路碰撞只覆盖真实路面（±8.62m），不再存在横贯全图的隐形地板。
- **无公路走廊墙**：`VehicleController.drive()` 移除了旧的 `x` 走廊夹取与沿角度收窄的隐形墙；车辆只受地图边界与深水湖岸限制（地形高度低于水面 `WATER-0.16` 时回退并减速），真正可以在开放地形上自由行驶、环游。
- **主干公路**：加宽的新西兰乡村公路（`Meadow.HALF_ROAD=8.6m`），双车道沥青 + 白色实线边线 + 白色虚线中线，灰砂岩（greywacke）碎石路肩，白色反光路桩与金属护栏。
- **三条越野支线路网**（`Desert._build_tracks()`，贴地碎石 `track.gdshader` + 三角碰撞体）：
  - `ridge_loop` 苔原山脊环线：从 z≈-38 离开主路，向东爬升穿过草甸丘陵，在 z≈-230 汇回主路；沿途有 `RIDGE LOOP` 路牌和山脊小屋 `RIDGE HUT`。
  - `high_country` 高地环线：从 z≈-292 向东进入高山前景，在 z≈-530 汇回主路；沿途有 `HIGH COUNTRY` 路牌和小屋。
  - `lake_lookout` 湖景支线：在 z≈-108..-178 沿湖岸绕行，连接 `LAKE LOOKOUT` 路牌与湖边木栈桥 `LAKE JETTY`。
  - 三条支线均按中心线 9 段 Catmull-Rom 采样，贴合 `Meadow.height(x,z)` 地形高度铺设，轮胎可真实行驶；环线与主干道形成闭合回路，也可以直接横穿草地/山坡抄近路。
- **探索点**：山脊小屋、高地小屋、湖边栈桥、路牌、湖中岛、羊群与风机等。

### 地貌与生态
- **加宽的新西兰乡村公路**：`HALF_ROAD=8.6m` 平坦公路 + 三条越野支线，路面/路肩/路桩/护栏均为新西兰乡村风格。
- **西侧冰川湖**：绿松石色湖面（`water.gdshader` 调色为 glacial turquoise）、卵石/灰砂岩湖岸、湖中低矮岩岛与蕨树。
- **南阿尔卑斯雪山**：左侧湖对岸程序化 `SouthernAlps` 山脊（雪线以上纯白积雪、岩石灰蓝、山脚绿色），远景环形雪山也提高山体高度与雪线覆盖率。
- **东侧草甸丘陵**：起伏绿色牧场与金色 tussock 草地，地表着色器改为新西兰翡翠绿牧草 + 干草斑块；路肩草丛混入金黄色 tussock，湖岸密集生长彩色鲁冰花（Russell lupins）。
- **新西兰原生植被/动物**：ponga 树蕨（伞状蕨叶 + 树干）、cabbage tree（细长树干 + 剑状叶冠）、harakeke 亚麻丛、原生山毛榉/ rimu 阔叶林、野生松、草坡上的绵羊（白色羊身 + 深色羊头）。
- **回收站重皮肤**：灰砂岩场地、波纹铁皮/木结构棚屋、深绿与米白配色、绿色路牌；道路冲沟改造成灰岩碎石涉水段（原积沙区视觉替换，仍保留减速逻辑）。
- **氛围**：清透的南岛蓝天与积云、较低雾霾密度、雪山与冰川湖反光、柔和日光/晨昏。风电场保留并改为白色风机 + 红色叶尖。

### 现有玩法挂点兼容
- 三座回收站、`GameState.elevation(z)`、`GameState.yard_distance`、补给/货物/场地道具等坐标未破坏；`Desert.gd` 仍作为地图搭建节点并暴露 `meadow` 给主循环设置 `journey_active` / `vehicle_z`。

## 车辆转向修复（与开放地图配套）
原实现在 `VehicleController.drive()` 中把目标航向硬限制在约 ±0.39 rad（高速更小），且松手自动回到 0，无法掉头或改变行驶方向。
现改为：
- 转向输入连续积分航向：`rotation.y += steer_in * (1.35 - 0.55*speed_frac) * sign(speed) * grip * dt`（倒车自动反向），低速转向更紧、高速更稳；
- 松开转向后保持当前航向，不再自动回正；
- 方向盘与车轮转向平滑跟随（`steer.rotation.z` / 悬挂转向角）；
- **开放地图不再有道路走廊隐形墙**：只保留地图矩形边界和深水湖岸检测；车辆可驶离公路在整张地形碰撞上自由行驶、掉头与倒车。

## 验证
`tests/NZMapTest.tscn` 覆盖：默认解锁第一张图 / 后续地图锁定 / 剧情解锁 API、地图存档、新西兰地貌与植被节点存在、整张开放地形碰撞与三条环线支线、车辆驶离公路在开放地形上保持轮胎接地、深水湖岸阻挡、车辆转向突破旧上限、完整掉头、松手保持航向与反向转向。


## v2 游戏内实现（当前）
- **地图块**：16.0×10.0 km，世界边界 `GameState.WORLD_MIN_X/MAX_X/MIN_Z/MAX_Z`；北为 -Z，原点在湖湾镇主街（`car` 初始位置 y=0）。
- **高度场**：`data/map/nz_south_height.bin`（1600×1000 float32，世界高度已做 0.42 垂直压缩与平滑，方便房车驾驶）；`MapNZ.gd` 双线性采样 `height_at(x,z)`，可视化地形网格与 320×200 碰撞网格分开。
- **地表/水域**：`nz_south_albedo.png` 宏观反照率 + 陡坡程序着色；`nz_south_water.png` 水域掩码；3 条冰川湖水面（瓦卡湖/冰川湖/雾湖）+ 镜湖 + 两条河流 + 海面；`is_deep_water` 阻挡车辆入深水。
- **路网**：15 条道路/步道（湖岸公路、盆地公路、云脊山口公路、南岸环线、渡口公路、雨林碎石路、风脊环线、东丘环线、冰川观景支线、6 条步道），由烘焙 JSON 世界坐标生成路面网格与碰撞带（公路/碎石路 12–16% 限坡）；步道仅供步行视觉。
- **三座城镇**（`TownBuilder.gd`）：湖湾镇 Lakeside（回收站 01/主车库/旅社/补给站/咖啡馆/诊所/船屋/老教堂遗址/湖畔营地/瓦卡湖栈桥）、金草镇 Tussock Creek（回收站 02/修车铺/酒馆/合作社/旧采金博物馆/补给/果园/溪边营地/旧铁路站台）、南岸牧场 Southfield（回收站 03/拖车改装/合作社/商店/渡口站房&货仓/旧火车站/兽医护林站/牧场营地/渡口公路）。建筑带碰撞（车辆与玩家均不可穿入），主街有减速带测试段。
- **POI/探索点**：`data/map/nz_south_world.json` 内含 3 镇、4 个主要 POI、4 个地标、5 营地、6 废墟、10 个随机事件点 E01–E10；游戏内生成路牌、营地（RV 位/帐篷/篝火/野餐桌）、废墟（残墙/木屋/矿洞等）、事件木牌；后续可逐点接入事件玩法。
- **玩法接入**：三镇服务区替代旧线性站点；`GameState.station_position/nearest_station/station_distance/in_service_zone` 统一服务判断；货箱、补给、场地道具按三镇位置生成；燃油消耗改为 `distance * fare / 5000`（60L 约可行驶 30km）；车辆边界改为 16×10km 地图与深水/建筑碰撞；玩家边界同步开放并加入建筑碰撞；HUD 显示最近城镇与回收站状态。
- **留白元素**：峡湾、北岛火山地热、冰川冰原、东海岸酒庄、折叠自行车等小型载具未在 v2 中使用，保留给后续地图/玩法。
- **重新生成资产**：`python3 docs/design/bake_game_map.py`（从设计高度场重建 `data/map/*`）。


## 自然环境重做（pass 1）
- 地形改为 16×10 块 1 km 水密高精度分块网格（48 格/块 ≈20.8 m）分块视锥剔除；碰撞为 8×5 块粗分块（62.5 m）。
- 自然高度场不再被道路挖填（先整平三镇台地，道路贴合自然地形 + 跨水桥面），消除道路尖墙/深坑；河流/湖泊/海面由高度场裁切水岸并带岸线泡沫、浅滩、云影。
- 城镇地面不再用共面底板/叠层盒子，改为地形着色器叠加的 2048×1707 城镇地表纹理（街道/广场/田地/营地/车位等）。
- 新增 `docs/design/bake_environment.py`（法线、biome 遮罩、岸线 SDF、河面中心线、城镇地表纹理）；运行顺序：`bake_game_map.py` → `bake_environment.py`。
- 新着色器：`map_terrain.gdshader`（biome+微颗粒+法线+岸线+城镇叠加+云影）、`map_water.gdshader`（深度/浅滩/泡沫/河流/云影）、`map_road.gdshader`（骨料/车辙/标线/云影）。
- 预览截图：`docs/previews/pass1_*.png`。

## Terrain3D 与道路 v3（pass 2）
- 地形视觉改用 Terrain3D v1.0.2（`addons/terrain_3d`，Godot 4.4 兼容），4m 高度网格 `data/map/t3d_height.bin` + 控制图 `t3d_control.bin`，8 层 ambientCG CC0 贴图（`assets/terrain/layers`）；`Terrain` 节点即 Terrain3D，`TerrainCollision` 仍为确定性粗分块碰撞（Terrain3D 碰撞关闭）。
- 城镇地面：`Decal` 投影（cull_mask=2，仅作用于 Terrain3D 的 render_layers=2），alpha 只覆盖人工地表。
- 道路：`docs/design/reroute_roads.py` 依据坡度/水体/走廊代价生成 `road_routes_v3.json`；`bake_game_map.py` 使用 v3 路线并做水平路床窄幅整平；桥面仍为拱形（下一步补桥墩/护栏）。
- 烘焙顺序：`bake_game_map.py`（基础）→ `reroute_roads.py` → `bake_game_map.py` → `bake_environment.py` → `bake_t3d.py` → Godot `--import`。
- 预览：`docs/previews/pass2_*.png`。

## 道路 v4 与城镇修正（pass 3）
- 路网规划器 `docs/design/road_network_v4.py`（替换 v3）：显式图/坡度约束/水体与地标避让/建筑净距校验；输出 `road_network_v4.json`。
- `MapNZ.gd`：镇口渐缩汇入贴花主街、4 个交叉口铺装盘与碰撞、桥梁护栏/桥墩/盖梁/桥台。
- `TownBuilder.gd`/`bake_environment.py`：酒馆、合作社、渡口站房/货仓、油泵及街道/小径避让修正；贴花沥青提亮并与公路带在镇口共线衔接。
- 详见 `docs/ROAD_NETWORK.md`；预览 `docs/previews/pass3_*.png`。
