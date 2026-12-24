# 余晖公路 · M7.0 家具系统 v1.2

将源码包完整解压，用 Godot 4.4.1 标准版导入本目录的 project.godot，等首次资源导入完成后按 F5。入口为 scenes/Main.tscn。场景由 GDScript 在运行时搭建，在编辑器里只看到根节点是正常现象。无需插件或 Blender 即可运行。操作见压缩包根目录的《快速上手》。

## 当前范围

三座回收站共用一条连续的试车路，车辆中心的 Z 范围为 −565 至 16 米。转向维持公路行驶方向，支持倒车，横向限制在护栏内。四个车轮分别计算轮胎接触力、弹簧力与阻尼，车身根据悬挂反力升降、俯仰和侧倾，离地时受重力作用。碰撞伤害覆盖护栏、路端与硬着陆。当前不模拟翻车和车身变形，部分路边装饰没有碰撞。

车内角色在局部坐标中移动，走到打开的门口时切换到车外物理。关闭的门阻挡通行。司机离座后自动刹车，角色跳跃受车内高度限制。重力枪操控的货物使用刚体接触检测，固定货物按占用格记录。耐久归零时发出 EventBus.cargo_destroyed，播放碎裂效果。货物爆炸和连锁伤害留待后续开发。

## 家具系统 v1.2

- Furnishing.gd 中的 SPECS 按家具编号记录重量、耐久、功能、词条和设备参数。品质决定色标和证书要求。烹饪、用电与降温直接读取型号参数。
- FurnitureWork.gd 管理长按施工、工具损耗和分段维修。安装与拆除完成时更新载重及重心。默认内饰总重为 198 kg，WheelUnit.gd 按此设置弹簧预载。
- Cabin.environment_at 提供区域环境输入，Cabin.effects 汇总热量和降温。湿度暂时只有输入接口和湿润响应。任务、拾取、制作可调用 Cabin.acquire，正式获取途径仍待接入。
- 在项目目录运行 `godot --headless --fixed-fps 60 res://tests/FurnitureTest.tscn` 测试长按中断、维修、包装、存档兼容、外墙安装和交易。

## 工坊系统

- Mount.gd 为车体与橱柜共用的面板开孔、承重面边界和射线计算。CoachSkin.gd 管理追加门窗。原厂铰链门与新增卷帘门分别处理旋转和升降。
- Packing.gd 声明家具名称、类别和包装规格。家具编号对应一个实例，打包时保留柜内物品。VehicleGrid 在原有三个回收物品编码外增加家具和设备的旋转编码，旧存档保持可读。
- Utility.gd 管理设备端点、按钮绑定、电量、发动机和烹饪。Kit.gd 绘制接线、轮盘和烹饪界面。改装、设备与柜内状态变更走可靠同步，移动和实时温度走高频快照。
- 新增的 WorkshopTest 包含打包回装、过门、实物发动机更换、断电、绑定、料理和读档检查。运行截图场景时给 Preview.tscn 传入 -- workshop。

## 组件与存档

- FreeBuildTest 覆盖双舱通行、独立温度和货位、双光伏、偏置尾门、卷帘门、尾窗和平台叠装。Preview.tscn 使用 -- freebuild 拍摄双舱示例。

- ModuleRig.gd 在房主端按视线计算安装方案，检查门扇运动范围、父组件承重面、场景碰撞、玩家与货物。每件组件有独立编号，保留旧存档编号，按需分配新实例，换下后耐久保留。主舱切换保留驾驶室、底盘、兼容组件和货物。
- CoachSkin.gd 从完整侧壁扣除已安装门窗和侧舱通道的矩形范围。剩下的墙片同步生成可见表面和实体碰撞。尾壁同样按实际门窗开孔，驾驶室侧窗使用贴合车体的补板。
- ModuleArt.gd 构造扩展几何和碰撞，ModuleView.gd 负责本地预览、装配面板、焊枪和暂存提示。预览模型没有实体碰撞。
- Cabin.gd 处理小锤和家具。改装冲突只改变家具的安装和开关状态，柜内背包随家具编号保留。VehicleGrid.gd 支持主货区、侧舱与平台的独立货位。
- 存档增加可选 rig 字段，记录舱型、门窗位置、组件树、耐久、暂存编号、侧舱温度和附加货位。旧档使用原厂门窗与标准旅行舱。联机两端须使用相同版本。

