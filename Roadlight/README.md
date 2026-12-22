# 余晖公路 · M1 湖岸回收线

将源码包完整解压，用 Godot 4.4.1 标准版导入本目录的 project.godot，等首次资源导入完成后按 F5。入口为 scenes/Main.tscn。场景由 GDScript 在运行时搭建，在编辑器里只看到根节点是正常现象。无需插件或 Blender 即可运行。操作见压缩包根目录的《快速上手》。

## 本次范围

实现项目说明第 16 节的核心循环。补充了简化的路线选择、积沙路况、油耗、压油、站点存档和 3 种基础货物。所有数值、名称、场景主题和按键均为原型设定，可继续调整。

当前只有一条重复使用的公路和一个回收站模板。两种路线共用地形，物资位置、数量和路况随路线或站次变化。车内按本地坐标行走，按 F 在门口切换车内外。交易在驻车后的车内用快捷键操作。每件货占一个格位，即时固定。未实现焊接进度、外挂损毁、战斗、任务、商人、同伴、生存、烹饪、天气、湿度及完整改装。几何环境以大色块为主，装饰物没有全部配置碰撞。

## 代码入口

| 位置 | 用途 |
| --- | --- |
| autoload/NetworkManager.gd | ENet 连接和断开，默认 1 个房主和 1 个客机 |
| autoload/GameState.gd | 路段、路线、经济和升级参数 |
| autoload/SaveSystem.gd | 版本化 JSON 存档，记录剩余物资编号以避免重复结算 |
| scripts/Main.gd | 场景生命周期、输入、服务器校验和同步、站点操作 |
| scripts/PlayerController.gd | 车外角色物理、车内局部位置、驾驶位与车门 |
| scripts/VehicleController.gd | CharacterBody3D、贴地射线、车速与转向、车体材质和驾驶舱 |
| scripts/VehicleGrid.gd | A、B 两舱各 1×4 格，独立温度、出售、压油 |
| scripts/GravityGun.gd、CargoSystem.gd | 射线抓取、刚体牵引、投掷、拾取所有权、货物网络编码 |
| data/*.tres | 货名、颜色、价格、压油量、温升，可在检查器修改 |
| scripts/Desert.gd、Geo.gd | 公路、风机、站点、积沙与程序化几何 |
| scripts/Meadow.gd、shaders/ | 湖面、远山、树木、草地、云层、日照和雾 |
| scripts/Hud.gd、Sound.gd | 中文界面、情境提示、合成引擎声与提示音 |

房主计算物理、抓取归属、货舱占用与结算。客机上行发送移动输入、视角和交互请求，交互使用可靠 RPC。房主通过 MultiplayerSynchronizer 以约 20 Hz 下发状态，客户端在本地更新视角。货物每件 36 字节，增加物资或人数时需重新测量整个同步包，避免超过 Godot 默认的 1350 字节限制。当前未做高延迟下的运动预测与回滚。

## 湖岸画面

主场景沿用 M1 的道路和站点碰撞。Meadow.gd 只负责表现，不参与驾驶、货物、存档或网络同步。路左是湖面，路右是缓坡。站点右侧留出平坦装货区，草和树均避开棚下通道。积沙和路锥仍由 GameState 控制。

第一段行程从早晨过渡到傍晚，下一个路段反向过渡。日照由站次和车辆里程决定，停车后光照保持稳定，风和云仍会移动。两人共用已有的车辆状态，不新增同步字段。光照没有改变货舱温度规则。

- 修改草量可调整 Meadow.gd 中 dressing 的每段采样数。MultiMesh 以 10 米分段，62 米外的草丛不再绘制。
- shaders/meadow.gdshader 控制分段漫反射、草叶摆动、树冠色带和水面闪光。shaders/sky.gdshader 负责天空渐变、太阳光晕和程序化云。
- 调整阴影范围、环境光和雾密度时请同时检查驾驶舱、回收棚和车内货舱。tests/Preview.tscn 可生成固定机位截图。

## 模型

assets/Camper.glb 是独立中性灰白车壳，根节点位于地面中心，车头在 Godot 中朝向 −Z。主壳约 6.5 × 2.3 × 3 米，打开的门扇、保险杠和轮毂会超出主壳。四轮和双门分别有变换节点。游戏运行时重新指派纯色材质，并另行搭建仪表、方向盘和货格。

压缩包的 Source/Camper.blend 可直接编辑。若要从脚本重新生成，请先备份模型文件，再从解压根目录运行以下命令。脚本会重写 .blend 和 .glb。

```sh
blender -b -t 3 -P Source/build_rv.py
```

## 回归检查

以下命令在 Roadlight 目录运行，godot 需指向 Godot 4.4.1。先完成一次资源导入。测试使用独立存档路径。

```sh
godot --headless --import
godot --headless --fixed-fps 60 res://tests/Keyboard.tscn
godot --headless --fixed-fps 60 res://tests/Playtest.tscn -- solo
```

两个终端先后启动以下命令，在同机回环地址检查满载同步。两端使用相同的测试场景。替换为 Disconnect.tscn 可检查房主退出后的客机行为。

```sh
godot --headless res://tests/Playtest.tscn -- host
godot --headless res://tests/Playtest.tscn -- client
```

tests/Preview.tscn 使用固定视角布置展示场景，运行时在 user:// 输出五张截图。发布预设已排除 tests 目录。重新导出需要安装同版导出模板。字体来自 Noto Sans CJK SC 的字形子集，新增文案时可替换成完整字体，授权见 assets/OFL.txt。

## 在 Mac 上导出

macOS 预设使用 Universal 二进制，包含 arm64 和 x86_64。工程已开启 ETC2/ASTC 纹理导入。先通过「编辑器 → 管理导出模板」安装 Godot 4.4.1 对应模板，再打开「项目 → 导出」，选择 macOS。可直接导出到可写目录下的 Roadlight.zip。默认使用引擎内置的临时签名，包标识为 game.roadlight.prototype，供开发测试使用。如需公开分发，请换成自己的标识，使用 Developer ID 签名并完成 Apple 公证。
