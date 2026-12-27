# 模型规格与替换参数（车辆组件 / 家具）

本文档列出当前程序化模型所依赖的全部参数、坐标约定、动态节点名和可替换入口。外部建模（Blender / Godot / 其他 AI 生成的 GLB）按此规格制作即可通过 `model` 字段直接替换外观，而无需改动碰撞、放置与存档逻辑。

## 1. 全局约定

- 引擎：Godot 4.4.1，车辆本地坐标系：**X 向右、Y 向上、Z 向后**（车头朝 −Z），单位：米。车体根节点 = `VehicleController`（`CharacterBody3D`），车厢/组件原点与车体一致。
- 车身固定四大部分（全部由物理引擎参与碰撞/悬挂/运动）：
  1. **车底盘**（`BASE_COMPONENTS.chassis_standard`）：仅底盘与底板，不含上方车厢。
  2. **四个轮子**（`BASE_COMPONENTS.wheel_road`）：LF/RF/LB/RB，独立轮胎/弹簧/减振/接触物理。
  3. **车头/驾驶室**（`BASE_COMPONENTS.cab_standard`）：含前风挡、两侧驾驶窗、中控、驾驶座；后部与主车厢贯通。
  4. **主车厢模板**（`EXTENSIONS.cabin_*`）：放在底盘之上，可由编辑器替换，前端自动与驾驶室开放连接。
- 车头与主车厢分界：`z = -1.13`。主车厢模板的 `box.position.z` 统一为 `-1.13`，**前端 z− 面不生成墙体/碰撞**，自动开放给驾驶室；`plan_extension` 禁止在 `cabin:z-` 上安装门窗。
- 车头与车厢接缝：`FrontCollar` 用 `CabShell` 后缘真实圆角截面（x=±1.55, y=0.45..3.00, 圆角半径 0.22）向主车厢外矩形平滑放样，覆盖 `FRONT_COLLAR=0.34m`；`FRONT_COLLAR` 范围内禁止开洞/外挂，默认侧门已后移避开。模型替换时驾驶室后缘截面应保持上述尺寸，或同步更新 `BuildArt._build_front_collar` 的起点环。
- 可建造包络：`ENVELOPE = AABB(Vector3(-2.30,0.50,-1.13), Vector3(4.60,7.0,10.63))`。
- 墙体厚度：`WALL=0.06`，地板厚 `FLOOR_T=0.056`，车顶厚 `ROOF_T=0.06`。地板顶面（主舱行走地面）`y = 0.72`。

## 2. 四个基础车辆组件参数

### 2.1 车底盘 `chassis_standard`
| 字段 | 值 |
| --- | --- |
| 质量 | 1550 kg |
| 碰撞/外形盒（VehicleController） | center `(0,0.55,1.25)`，size `(2.94,0.29,8.96)`（仅底盘/底板） |
| 说明 | 不含任何上部车厢框架；车厢、车轮、车头都挂装其上。编辑器可整体拖到地面再装回平台，但在有其它组件时不能拆下，且是必须件 |
| 视觉模型 | `chassis_standard.model` = `res://assets/models/vehicle/chassis.glb`，直接放在车辆原点（底盘本地坐标）；文件缺失时不生成外观 |
| 半圆形后轮挡框（车底盘自带） | `scripts/WheelArch.gd` 程序化半圆轮拱，左右各一套，中心 `(y=0.52,z=4.56)`：内半径 `RI=0.545`、外半径 `RO=0.735`，沿 X 从内侧 `±1.105` 延伸到外侧翼子板 `±1.645`，带 `BEVEL=0.028` 端部倒角与管壁底面封口；内侧实心半圆盘封板朝车内（法线向内，半径约 0.707）并叠一圈腰线色弧饰条（半径 0.62→0.70）；外侧为半圆环端面，中间留空露出轮胎。颜色跟随主车厢 body/trim，随底盘拆装显隐，地面底盘外观同样包含该轮拱。碰撞仍沿用既有轮舱碰撞体 |
| 轮位锚点（车身本地） | LF `(-1.41,0.52,-2.06)`，RF `(1.41,0.52,-2.06)`，LB `(-1.41,0.52,4.56)`，RB `(1.41,0.52,4.56)` |

