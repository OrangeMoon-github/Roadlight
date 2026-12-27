# 地面与道路去斑驳（统一干净的手绘表面）

问题：地面与道路出现“这边浅一点那边深一点”的脏感，道路尤其明显。
根因不是单一贴图，而是多层叠加：
1. 手绘贴图本身含大尺度明暗云状斑块：`asphalt_handpainted_albedo`（L std 7.5）、`painted_grass_albedo`（L std 21.5）、`painted_gravel/dirt`（std 16–18）、`pasture/tussock_alb`（std 23）；
2. `tools/gen_ground_pbr.py` 用 `stretch()` 把清理后仍残存的极低反差放大成满量程高度/AO/法线/粗糙度，重新制造出大片深色 AO 斑块与起伏（道路暗块的主因）；
3. `map_road.gdshader` 的轮迹压暗、宽碎石路肩混合、磨损标线、较强法线起伏；
4. `map_terrain.gdshader`/道路/铺地/草地/草卡上的云影斑块（地形 0.55、道路 0.42、铺地 0.25）把整个地面切成一块亮一块暗；
5. 城镇地面贴花 PNG (`town_*_ground.png`) 中烘焙了旧的云状明暗。

## 修复
### 1. 贴图去斑（`tools/clean_ground_mottling.py`）
按频率分离亮度 `L = mean + 低频 + 中频 + 高频`，压低低频/中频、保留高频细节：
- `asphalt_handpainted_albedo`：L std 7.5 → **3.6**（p5/p95 79.9–86.8）
- `painted_gravel_albedo`：std 17.9 → **5.5**
- `painted_dirt_albedo`：std 16.6 → **5.8**
- `grass_handpainted_albedo` → 重新生成 `painted_grass_*`：std 21.5 → **8.9**（p5/p95 103.5–129.5）
- `pasture_alb` / `tussock_alb`：std 23 → **17.8 / 18.1**，保留 Alpha 数据；
- `town_*_ground.png` 城镇贴花：std 15–18 → **10.4–10.6**，保留 Alpha 遮罩；
- 铺地贴图（stone/terracotta/marble/planks）温和压平低频斑块。
同时保留色相与细微笔触/草叶/颗粒。

### 2. PBR 生成改为微浮雕（`tools/gen_ground_pbr.py`）
- 草地与沥青的高度/法线/粗糙度只使用**高频微浮雕**，不再把低反差云斑 `stretch()` 成满量程；
- AO 改为接近均匀的微弱点蚀（0.90–1.0），粗糙度标准差降到 0.01；
- 沥青法线强度 2.1（原 4.6），草地 1.05（原 1.65）。

### 3. 着色器降噪
- `map_road.gdshader`：
  - 轮迹压暗 0.08→0.025、粗糙度变化 0.04→0.012；
  - 路肩混合宽度 0.128→0.072、强度 0.93→0.78，路肩颜色压暗到与沥青同值（不再泛白）；
  - 标线磨损破裂减弱（0.68+0.32*wear），标线提亮且更稳定；
  - 法线强度 0.82/0.68/1.25/1.10 → 0.50/0.44/0.78/0.72；`AO_LIGHT_AFFECT` 0.55→0.25；
  - 云影压暗 0.42→0.14。
- `map_terrain.gdshader` 云影 0.55→**0.20**；
- `painted_ground.gdshader`：真正使用 `swath_strength` 控制极轻微柔和色带（±1–2%），云影 0.25→**0.10**；`PaintedGround` 各材质 swath 0.03–0.05→0.015–0.025；
- 草叶/草卡云影 0.20→0.11（直射 0.60→0.38），Meadow 0.3→0.14。

## 结果
- 道路成为均匀、干净、哑光的蓝灰石板面，带轻微细颗粒与柔和车辙/路肩，不再有大片黑斑或亮斑；
- 草地地面与远景丘陵明暗均匀，只剩轻微手绘色带与柔和草叶纹理；
- 城镇贴花、广场铺地同步干净；草甸近景仍然丰富但不脏。

## 预览
- `docs/previews/environment/ground_cleanup/tussock_road_clean.png`
- `docs/previews/environment/ground_cleanup/lakeside_clean.png`
- `docs/previews/environment/ground_cleanup/meadow_clean.png`

## 回归测试
TownPhysicsTest 4、BuildGameplayTest 27、AxleTest 24、NZMapTest 42、DeepBuildTest 122、EditorGroundTest 239，全部 PASS。
