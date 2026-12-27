# 道路网络 v4（规划与接入说明）

## 设计原则
1. **城镇内主街只由城镇地表 Decal 绘制**，城外道路带只接到镇主街原入口（gateway），不再随意穿镇；镇口 38 m 内道路带渐缩到主街 9 m 宽并降到贴花高度平顺并入主街（避免宽路带突然截断/压到建筑或道具）。
2. **路网显式图结构**：每条非步道道路只允许在镇口或显式 declared junction（J_B / J_R / J_S / J_W）连接；所有交叉口共享同一坐标/高程，交叉口处有整平圆盘 + 无标线沥青补丁 + 水平碰撞盘。没有未声明的十字交叉/斜穿。
3. **道路分级**：
   - `highway`（湖岸公路、盆地公路）：双车道沥青宽 11.6 m，最大纵坡实测 ≤ 6.7%；
   - `sealed`（南岸环线、渡口公路、湖谷公路）：窄沥青宽 9.2 m，最大纵坡 ≤ 13.6%；
   - `gravel`（风脊碎石路）：碎石土路宽 7.2 m，最大纵坡 ≤ 15.4%；
   - `4wd`（雨林越野路）：越野土路宽 5.6 m，最大纵坡 ≤ 13.0%；
   - `trail`（湖西/牧场河岸/山脊观景/镜湖步道）：徒步小径宽 3 m，仅视觉、贴地无车辆碰撞。
4. **选线约束**：25 m 网格边坡度感知 A*：限制各类型最大纵坡、避开湖泊/海面/雾湖/镜湖、避开城镇建筑/设施和 POI 营地/遗迹/路牌，河流可短距离桥跨、禁止沿岸并行，远离既有道路（除共享端点附近 24 m 外高度排斥并行/交叉）。
5. **路基**：道路纵断面先按地形平滑（保留镇口/交叉口端点公共高程），再用最近线段投影法把 10 m 高度场整平为水平路床（不产生旧版逐采样覆写误差/大挖大填）；交叉口先做圆形 aprons 整平；桥跨范围跳过路基整平并生成拱形桥面。
6. **桥梁**：跨河处自动识别连续水段为桥；MapNZ 生成护栏（上下横梁+立柱，含碰撞）、桥墩+盖梁、两端桥台；桥面与道路同为水平横断面。
7. **城镇内部修正**：将金草酒馆、南岸牧场合作社、渡口站房/货仓移出街道净距；湖湾油泵移到主街东侧；咖啡馆/船屋/合作社/渡口站房/货仓旁的街道与小径改线绕开；城镇贴花只覆盖人工地表 alpha，自然草地由 Terrain3D 呈现。

## 节点/交叉口
- 镇口：湖湾南/北（Lakeside S/N）、金草南/东北（Tussock S/NE）、南岸南/北（Southfield S/N）。
- T/Y 型交叉口：`j_b`（湖岸公路×盆地公路）、`j_r`（湖岸公路×雨林越野路）、`j_s`（湖岸公路×南岸环线）、`j_w`（盆地公路×风脊碎石路），半径 9.5 m 铺装盘。
- 步道起点：湖湾西缘、南岸牧场南缘（town edge）、风电场（Road 终点）、湖谷营地停车点。

## 最终道路表
| 道路 | 类型 | 起点 → 终点 | 长度 km | 桥梁 |
|---|---|---|---|---|
| 湖岸公路 LAKE HIGHWAY | highway | lakeside_s → j_b | 0.48 | 0 |
| 湖岸公路 LAKE HIGHWAY | highway | j_b → j_r | 4.98 | 0 |
| 湖岸公路 LAKE HIGHWAY | highway | j_r → j_s | 1.88 | 0 |
| 湖岸公路 LAKE HIGHWAY | highway | j_s → southfield_n | 0.42 | 0 |
| 盆地公路 BASIN HIGHWAY | highway | j_b → j_w | 3.69 | 0 |
| 盆地公路 BASIN HIGHWAY | highway | j_w → tussock_ne | 2.67 | 0 |
| 南岸环线 SOUTH LOOP | sealed | tussock_s → j_s | 4.76 | 0 |
| 渡口公路 FERRY RD | sealed | southfield_s → south_ferry | 2.79 | 0 |
| 湖谷公路 GLACIER VALLEY RD | sealed | lakeside_n → glacier_valley_parking | 2.95 | 1 |
| 风脊碎石路 WIND RIDGE RD | gravel | j_w → wind_farm | 9.5 | 1 |
| 雨林越野路 RAINFOREST TRACK | 4wd | j_r → rainforest_parking | 7.97 | 1 |
| 湖西步道 LAKE WEST TRACK | trail | trail_start → trail_end | 6.08 | 0 |
| 牧场河岸步道 PASTURE RIVER TRACK | trail | trail_start → trail_end | 1.0 | 0 |
| 山脊观景步道 RIDGE VIEW TRACK | trail | wind_farm → ridge_view | 0.84 | 0 |
| 镜湖步道 TARN TRACK | trail | glacier_valley_parking → tarn_shore | 0.62 | 0 |

## 可复现流程
```
python3 docs/design/road_network_v4.py      # 生成 docs/design/road_network_v4.json + /tmp/road_v4_preview.png
python3 docs/design/bake_game_map.py        # 高度场/水平路床/桥范围/交叉口/城镇 pad
python3 docs/design/bake_environment.py     # 城镇贴花（人工地表 alpha）/水体/岸线
python3 docs/design/bake_t3d.py             # Terrain3D 4m 高度/控制图
Godot --headless --path . --import
```
旧脚本 `reroute_roads.py` / `road_routes_v3.json` 仅作为 v3 规划走廊参考，不再写入游戏数据。

## 校验（road_network_v4.py 内置）
- 全部道路 `townpts=0, forb=0, poi=[]`；未声明交叉 `crossings=[]`；
- 城镇街道/小径与建筑占地净距校验 0 冲突（见 `docs/previews/README.md` pass 3 说明）；
- 最终烘焙后所有道路最大纵坡：highway ≤ 6.7%，sealed ≤ 13.6%，gravel 15.4%，4wd 13.0%，trail ≤ 13.0%。