### 2.2 车轮 `wheel_road`
| 字段 | 值 |
| --- | --- |
| 数量/槽位 | 4：`LF / RF / LB / RB` |
| 质量 | 24 kg / 个 |
| 半径 / 宽度 | `0.52 m / 0.33 m` |
| 轮胎数据 | `TireItem`: title, grade 0–3, hp 0–100；视觉模型来自 `wheel_road.model` = `res://assets/models/vehicle/wheel.glb`（轮轴沿 X、外侧 +X，左侧绕 Y 转 180°；轮毂/胎面/轮辋随模型提供） |
| 物理 | `WheelUnit` 圆柱碰撞体、三点胎面采样、弹簧/减振积分；默认预载按 334 kg 车重对齐。编辑器可逐轮拆到地面/装回空轮位/存入备胎库存；缺轮时车辆无法行驶。地面刚体碰撞用半径 0.52、高 0.33 的圆柱，质量 24 kg |

### 2.3 油箱 `fuel_tank`
| 字段 | 值 |
| --- | --- |
| 质量 | 42 kg（计入基础组件重量展示） |
| 容量 | `capacity = 100 L`；`VehicleController.fuel_capacity()` 在油箱安装时返回该值、拆下时为 0 |
| 视觉模型 | `fuel_tank.model` = `res://assets/models/vehicle/fuel_tank.glb`（包围盒中心在原点）；文件缺失时回退程序化网格 |
| 碰撞/外形盒 | size `(0.78, 0.36, 1.28)`；默认车身挂点中心 `(0.55, 0.50, 1.55)`（`VehicleController._rebuild_deck()` 按主车厢裁切底盘木板：z 截至主车厢后墙前 8cm、侧板外沿 ≤ 内壁半宽-4.5cm）（底盘下方），可在底盘两轮间移动：`x∈[-1.0,1.0]`，z 由 `VehicleController.fuel_tank_limits()` 夹在 `[-0.30, 3.12]` 与主车厢范围之间；状态保存在 `VehicleController.fuel_tank_pos` |
| 加油口 | `Refinery` 油箱盖/计量面板，位置跟随 `fuel_tank_pos`：有主车厢时贴当前挂点所在侧壁（x=主车厢半宽+0.085，z=挂点 z，y 夹在车厢高度内），无主车厢时贴底盘同侧；油箱在左侧时整体绕 Y 旋转 180° |
| 编辑器 | **必须要件**，可按住油箱盖拆成地面刚体或拖回底盘；不能收入仓库，缺少时禁止退出编辑器；拆下隐藏油箱与油箱盖并把容量置 0；地面刚体质量 42 kg、碰撞盒同 size |
| 联动 | 仪表燃油表按当前容量归一化；加油/压油上限、缺箱禁驶均读取 `fuel_capacity()`；油箱拆装状态随 `rig.pack()` 存档与联机同步 |

