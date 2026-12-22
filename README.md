# 余晖公路 · Roadlight

第一人称房车回收游戏，支持单人和双人 IP 直连。M2 把三座回收站放在同一条湖岸公路上。可以一路开过去，也可以随时起身、走到车尾、开门下车，或把方向盘交给搭档。

![起步时的主驾驶座与仪表台](Screens/Seat.png)

## 开始游戏

1. 克隆本仓库或下载并解压源码。用 **Godot 4.4.1 标准版**导入 [Roadlight/project.godot](Roadlight/project.godot)，等首次资源导入完成后按 F5。
2. 选择「单人出发」。对准写有 DRIVE 的椅背按 E 入座，按 W 加速。开车时可用鼠标自由环顾，低头对准仪表台上的按钮按左键或 E。
3. 也可以先从右侧门走出去，拿起起点的三件货物练习。用左键抓箱子，靠近打开的车门，瞄准货舱地板，滚轮转向，看到绿色预览后按 E 固定。

[快速上手](快速上手.md) · [工程说明与测试](Roadlight/README.md) · [下载 M2 源码](https://github.com/OrangeMoon-github/Roadlight/archive/refs/tags/m2-free-roam.zip)

## M2 游戏画面

截图由 Godot 运行测试场景生成，装载示例预先摆放了部分箱子。

![从驾驶位低头操作灯光、车门和喇叭](Screens/Panel.png)
![后门装货与点阵预览](Screens/Load.png)
![上坡时的前方视野](Screens/Hill.png)
![暮色下开前灯驶向第三站](Screens/Night.png)
![站旁的房车](Screens/Rig.png)

## 版本与资源

- [m2-free-roam](https://github.com/OrangeMoon-github/Roadlight/tree/m2-free-roam) 保存自由上下车、四轮悬挂和多格货物版本。后续开发在 main 继续。
- [m1-lakeside](https://github.com/OrangeMoon-github/Roadlight/tree/m1-lakeside) 保存第一版湖岸光影移植。[m1-original](https://github.com/OrangeMoon-github/Roadlight/tree/m1-original) 保存初始 M1 荒漠版。
- Source/ 保存房车 Blender 工程与生成脚本。运行游戏无需 Blender。存档和编译产物不纳入版本控制。