## 代码入口

| 位置 | 用途 |
| --- | --- |
| autoload/NetworkManager.gd | ENet 连接和断开，默认 1 个房主和 1 个客机 |
| autoload/GameState.gd | 路段、路线、经济和升级参数 |
| autoload/SaveSystem.gd | 版本化 JSON 存档，保存车辆位置、开关、站点生成记录、货物状态，兼容读取 M1、M2、M2.1 和 M3 系列 |
| scripts/Main.gd | 场景生命周期、输入、服务器校验和同步、站点操作 |
| scripts/PlayerController.gd | 车外角色物理、车内局部位置、驾驶位与车门 |
| scripts/VehicleController.gd | CharacterBody3D、车身姿态、车速与转向、车体材质和驾驶舱 |
| scripts/WheelUnit.gd | 独立轮心高度与速度、胎面采样、弹簧与减振器、轮胎碰撞体和联机姿态 |
| scripts/TireItem.gd | 单条轮胎的名称、品质、耐久与存档校验 |
| scripts/VehicleGrid.gd | 连续 8×8 货区，举货时用 cargo_area.gdshader 绘制点阵及圆角边框 |
| scripts/DoorHinge.gd | 随车单轴转动、门板碰撞扫掠、抓点力矩和电动开合 |
| scripts/FieldProps.gd、Movable.gd | 可搬动物件、刚体接触、按稳定编号保存姿态 |
| scripts/Flux.gd | 显示实际抓点、光束、门角度和物件质量 |
| scripts/GravityGun.gd、CargoSystem.gd、LoadBody.gd | 射线抓取、刚体牵引、投掷、拾取所有权、货物网络编码 |
| data/*.tres | 货名、颜色、价格、压油量、物品温度、占格和高度，可在检查器修改 |
| scripts/Desert.gd、Geo.gd | 公路、风机、站点、积沙与程序化几何 |
| scripts/Meadow.gd、shaders/ | 湖面、远山、树木、草地、云层、日照和雾 |
| scripts/Cabin.gd、Fixtures.gd | 装修、设备、窗帘、天窗和梯子，家具品质用 0 到 3 表示三级至特级 |
| scripts/Thermal.gd | 每个模块实例各自维护温度。当前房车只有一个主舱，整个车尾均计入主舱 |
| scripts/Cockpit.gd | 木饰驾驶台、方向盘、斜面中控、杯架、座椅、灯光和交互定位 |
| scripts/Instruments.gd | 单个视口绘制舱温、时速、燃油三块表和两块状态屏，按读数变化刷新 |
| scripts/Mirrors.gd | 两个外后视镜和一个车尾摄像头视口。车内可见时最高约 20 Hz，车外近处约 10 Hz，镜面及仪表使用独立渲染层以免递归 |
| scripts/Refinery.gd | 右侧油箱盖、投入口检测、压油量与 100 L 上限 |
| scripts/Inventory.gd | 背包和六处车内储物共用的格子、旋转、序列化与交换校验 |
| scripts/Survival.gd | 三段生命、体力、热伤害与燃烧、背包占格，预留 cold_exposure 信号 |
| scripts/Tablet.gd、Supplies.gd | 背包与柜子共享拖拽、悬停卡和单击菜单，负责补给台与丢下的小物品 |
| scripts/Inspection.gd | 将家具与货物包围盒投影到屏幕，绘制信息卡、交互标签、短时受损条 |
| scripts/CargoMesh.gd | 三种货物的几何细节，按材质合并表面并复用网格 |
| scripts/Hud.gd、Sound.gd | 中文界面、情境提示、合成引擎声与提示音 |

房主计算物理、抓取归属、货舱占用与结算。客机上行发送移动输入、视角和交互请求，交互使用可靠 RPC。房主通过 MultiplayerSynchronizer 以约 20 Hz 下发状态，客户端在本地更新视角。散落或手持货物每件 17 字节，固定货物每件 3 字节，整帧使用 DEFLATE 压缩，每个离开初始位置的场景物件增加 11 字节。同步包上限调至 8192 字节以容纳大量散落物件。当前未做高延迟下的运动预测与回滚。

## 车舱交互

- Cabin.advance_ladder 在房主物理帧中更新伸缩长度。角色阻挡和货物碰撞使用同一个随梯子伸缩的包围盒。房主下发当前伸展比例，客机同步模型和碰撞。两端都应升级到 M4.3。
- Inspection 统一管理准星信息卡，Cabin 只在小锤拆除模式标记可拆卸家具。
- Thermal.gd 按所在舱室计算通风、货物和设备的影响，再平滑趋近目标温度。

## 牵引与碰撞

货物编号为 0 至 255，侧门和尾门为 256、257，场景物件从 260 开始，背包掉落物占用 360 至 407。房主按准星首次命中点计算局部坐标。弹簧力作用在抓点和质心，阻尼按抓点瞬时速度计算。R 开启姿态辅助，投掷按质量施加冲量。固定货箱对刚体使用第 5 层碰撞，玩家仍按格子选取。

门板绕外置铰链转动。DoorHinge 根据抓点和牵引目标的力矩更新角速度，并沿圆弧分步检查障碍。开关驱动与手动牵引共用同一个门板和限位。侧门与尾门在关门时的中心分别为 (1.50, 1.73, −0.51) 和 (0, 1.73, 5.70)，两者在铰链局部坐标的退距均为 0.137 米。修改模型时请同时检查 Source/build_rv.py 和 DoorHinge.gd。

工程使用 Godot 4.4.1 自带的 3D 物理。车体仍由车辆控制器求解，固定家具、建筑和植被不参与自由抓取。车内与车顶直接扔下的小件先随车固定，用重力枪提起后转为独立刚体。存档恢复位置、朝向与门开度，释放抓取并清零速度。M4.3 能读取旧档，旧版本无法识别新增的姿态字段。

## 货物信息和受损反馈

在 data/*.tres 里设置 category，可选的 traits 字符串数组每项显示一行。物品温度由 temperature_label 转换为描述，旋转后的尺寸取自货舱占格逻辑。traits 只负责展示，不改变数值。新增中文词条时须在 Roadlight.otf 中包含对应字形。

房主在 LoadBody 的碰撞扣减和 VehicleGrid.shock 的每个货物锚点发出受损事件。Main 使用可靠 RPC 通知搭档，包含变更前后的耐久和撞击位置。散货用原 ID，固定货物用负数 −1 − 锚点索引。信息卡跟随目标，未瞄准时小条持续 1.6 秒。货物破碎后，短条保留在最后的世界位置。双方需使用同一游戏版本。M3.2 沿用 M3.1 的版本 5 存档，主机保存自己的背包和共享车舱。

## 湖岸画面

起点前方的两个减速带使用与显示网格相同的三角面碰撞。各轮沿滚动方向采样三个点，按轮胎圆弧求支撑高度。VehicleController.suspend 以至少 360 Hz 的子步长积分车身和车轮，压缩与伸展极限分别为 16.3 和 27 厘米。前轮按内外侧采用不同的转向角。

轮位键 LF、RF、LB、RB 分别对应左前、右前、左后和右后。主机在停车时可调用 VehicleController.exchange_tire(key, item) 传入独立的 TireItem，成功返回旧轮胎，失败返回 null。装入同一实例两次会被拒绝。换胎菜单和爆胎效果尚未实现。旧档缺少 tires 字段时沿用新车默认配置。

路面、地面碰撞和路旁植被共用 GameState.elevation。每 180 米包含 4.2 米长坡、1.55 米短坡和一组起伏路。路左是湖面，路右是缓坡和装货区。积沙与物资数量由路线设置控制。日照根据车辆位置由早晨过渡到夜晚，倒车时倒推，停车后风和云继续移动。车头两束暖色聚光灯由中控台「车灯」按钮 控制，仪表台另有常亮小灯。

- Geo.gd 缓存带倒角的零件和可平铺高度纹理。finish.gdshader 使用物体局部坐标投射纹理，由 FINISHES 配置金属度、粗糙度、微表面凹凸和清漆。road.gdshader 按世界坐标生成路面颗粒、磨损标线与轮迹。
- 修改草量可调整 Meadow.gd 中 dressing 的每段采样数。MultiMesh 以 10 米分段，62 米外的草丛不再绘制。
- shaders/meadow.gdshader 控制分段漫反射、草叶摆动、树冠色带和水面闪光。shaders/sky.gdshader 负责天空渐变、太阳光晕和程序化云。
- 调整阴影范围、环境光和雾密度时请同时检查驾驶舱、回收棚和车内货舱。tests/Preview.tscn 可生成固定机位截图。

## 模型

assets/Camper.glb 是独立中性灰白车壳，根节点位于地面中心，车头在 Godot 中朝向 −Z。含车头约 9.5 × 3.1 × 3 米，打开的门扇、保险杠和轮毂会超出主壳。四轮和双门分别有变换节点。游戏运行时重新指派材质并驱动车轮及弹簧，并另行搭建仪表、方向盘和货格。

压缩包的 Source/Camper.blend 可直接编辑。若要从脚本重新生成，请先备份模型文件，再从解压根目录运行以下命令。脚本会重写 .blend 和 .glb。

```sh
blender -b -t 3 -P Source/build_rv.py
```

## 回归检查

以下命令在 Roadlight 目录运行，godot 需指向 Godot 4.4.1。先完成一次资源导入。测试使用独立存档路径。

```sh
godot --headless --import
godot --headless --fixed-fps 60 res://tests/CabinTest.tscn
godot --headless --fixed-fps 60 res://tests/DeckTest.tscn
godot --headless --fixed-fps 60 res://tests/DetailTest.tscn
godot --headless --fixed-fps 60 res://tests/MotorTest.tscn
godot --headless --fixed-fps 60 res://tests/AxleTest.tscn
godot --headless --fixed-fps 60 res://tests/FieldTest.tscn
godot --headless --fixed-fps 60 res://tests/ModuleTest.tscn
godot --headless --fixed-fps 60 res://tests/WorkshopTest.tscn
godot --headless --fixed-fps 60 res://tests/Keyboard.tscn
godot --headless --fixed-fps 60 res://tests/Playtest.tscn -- solo
```

两个终端先后启动以下命令，在同机回环地址检查三站共 33 件散货、跨格装载、门控和乘客行驶中下车的同步。两端使用相同的测试场景。替换为 Disconnect.tscn 可检查房主退出后的客机行为。

```sh
godot --headless res://tests/Playtest.tscn -- host
godot --headless res://tests/Playtest.tscn -- client
```

以下命令分别在 user:// 输出车内外截图、物品交互截图和房车生活截图。第二组会让马达实际落地，并在耐久条消失前拍摄。

```sh
godot --fixed-fps 12 res://tests/Preview.tscn
godot --fixed-fps 12 res://tests/Preview.tscn -- inspect
godot --fixed-fps 10 res://tests/Preview.tscn -- showroom
godot --fixed-fps 10 res://tests/Preview.tscn -- motor
godot --fixed-fps 10 res://tests/Preview.tscn -- axles
godot --fixed-fps 60 res://tests/Preview.tscn -- field
# 通过视角和滚轮操作侧门，序列帧写入 user://tug
godot --fixed-fps 60 res://tests/FieldDemo.tscn
godot --fixed-fps 10 res://tests/Preview.tscn -- cockpit
godot --fixed-fps 10 res://tests/Preview.tscn -- inventory
godot --fixed-fps 8 res://tests/Preview.tscn -- cabin
godot --fixed-fps 8 res://tests/Preview.tscn -- layout
godot --fixed-fps 10 res://tests/Preview.tscn -- details
# 向 user://ramp 写入 102 张连续画面。以 24 fps 播放可看到 0.4 倍速悬挂运动。
godot --fixed-fps 60 res://tests/SuspensionDemo.tscn
```

发布预设已排除 tests 目录。重新导出需要安装同版导出模板。字体来自 Noto Sans CJK SC 的字形子集，新增文案时可替换成完整字体，授权见 assets/OFL.txt。

## 在 Mac 上导出

macOS 预设使用 Universal 二进制，包含 arm64 和 x86_64。工程已开启 ETC2/ASTC 纹理导入。先通过「编辑器 → 管理导出模板」安装 Godot 4.4.1 对应模板，再打开「项目 → 导出」，选择 macOS。可直接导出到可写目录下的 Roadlight.zip。默认使用引擎内置的临时签名，包标识为 game.roadlight.prototype，供开发测试使用。如需公开分发，请换成自己的标识，使用 Developer ID 签名并完成 Apple 公证。