### 2.4 车头 `cab_standard`
| 字段 | 值 |
| --- | --- |
| 质量（报告用） | 260 kg |
| 外壳包围盒 | 最小 `(-1.55,0.45,-3.25)`，尺寸 `(3.10,2.55,2.12)`（后缘 z=-1.13 与车厢相接） |
| 驾驶座坐标 | `(-0.42,0.72,-1.66)`；离座站位 `(0.24,0.72,-1.16)` |
| 可走区域 | 从主舱延伸到 `z ≥ -1.648`；`z<-1.08` 时 `x∈[0.09,0.81]`，`-1.08≤z<-0.77` 时 `x∈[-0.28,1.18]` |
| 模型来源 | `assets/Camper.glb`，**只含车头**（不含旧车厢、车轮、底盘）；Godot 导入后节点名把 `.` 换成 `_`（`BeltSide_001` 等），`assets/Camper.glb.import` 用 `gltf/naming_version=1` |
| 保留可见节点 | `CabShell`(Porcelain 车身)、`CabLower`(Belt 下半身)、`Pane*`(前风挡与两侧驾驶窗玻璃)、`WindowSeal*`、`WindshieldFrame/Bar`、`SideFrame*`、`BeltSide_001/_003`(镀铬腰线压条)、`CabSignal*`，以及前脸/车顶/轮拱节点组（格栅、保险杠、大灯、示廓灯、天线、遮阳板、轮拱内衬） |
| 必须隐藏节点 | `CabPlugL`, `CabPlugR`(遮挡侧窗的占位方块)、`BeltSide`, `CoachTour`(地板内 2cm 占位方块，保留以兼容 `BuildGameplayTest` 断言)；引擎隐藏名单不改，旧节点名不再命中 |
| 材质对齐 | `CabShell` 的 Porcelain → `style.body`、`CabLower` 的 Belt → `style.trim`（`VehicleController.refresh_base_fit()` 按节点 `material_override` 生效）；`Scuttle`、`VisorSlab` 用 Belt；`FrontCollarBelt` 从车头腰带末端延伸穿过过渡罩到车厢腰带 |
| 局部坐标约定 | `CabShell`/`CabLower` 网格原点保持在旧车身中心 Godot `(0,1.725,1.25)`（Blender `(0,-1.25,1.725)`），`_fix_cab_rear_normals()` 依赖该原点只重算后缘条；其余部件包围盒中心在各自节点原点 |
| 外形超出声明盒 | 可见包围盒 `(-1.605,0.131,-3.662) .. (1.605,3.878,-1.130)`：x 超出 0.055（轮拱/保险杠）、底部 y 0.131、天线顶 3.878（超出 0.878）、前保险杠防撞块 z −3.662（超出 0.412）；碰撞/拖拽仍用 `cab.box` |
| 车灯光束位置 | `VehicleController` 的大灯 SpotLight3D 位于 `(±0.945, 0.98, -3.62)`，对齐新圆形大灯透镜 |
| 编辑器拆装 | 车头可整体拖到地面/装回底盘前部挂点；作为必须件不能收入仓库、缺少时不能退出编辑器；车上显示为 `cab_nodes` 可见网格，地面刚体使用克隆的真实车头网格，碰撞盒同 `cab.box`，质量 260 kg |

## 3. 主车厢模板 `type=main_cabin`

`box` 为车壳外包络，外壳墙板由 `BuildArt._build_cabin` 按墙厚向内生成；前端 z− 开放，由 `FrontCollar` 过渡到车头；屋面板被 `y+` 面开洞裁剪，侧墙被 `x±` 面开洞裁剪，后墙被 `z+` 面开洞裁剪。屋面不再生成高出屋面的边框横条。

编辑器拖拽主车厢时整组快照包含：主车厢 id/耐久、全部结构件、全部门窗/外挂（含 u/v/w/h/开关/折叠/hp/货格数据）、全部已安装家具（位置/基矩阵/角度/表面/耐久/挂载扩展）与分区温度；地面刚体碰撞盒为整组 AABB，质量为整组干重，外观克隆当前真实车壳/结构/门窗/家具网格。

| id | 名称 | box min | box size | 质量 | 保温 | 说明 |
| --- | --- | --- | --- | ---: | ---: | --- |
| `cabin_compact` | 紧凑露营舱 | (-1.36,0.664,-1.13) | (2.72,2.016,4.78) | 88 kg | 0.12 | 短轴距轻量舱 |
| `cabin_standard` | 标准旅行舱 | (-1.50,0.664,-1.13) | (3.00,2.256,6.57) | 118 kg | 0.20 | 默认 |
| `cabin_highroof` | 高顶保温舱 | (-1.52,0.664,-1.13) | (3.04,2.776,6.73) | 152 kg | 0.34 | 高顶 |
| `cabin_longexp` | 远征长舱 | (-1.56,0.664,-1.13) | (3.12,2.396,8.03) | 190 kg | 0.26 | 最长 |

`style` 颜色键（`#RRGGBB`）：`body` 车体主色、`trim` 腰线/收边、`accent` 强调色、`floor` 地板、`ceiling` 内顶、`inner` 内墙、`frame` 门窗框、`glass` 玻璃。默认：`body f3ead6`, `trim 33817d`, `accent ffb64f`, `floor b78052`, `ceiling f6efdd`, `inner f1e6cf`, `frame 274450`, `glass 428e9f`。

细节套件（`BuildArt._kit`，模型缺失时跳过）：两侧屋檐各 4 个 + 车尾 3 个 `res://assets/models/vehicle/marker_light.glb`；车尾 2 个 `tail_fin.glb`；`rear_bumper.glb` 按车宽缩放 X。

## 4. 参数化结构件 `type=structure`

所有结构件以自身 `pos`（中心）与 `size`（X,Y,Z 尺寸）定义，碰撞/外形为同尺寸倒角板，轴向对齐车辆坐标。

