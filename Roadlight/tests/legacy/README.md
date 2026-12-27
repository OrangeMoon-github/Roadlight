# M7 旧回归测试（归档）

这些测试针对重做前的车辆扩展 / 家具系统（ModuleRig、CoachSkin、Cabin、旧重力枪装配、旧存档 v2–v7、天窗/梯子/固定门窗等）编写，相关接口已被新的 `RVBuild` / `FurnitureSystem` / `BuildEditor` 取代，因此整体归档在本目录，仅作为旧行为参考。

当前回归入口请使用 `tests/` 根目录下的：

- `DeepBuildTest.tscn` — 统一目录、自由家具放置、自适应门窗结构、伸缩扩展、主车厢替换、载重、存档与 pack/sync
- `BuildGameplayTest.tscn` — 驾驶、上帝编辑器开合、直接操作任意门、穿门进出、供电/发电、储物与烹饪
- `NetBuildTest.tscn` — 双进程房主/客机同步扩展、门窗状态与家具
- `AxleTest.tscn` / `SuspensionDemo.tscn` — 悬挂与轮胎
- `Disconnect.tscn` — 房主退出后的联机断开流程
