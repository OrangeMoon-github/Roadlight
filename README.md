# 余晖公路 · Roadlight

第一人称房车回收游戏，支持单人和双人 IP 直连。沿着一条贯穿三座回收站的湖岸公路出发。可以一路开过去，也可以随时起身、走到车尾、开门下车，或把方向盘交给搭档。

![湖岸公路上的房车](Screens/CleanBody.png)

## 开始游戏

1. 克隆本仓库或下载并解压源码。用 **Godot 4.4.1 标准版**导入 [Roadlight/project.godot](Roadlight/project.godot)，等首次资源导入完成后按 F5。
2. 选择「单人出发」。对准写有 DRIVE 的椅背按 E 入座，按 W 加速。开车时可用鼠标自由环顾，低头对准仪表台上的按钮按左键或 E。
3. 也可以先从右侧门走出去，拿起起点的三件货物练习。用左键抓箱子，靠近打开的车门，瞄准货舱地板，滚轮转向，看到绿色预览后按 E 固定。

[快速上手](快速上手.md) · [工程说明与测试](Roadlight/README.md) · [下载 M6.0 源码](https://github.com/OrangeMoon-github/Roadlight/archive/refs/tags/m6-workshop.zip)

## M6.0 房车工坊

按 H 用小锤敲三下，家具就会装箱落地。小箱占 2×1 格，中箱 3×2 格，大箱 4×3 格。用重力枪搬运，用小锤对准箱子按 E 拆包。岛台、侧柜和厨具可以分别收纳。侧舱和平台可收放，侧壁可追加卷帘门与车窗。

| 家具打包箱 | 岛台与嵌入式厨具 |
| --- | --- |
| ![三种尺寸](Screens/Crates.png) | ![独立炉灶](Screens/Cooktop.png) |

长按 Tab 滑动选择装备，松开切换。按 C 拿出接线器，R 切换电力线与控制线。瞄准两个端点各按一次 E。右侧墙上可调发电机档位，车头可打开检修盖更换引擎。

| 装备收藏 | 接线模式 |
| --- | --- |
| ![装备轮盘](Screens/WheelKit.png) | ![生活用电](Screens/Wiring.png) |

灶台提供自由组合与食谱烹饪，完成料理不会自动获得配方。先到起点补给台领取食谱并阅读。更多操作参见[快速上手](快速上手.md)。

| 随身背包 | 火候小游戏 |
| --- | --- |
| ![装备占格](Screens/ToolBag.png) | ![掌握火候](Screens/Kitchen.png) |

## M5.0 房车改装

停车后按 **G**，用**← / →** 或滚轮选组件，左键安装，右键回收。试着拆下右侧门和旁边的全景窗。墙面会自动补齐，重新装上时才会生成门框、踏板或窗帘。车厢侧窗和侧门可以换位置，驾驶室侧窗和尾门按车身形状安装。

| 原车侧面 | 拆掉门窗后 |
| --- | --- |
| ![标准旅行舱](Screens/Standard.png) | ![自动补齐的车壁](Screens/Blank.png) |

从车外瞄准左侧两扇生活区车窗之间的墙面，装上侧挂货舱。回到车内就能穿过新开的通道。受影响的家具会连同柜内物品一起暂存，按 **H** 用小锤重新摆放。主车厢也能整体换成高顶保温舱，驾驶室和底盘保留。

| 确认前显示占用和暂存数量 | 安装后的舱内通道 |
| --- | --- |
| ![重力枪安装](Screens/Assembly.png) | ![侧舱通道](Screens/Portal.png) |

扩展会增加自重、改变重心和车宽。平台可以装货，侧挂平台可收起。薄型冷机需要接电，所在舱室单独控温。组件有独立耐久，靠近后用 **V** 切换维修焊枪。

| 侧舱与薄型冷机 | 维修焊枪 |
| --- | --- |
| ![外接设备](Screens/Annex.png) | ![修复冷机](Screens/Weld.png) |

## M4.3 重力枪与物理交互

先下车，用门框拉杆关上侧门。退开两步，对准门板上的细把手，左键抓住，向下滚动滚轮，再朝车尾移动视角。门板会绕铰链转动，青色光束的末端就是抓点。再按一次左键或 Q 松手。

| 拉开侧门 | 从桶沿吊起空油桶 |
| --- | --- |
| ![抓住把手拉门](Screens/Tether.png) | ![偏心抓取](Screens/Lift.png) |

普通物件用滚轮推拉，按 R 旋转，右键投掷。货箱保留滚轮旋转，用 Shift 加滚轮调距离。起点与各站的路锥、空油桶、木跳板、补给台上的小物品和回收站的周转箱都能搬动。大件可以挡门，车能撞倒路锥。对准小件按 E 放入背包。

侧门和尾门都改成嵌入式门板，保留外置铰链，加装止口和密封条。门框和驾驶台的开关仍能控制两扇门。

| 侧门闭合 | 尾门闭合 |
| --- | --- |
| ![侧门外侧](Screens/Jamb.png) | ![尾门外侧](Screens/RearJamb.png) |
| ![侧门内侧](Screens/Seal.png) | ![尾门内侧](Screens/RearSeal.png) |

## M4.2 短车头与独立悬挂

车头最前端收回约 66 厘米，格栅、灯组和保险杠靠近风挡下沿。四个车轮各自承受路面冲击，弹簧和减振器随轮心上下运动。开局沿路直行，右轮先压上第一块减速带，随后左轮压上第二块。双人模式下，搭档可以站在路边观察车轮和车身的相对运动。

| 前轮与减振器 | 瞄准轮胎查看信息 |
| --- | --- |
| ![前轮轮舱](Screens/Strut.png) | ![轮胎信息卡](Screens/Tire.png) |

四条公路轮胎分别记录品质和耐久。普通过坡不会磨损轮胎，猛烈落地会伤到受冲击的轮胎。读入没有轮胎信息的旧档时，四个轮位各配一条满耐久的三级公路轮胎。当前可检查轮胎，换胎操作尚未开放。

## M4.1 驾驶舱与背包

![从过道望向驾驶舱](Screens/Cockpit.png)

方向盘后面的三块圆表从左至右显示舱温、车速和剩余燃油。中央屏显示行驶方向和门灯状态。中控台上排控制侧门、后门和车灯，下排控制顶灯、风扇和喇叭。顶灯和风扇与车内原设备共用开关，拆走后无法从驾驶台开启。

![驾驶座低头看到的表盘和中控台](Screens/Wheel.png)

按 Tab 打开平板。悬停查看物品，按住左键拖放，拖动时按 R 旋转。单击物品打开「使用 / 扔掉 / 取消」菜单。扔在车内的物品跟着房车走，扔在路边的物品能被碰倒或推走。对准物品按 E 捡回。

| 悬停查看信息 | 单击打开菜单 |
| --- | --- |
| ![物品信息卡](Screens/Tablet.png) | ![操作菜单](Screens/Actions.png) |

## 房车

车头换成斜风挡和短引擎盖，车窗、灯罩和车漆各有独立材质。坐上驾驶座，低头看仪表上的车速、挡位、余油和门灯状态。两侧外后视镜能看到车身旁的路面，中央屏幕显示车尾摄像头的画面。

| 驾驶台 | 左后视镜 |
| --- | --- |
| ![驾驶台与实体开关](Screens/Panel.png) | ![左侧车道](Screens/Mirror.png) |
| ![中央后视屏](Screens/Rear.png) | ![车灯和格栅](Screens/Beam.png) |

停车后从右侧门出来，朝车尾走两步，找到白色的 FUEL 盖板。空手按 E 开盖，用重力枪抓住一件货物，对准入口，按 E 放入或右键投进去。油箱容量 100 L，按货物整件结算，超出容量的部分会损失。

| 车外油箱盖 | 压油口 |
| --- | --- |
| ![位置](Screens/Cap.png) | ![打开后](Screens/Fuel.png) |

![车厢布局](Screens/Cabin.png)

两组吊柜、驾驶座左后方的边柜、厨台底柜和床下抽屉各有一个 8×5 储物空间。瞄准柜面按 E，把物品拖到另一侧，拖动时按 R 旋转。两位玩家能共用柜子。先清空柜子再用小锤回收。

| 查看三级吊柜 | 平板整理 |
| --- | --- |
| ![柜子信息卡](Screens/Locker.png) | ![背包和车内储物](Screens/Storage.png) |

## 车内交互

对准家具，悬浮卡显示名称、品质、安装位置和当前状态。按 H 装备小锤后，可拆卸家具还会显示薄荷绿轮廓。

| 空手查看 | 拿锤拆装 |
| --- | --- |
| ![查看风扇状态和降温幅度](Screens/Fan.png) | ![风扇轮廓和拆卸进度](Screens/FanHammer.png) |

风扇的品质决定最大降幅。相同环境下，三级风扇最多让主舱比不开风扇时低 3°C。在凉爽的天气里开风扇也会继续降温。

驾驶座左边的侧柜有软扶手、杯架和地图槽。伸缩梯放下后会挡住人和货物。从驾驶室一侧对准梯子按 E 上车顶，从车尾一侧按 E 收梯。

![从主驾驶座看向左侧边柜](Screens/DriverSide.png)

## 车尾装货

空手时，车尾是完整的木地板。用重力枪举起货物，靠近打开的车门或走进车厢，就会出现薄荷绿点阵和同色圆角边框。整个 8×8 区域都能装货，大件可以横跨正中。放下、投出或固定后，地板上的提示会消失。

| 空手 | 举起电芯 | 在正中固定 |
| --- | --- | --- |
| ![空手](Screens/EmptyDeck.png) | ![点阵及总边界](Screens/CargoGuide.png) | ![固定后](Screens/Load.png) |

## 房车生活

侧门旁的岛台配有独立厨具和嵌入柜，墙上有风扇和温度计。对面是靠窗单人床，上方有吊柜。靠近后按 E 操作。抬头对准车顶的橙色把手按 E，天窗打开后对准梯子再按 E 就能上车顶。

![伸缩梯和天窗](Screens/Ladder.png)
![从车顶俯瞰公路](Screens/Roof.png)

按 H 拿出小锤，对准家具左键敲三下回收。**← / →** 或滚轮选择已回收的家具和备用矮凳，在地面、墙壁或天花板上自由选位置。绿色预览表示可以按 E 安装。

![锤子与家具轮廓](Screens/Hammer.png)
![自由放置矮凳](Screens/Install.png)

生命和体力各有三段。体力随时间、奔跑和跳跃减少，吃东西可以解锁被体力限制的生命上限。休息时可在当前生命段内自愈，上床休息可跨段回血。起点和回收站的补给台上有食物和水。按 Tab 取出平板，单击物品选择「使用」。

![驾驶员前方视角](Screens/Sight.png)

## 货物和交互

对准货物即可查看名称、类别、占格、耐久、售价、压油量和物品温度。悬浮信息会跟随箱体移动，受损时橙色区段标记刚刚失去的耐久。下面的画面里，准星对着电芯，左侧马达摔落后损失了 26 点耐久。

![瞄准电芯时旁边的马达落地受损](Screens/Impact.png)

三种货物分别使用叠层金属、双筒线圈和带散热片的风扇结构。车内新增包边座椅、木纹地板和带倒角的按钮。车漆、拉丝金属、皮革和橡胶各自使用不同的粗糙度与表面纹理。

## 游戏画面

截图由 Godot 运行测试场景生成，装载示例预先摆放了部分箱子。

![从驾驶位低头操作灯光、车门和喇叭](Screens/Panel.png)
![床下抽屉和靠窗床垫](Screens/Bed.png)
![上坡时的前方视野](Screens/Hill.png)
![暮色下开前灯驶向第三站](Screens/Night.png)
![短车头与前后轮拱](Screens/Profile.png)

## 版本与资源

- [m6-workshop](https://github.com/OrangeMoon-github/Roadlight/tree/m6-workshop) 增加家具打包、电力与控制线路、装备轮盘、可换引擎和烹饪。
- [m5-modules](https://github.com/OrangeMoon-github/Roadlight/tree/m5-modules) 加入可换车厢、动态门窗、侧舱、平台、冷机、临时仓库和焊枪。
- [m4.3-gravity](https://github.com/OrangeMoon-github/Roadlight/tree/m4.3-gravity) 加入抓点牵引、可摆动车门、场景刚体和背包掉落物碰撞，修复关门缝隙。
- [m4.2-suspension](https://github.com/OrangeMoon-github/Roadlight/tree/m4.2-suspension) 缩短车头，加入四轮独立悬挂、轮胎信息卡和错位减速带。
- [m4.1-cockpit](https://github.com/OrangeMoon-github/Roadlight/tree/m4.1-cockpit) 更新木饰驾驶台和指针仪表，背包和柜子统一使用拖放和物品菜单。

- [m4-motorhome](https://github.com/OrangeMoon-github/Roadlight/tree/m4-motorhome) 提供新房车、实时后视镜、车外压油与共享储物。首次继续可读取 M3.2 存档。

- [m3.2-cabin](https://github.com/OrangeMoon-github/Roadlight/tree/m3.2-cabin) 添加家具悬浮卡、梯子碰撞、驾驶位左侧柜和分级风扇。沿用 M3.1 存档。
- [m3.1-deck](https://github.com/OrangeMoon-github/Roadlight/tree/m3.1-deck) 使用一整片隐藏货区、新厨台和靠窗单人床。兼容读取 M3 存档。
- [m3-cabin](https://github.com/OrangeMoon-github/Roadlight/tree/m3-cabin) 保存扩大后的房车、生存状态、家具、主货区温度和平板背包。兼容读取 M1、M2 和 M2.1 存档。
- [m2.1-lakeside](https://github.com/OrangeMoon-github/Roadlight/tree/m2.1-lakeside) 保存材质、货物模型、悬浮信息和受损反馈版本。可读取 M2 存档。
- [m2-free-roam](https://github.com/OrangeMoon-github/Roadlight/tree/m2-free-roam) 保存自由上下车、四轮悬挂和多格货物版本。后续开发在 main 继续。
- [m1-lakeside](https://github.com/OrangeMoon-github/Roadlight/tree/m1-lakeside) 保存第一版湖岸光影移植。[m1-original](https://github.com/OrangeMoon-github/Roadlight/tree/m1-original) 保存初始 M1 荒漠版。
- Source/ 保存房车 Blender 工程与生成脚本。运行游戏无需 Blender。存档和编译产物不纳入版本控制。