| id | 名称 | 薄轴 axis | 默认 size | 最小 size | 最大 size | kg/m² | 材质/色 | 可拖拽轴 |
| --- | --- | --- | --- | --- | --- | ---: | --- | --- |
| `struct_floor` | 地板 | y | (2.40,0.06,2.00) | (0.40,0.05,0.40) | (3.20,0.12,4.00) | 18 | oak `b78052`(模板 floor) | X,Z |
| `struct_roof` | 车顶 | y | (2.40,0.06,2.00) | (0.40,0.05,0.40) | (3.20,0.12,4.00) | 14 | enamel 模板 body | X,Z |
| `struct_wall` | 侧墙 | x | (0.06,2.00,2.00) | (0.05,0.30,0.30) | (0.12,4.20,4.50) | 15 | enamel 模板 body | Y,Z |
| `struct_partition` | 隔断墙 | z | (2.40,2.00,0.06) | (0.30,0.30,0.05) | (3.20,4.20,0.12) | 15 | enamel 模板 body | X,Y |

结构件可被门窗/外挂作为 host；其两个大面自动成为家具表面（按是否位于房间内区分内外/表面标签）。

## 5. 门窗与开洞 `type=opening`

局部框架：在宿主面坐标系（`face_info`: origin 在宿主面中心，`u_axis` 水平/切向，`v_axis` 向上（水平面为纵向），`normal` 朝外）；`u,v` 为开口中心相对 origin 的坐标，`w,h` 为实际尺寸。底部对齐宿主地板高度（门/卷帘门）。

| id | 名称 | 类型 | 目标尺寸 w×h | 自适应 min → max | 开启 | 质量/耐久 | 颜色 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `door_side` | 标准侧门 | door | 0.92 × 2.02 | 否（固定功能尺寸） | 是 | 22 / 100 | `e9e3d2` |
| `door_armored` | 加固车门 | door | 0.95 × 2.04 | 否 | 是 | 28 / 130 | `76918f` |
| `door_rollup` | 卷帘门 | rollup | 1.40 × 1.92 | (0.90,1.70) → (2.20,2.04) | 是 | 20 / 95 | `9aaeb5` |
| `window_travel` | 基础方形车窗 | window | 1.20 × 0.86 | (0.50,0.40) → 无固定上限（受墙面边界限制，`edge_margin=0.06`） | 否 | 10 / 80 | `428e9f` |
| `window_round` | 基础圆形车窗 | window (`shape=ellipse`) | 1.00 × 1.00 | (0.50,0.50) → 无固定上限（受墙面边界限制，`edge_margin=0.06`） | 否 | 9 / 78 | `428e9f` |
| `hatch_roof` | 车顶天窗 | hatch | 0.82 × 0.82 | (0.50,0.50) → 无固定上限（受车顶边界限制，`edge_margin=0.06`） | 否 | 10 / 80 | `5e969e` |

> 原 `window_panorama`（全景窗）已合并进 `window_travel`（基础方形车窗），不再是独立条目；旧存档/旧数据中的 `window_panorama` 通过 `Installables.extension()` 别名映射到基础方形车窗。`window_round` 为新增的基础圆形车窗（默认 1×1m，最小 0.50×0.50m），可与基础方形车窗并存但不可互相重叠。

