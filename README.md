# 余晖公路 · Roadlight

第一人称房车回收之旅，支持单人和双人 IP 直连。驾驶房车穿过湖岸草地，在回收站用重力枪装货，选择卖出、压油或升级引擎，再驶往下一站。

![湖岸驾驶视角](Screens/Drive.png)

## 开始开发

1. 用 Git 克隆本仓库，或从 GitHub 下载并解压源码。
2. 在 **Godot 4.4.1 标准版**导入 [Roadlight/project.godot](Roadlight/project.godot)，等待资源导入，按 F5。场景在运行时生成，渲染器为 Forward+。
3. 选「单人出发」，按 M 切换路线，W 加速。到站后按 E 离座，再按 F 下车。用左键吸取货物，在车旁按 E 装货。

[快速上手](快速上手.md) · [工程说明与测试](Roadlight/README.md) · [原始 M1 版本](https://github.com/OrangeMoon-github/Roadlight/tree/m1-original)

## 版本与资源

- `main` 是湖岸版开发分支，基于 M1 的 macOS 工程。保留了原来的驾驶、联机、货舱、经济、存档与三平台导出预设。
- `m1-original` 是原始荒漠版标签，保留上传包中的 62 个文件。
- `m1-lakeside` 是第一版湖岸光影移植的标签。
- `Source/` 保存房车 Blender 源文件和生成脚本。运行游戏不需要 Blender。游戏存档和编译产物不纳入版本控制。

## 实机画面

![余晖公路标题](Roadlight-Preview.png)
![到站后的房车与湖面](Screens/Truck.png)
![站点与货物](Screens/Yard.png)
![车内双货舱](Screens/Bay.png)