视觉构造参数（`BuildArt._build_opening`）：
- 外框条宽 `bar=0.065`，框深 `wall_thickness + 0.035`；门扇尺寸 `(w-0.04, h-0.04, 0.052)`，铰链枢轴位于开口局部 `(-w/2, 0, 0)`，关闭旋转 0，打开绕局部 Y 旋转 `-1.42 rad`（向外）；门板内嵌装饰板 `(w*0.62, h*0.72, 0.014)`、把手/门锁圆柱半径 .033；加固门 4 条横向加强条。
- 卷帘门：关闭时 16 片帘片，每片高 `h/16-0.008`，厚度 .045，材质 steel；开启时只保留上方收卷盒。
- 窗/天窗（`RoundedWindow.gd`）：圆角深色合金框（外扩 `bar=min(0.052,min(w,h)*0.22)`，外圆角 `r_out=clamp(min(w,h)*0.18,0.055,0.155)`，内玻璃区半尺寸 `w/2-0.024`/`h/2-0.024`，内圆角 `r_in=max(r_out-bar*0.72,0.024)`，框深 `z_front=thick*0.5+0.018` 至 `z_back=-thick*0.5-0.055`，材质 `frame` 色 alloy）；外圈镀铬包边带（外扩 .017，厚 .006）+ 内圈镀铬唇边；内凹玻璃（`z_front-0.054`，厚 .008）使用 `shaders/auto_glass.gdshader`（与驾驶室玻璃同材质/颜色/透明度），无十字窗棂；碰撞薄盒厚度 0.05。
- 窗户自由缩放：`resizable:true`；`RVBuild.resize_opening(uid, rect)` 仅要求不低于 `min_size`、位于墙面/车顶可用范围内（`edge_margin=0.06`）、不侵入车头过渡区、不与其它开口/外挂重叠；无 `max_size` 上限。编辑器 8 个控制点走 `BuildEditor._drag.mode=="win_resize"`，对边固定实时夹取。
- 基础圆形车窗（`RoundedWindow.build_ellipse` + `wall_plug_meshes`）：使用 `_ellipse_profile(rx,ry)`（外半径 `w/2+bar`、`h/2+bar`，内半径 `max(w/2-0.024,0.05)`、`max(h/2-0.024,0.05)`，48 段）生成椭圆框环、椭圆镀铬包边与内唇边、椭圆玻璃；同名的 `WindowFrame`/`WindowChromeBezel`/`WindowChromeLip`/`WindowGlass` 节点保持一致。墙面仍矩形开洞，窗组内生成 `RoundWindowWallLow/High` 填充块（`_plug_tris` + `_clip_tri` 在腰线处裁剪分色）填补椭圆外的四角；跨腰线时下半使用 `trim` 色、上半使用 `body` 色。填充块开孔半径 = 窗框内半径 + `bar*0.55`（缩进到窗框实体环内），防止与窗框内壁共面造成内外侧 z-fighting。
- 基础圆形车窗缩放模式（`resize_mode="round_ellipse"`）：左右边中点只改宽（横椭圆）、上下边中点只改高（竖椭圆）、四角固定对角沿对角线等比缩放（保持宽高比，圆形起始为 45° 等比）；都经过 `resize_opening` 的最小尺寸/墙面边界/防重叠校验。
- 窗户自动避让：`RVBuild._plan_window_yield` / `_shrink_window_rect`；`WINDOW_GAP=0.22m`。安装门/卷帘门/外挂等非窗户组件时，冲突的 resizable 窗户在原矩形内收缩长或宽至最大合法子矩形，与新增组件及固定组件保持至少 0.22m 开口间距；缩到低于 `min_size` 则新组件规划失败。`plan.window_adjust` 在安装（`_commit_plan`/`install_extension`）、恢复（`restore_extension`）、移动（`move_extension`）时写入；编辑器预览期间临时写入并在取消时恢复（`BuildEditor._plan_drop_with_window_preview`）。
- 门扇模型：`door_side`/`door_armored` 可用 `leaf_model`（`res://assets/models/vehicle/door_side.glb`、`door_armored.glb`）替换门扇；模型原点 = 门轴（开口局部 `(-w/2,0,0)`），+X 展开 `w`、Y 高 `h`、`+Z` 朝外；缺失时回退上述程序化门扇。
- 门扇动画与圆窗修复（`BuildArt`）：
  - 铰链动画参数：`doors` 记录每扇门 `{uid,pivot,target,angle,vel,e,stiffness}`；开门角度目标 `-1.42 rad`，标准门 `stiffness=88`、加固门 `62`；开门 ζ=0.68（过冲回弹），关门 ζ=0.88（门框轻回弹）；限位 `[-1.56, 0]`；状态写回扩展 `_door_angle/_door_vel`，重建外壳后继续收敛。
  - 车门框：`scripts/RoundedDoorFrame.gd`，顶部两角圆角（与门扇上角弧度匹配）、底部平直；主体深色 alloy（节点 `DoorFrameRounded/DoorFrameBody`），外沿薄镀铬包边（`DoorFrameMetalTrim`，宽 0.013、包覆外侧面），开口正面内圈细镀铬唇边（`DoorFrameInnerLip`）。卷帘门仍用直角矩形框。
  - 门模型节点名为 Godot 导入后的下划线形式：`door_side`: 原门板 `rslab`（下段）、`rslab_001`（前上段实心板）、`rslab_003`（后板）；`door_armored`: `rslab`（前装甲板）、`rslab_002`（后板）。`_prepare_door_leaf` 隐藏这些实心板并生成 `Cut_*` 带孔替换板（保留原材质）；`dark_glass` 材质面替换为 `auto_glass.gdshader`。

## 6. 外挂组件 `type=attachment`

局部挂载坐标系：`root` 的局部轴：**X = 宿主面水平切向，Y = 宿主面纵向/向上，Z = 朝外法线**；`root` 放在 `ext_center = 宿主面挂点 + normal * effective_depth/2`。模型本地包围盒中心在原点：`X∈[-size.x/2,+size.x/2]`，`Y∈[-size.y/2,+size.y/2]`，`Z∈[-effective_depth/2,+effective_depth/2]`，背面（Z−）贴宿主墙。

| id | 名称 | size (x,y,z) | 入口 portal (w×h) | 质量/耐久 | 折叠/移动 | 货格 | 说明 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `bay_side` | 侧挂货舱 | (2.06, 2.30, 0.98) | 1.04 × 1.94 | 295 / 100 | 固定展开 | cols 3 × rows 5（沿局部 X × Z） | 壳体厚 WALL=.06；内部空间 `(2.06-.12, 2.30-.12, .98-.06)`；外端玻璃带宽 `.56*w`、高 `.34*h`；滑动门装饰条 8 根 |
| `platform_fold` | 折叠平台 | (1.56, 0.14, 1.22) | 无 | 61 / 100 | folded: 有效深度 0.06；expanded: 1.22，沿 +Z 平移 | cols 4 × rows 4 | 顶部表面供家具/货物；展开时带 2 个下方支撑梁 |
| `canopy_retract` | 伸缩侧棚 | (2.00, 2.00, 2.00) | 1.92 × 1.92 | 120 / 100 | folded: 有效深度 0.12 齐平；expanded: 2.00 | cols 4 × rows 4 | 展开后内部空间约 `(1.88×1.94)` 约 3.65–4 m²；折叠时面板有玻璃槽 `(w*.46,h*.48)` 和把手强调色条 |

外挂可选模型字段：`"model"`（展开/常态 PackedScene 路径）、`"model_folded"`（折叠态，可选）、`"model_offset"`（Vector3，默认 0）、`"model_scale"`（Vector3，默认 1）。替换模型不会改变参数化碰撞面板（5 面壳：侧墙/顶/底/外端，厚 WALL；折叠平台/收拢侧棚为单盒）。

当前模型：`bay_side` → `res://assets/models/vehicle/bay_side.glb`；`platform_fold` → `platform_fold.glb` + `platform_fold_folded.glb`（展开态斜撑在 `Braces` 节点组）；`canopy_retract` → `canopy_retract.glb` + `canopy_retract_folded.glb`。

## 6.5 家具编辑器模式（BuildEditor mode="furniture"）
- `Main.try_open_editor()` 按玩家 `inside || roof` 传入 `"furniture"`，否则 `"vehicle"`；`BuildEditor._set_editor_mode()` / 左栏「切到家具 / 切到车辆部件」按钮切换。
- 剖面淡出：`BuildArt._add_panel` 为车厢面片写入 `cut_host/cut_face`；`_build_opening`/`_build_attachment` 的 `comp_*` 组写入同样元数据；`BuildEditor._collect_cutaway` 收集 `cut_host=="cabin"` 的 `MeshInstance3D` 及 `car.cab_nodes`（标记 `face="cab_front"`）。`_update_cutaway(dt)` 每帧用相机在车体局部的位置选出正对相机的最远墙（`x+/x-/z+` 中与相机方向点积最小者），该墙 `transparency→0`，其他墙/顶/近侧开口 `→0.93`，地板 `y-` 保持 0，车头仅在相机 `z < cabin_front.z` 时淡出；速度 `dt*4.5` 平滑过渡，关闭/切回车辆模式清零。
- 家具拖拽：`GroundStaging` 支持 `kind="furniture"`：`spec_for` 取 `FurnitureSystem.SIZE[k]`/def.kg；`make_visual` 用 `FurnitureArt.build` 生成真实模型；`plan_drop` 在车内用 `FurnitureSystem._ray_surface(lr.o,lr.d,60,k)` + `_validate_at(k,surface,uv,yaw)` 校验并返回 `{surface,uv,pos,basis,angle,k}`；无车内命中时落到点阵地面刚体。`commit_drop_car` 调 `room.editor_install(data,surface,uv,angle)`；`return_to_warehouse` 调 `room.editor_store(k)`。
- `FurnitureSystem` 编辑器接口：`editor_available(k)`（未安装、未售、未地面暂存、`stored` 且未被箱子打包）、`editor_detach(k)`（保存 `state` 后摘除）、`editor_restore_detached(data)`（取消时原位恢复）、`editor_install(data,surface,uv,angle)`（新装或重装，保留耐久/品质/柜内物/原开关）、`editor_store(k)`（收回家具仓库并清理地面标记）、`editor_stage_ground(k)`（暂存地面期间 `stored=false,grounded=true`）。

## 7. 家具模型规格（20 件）

家具局部坐标统一：**X=宽度，Y=高度，Z=深度**，包围盒中心在原点。挂载时：
- 地面/天花板：局部 Y = 表面法线，原点放在接触点 + 法线 × (size.y/2)，即模型 Y− 面贴表面；水平旋转角 `angle` 绕法线。
- 墙面：局部 Z = 表面法线（向外），局部 Y = 墙面向上方向旋转 angle，原点 = 接触点 + 法线 × (size.z/2)，即模型背面（局部 Z−）贴墙。

| # | id | 名称 | size (X,Y,Z) | 允许表面 | 质量/耐久/箱型 | 互动/储物/功率 | 动态节点 | 主色 |
| ---: | --- | --- | --- | --- | --- | --- | --- | --- |
| 0 | `island` | 木质岛台 | (0.72,0.92,1.62) | floor | 35 / 125 / 大 | 储物柜(`island`) | — | c58750 |
| 1 | `bed` | 单人床 | (0.92,0.54,2.06) | floor | 29 / 110 / 大 | 睡觉、床下储物(`bed`) | — | f0c489 |
| 2 | `lamp` | 暖光顶灯 | (0.46,0.15,0.46) | ceiling | 2 / 60 / 小 | 开灯，18 W | `Light`(OmniLight3D), `Bulb*`(自发光 Mesh) | ffcc84 |
| 3 | `fan` | 循环风扇 | (0.54,0.26,0.54) | wall, ceiling | 6 / 75 / 中 | 开关，52 W，cool 3 | `Rotor`(绕本地 Z 旋转) | 788677 |
| 4 | `thermometer` | 电子温度计 | (0.30,0.22,0.07) | wall | 1 / 50 / 小 | 读取温度 | `Degrees`(锚点，引擎挂 Label3D) | 5d9b95 |
| 5 | `stool` | 折叠矮凳 | (0.42,0.44,0.42) | floor, exterior_floor | 3 / 80 / 中 | — | — | c58750 |
| 6 | `cabinet_short` | 短壁挂吊柜 | (1.34,0.35,0.46) | wall | 18 / 95 / 大 | 储物(`wall`) | — | c58750 |
| 7 | `cabinet_long` | 长条吊柜 | (2.28,0.35,0.46) | wall | 21 / 95 / 大 | 储物(`wall`) | — | 865837 |
| 8 | `cabinet_tall` | 立式储物边柜 | (0.42,0.50,0.59) | floor | 17 / 90 / 中 | 储物(`floor`) | — | 264b51 |
| 9 | `cabinet_drawer` | 抽屉地柜 | (1.03,0.60,0.44) | floor | 13 / 80 / 中 | 储物(`drawer`) | — | cc9963 |
| 10 | `cooktop` | 集成灶台 | (0.72,0.92,0.64) | floor | 24 / 95 / 中 | 烹饪，720 W，热 9 | — | 44796f |
| 11 | `fridge` | 车载冰箱 | (0.58,0.86,0.53) | floor | 32 / 115 / 大 | 冷藏储物(`chilled`)，86 W | — | dfe8e2 |
| 12 | `solar_small` | 简易太阳能板 | (0.74,0.085,1.16) | exterior_roof, exterior_floor | 9 / 65 / 中 | 发电 125 W | — | 284958 |
| 13 | `awning` | 布面遮阳篷 | (2.19,0.15,0.13) | exterior_wall | 15 / 90 / 大 | 收放帆布 | `Sail`(节点 X 缩放 0.04↔1) | 3b7f79 |
| 14 | `fan_auto` | 恒温风扇 | (0.54,0.26,0.54) | wall, ceiling | 5 / 120 / 中 | 自动 25℃ 开/22℃ 停，32 W，cool 8 | `Rotor` | 4f8f88 |
| 15 | `painting` | 装饰挂画 | (0.63,0.45,0.05) | wall, exterior_wall | 1 / 45 / 小 | — | — | ca98ff |
| 16 | `cooler` | 薄型冷机 | (0.72,0.54,0.25) | wall, ceiling, exterior_wall, exterior_roof | 5 / 120 / 中 | 开关，212 W，cool 8 | — | d7e2df |
| 17 | `solar_array` | 光伏阵列 | (1.42,0.095,1.06) | exterior_roof, exterior_floor | 26 / 100 / 大 | 发电 345 W | — | 1f3b4b |
| 18 | `chair` | 折叠靠椅 | (0.46,0.78,0.50) | floor, exterior_floor | 5 / 85 / 中 | — | — | 4d8c84 |
| 19 | `shelf` | 开放置物架 | (1.10,0.62,0.26) | wall | 10 / 80 / 中 | 储物(`shelf`) | — | c08b5c |

20 件家具都已配置 `model`（`res://assets/models/furniture/<id>.glb`）；`cooler` 另有 `model_flat` = `cooler_flat.glb`（水平面安装用的扁平款）。表中的"主色"只适用于回退程序化模型。已知例外：风扇墙装时视觉高出声明盒 125mm（碰撞/放置/存档仍按 `size`）。

打包箱参数（`Packing.gd`）：箱型 0 小→占格 2×1、高 0.315、颜色 `78c6b1`；1 中→3×2、高 0.485、`f5b75c`；2 大→4×3、高 0.665、`eb8059`；货物格 TILE=0.295m。家具模型可添加 `"model":"res://assets/models/furniture/<id>.glb"` 直接替换 `FurnitureArt.build` 的程序化模型；动态节点保持同名即可继续有动画/灯光。

## 8. 替换流程与验收

1. 按上述本地包围盒与坐标轴在 Blender 建模（原点 = 包围盒中心；地面/墙面基准见前文），导出 `.glb` 到 `assets/models/...`。
2. 在 `scripts/Installables.gd` 对应定义里填 `"model": "res://assets/models/..."`（外挂可加 `"model_folded"`、`"model_offset"`、`"model_scale"`）。
3. 保持 `size` 不变，碰撞/表面放置/存档自动沿用；不要修改 `id`、`size`、`max` 参数（除非同步更新 `docs/BUILD_SYSTEM.md` 与测试）。
4. 动态节点名：`Light`、`Bulb*`、`Rotor`、`Sail`、`Degrees`(锚点)；家具灯光需为可见的 OmniLight3D/自发光材质。
5. 验收：`DeepBuildTest`、`BuildGameplayTest`、`EditorGroundTest` 全绿；检查编辑器纯色点阵环境、组件落地/拖回、开洞裁剪、缩放自适应与联机同步 `NetBuildTest`。

## 8. 世界地图配置（`scripts/MapDB.gd`）
- `MapDB.MAPS`：`nz_south`（新西兰·南岛湖岭，默认解锁、已生成）、`nz_north`（北岛火山地热，剧情锁定）、`nz_fiord`（峡湾秘境，剧情锁定）；`GameState.current_map/unlocked_maps` 保存当前地图与解锁列表，`SaveSystem` 顶层 `maps` 字段可选持久化。
- 第一张图开放地图参数：地图边界 `GameState.WORLD_MIN_X/MAX_X/MIN_Z/MAX_Z`；`Meadow.HALF_ROAD=8.60`、`WATER=-2.6`、`natural(x,z)` 左侧冰川湖岸/右侧草甸丘陵与高山前景；`Meadow.build_terrain_collision()` 生成整张高度场碰撞；`Desert._build_tracks()` 生成 `ridge_loop/high_country/lake_lookout` 三条贴地碎石环线碰撞与路网；`SouthernAlps` 山脊网格；水体/地表/道路/越野路面着色器调成绿松石、翡翠绿与灰砂岩配色。
