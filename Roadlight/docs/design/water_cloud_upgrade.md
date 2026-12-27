# 水面与体积云升级（移植 Godot-RealisticEnvironments 效果）

参考：[itzMeerkat/Godot-RealisticEnvironments](https://github.com/itzMeerkat/Godot-RealisticEnvironments)（代码 MIT © 2026 itzMeerkat；海浪潮汐模拟源自 2Retr0/GodotOceanWaves MIT）。

原仓库要求 Godot 4.8（使用了 `@abstract`、4.8 的 push constant 布局与 4.8 计算管线特性），本项目运行在 Godot 4.4.1；且游戏世界是多湖泊/河流/城镇的内陆地图、整体是卡通手绘 + 轻科幻风格。直接整套塞入 4.8 addons 无法在本引擎运行，因此**把原仓库真正决定观感的核心管线与数据移植进 Godot 4.4.1 兼容的着色器**：

## 云（`shaders/sky.gdshader` + `scripts/MapNZ.gd`）
1. **使用原仓库的 `cloud_noise_bake.glsl` 计算着色器烘焙 3D 噪声**（已保存在 `data/map/cloud_shape_128.bin` 与 `data/map/cloud_detail_64.bin`）：
   - `cloud_shape_128.bin`：128³ Perlin-Worley 形状噪声（云团主体、花椰菜轮廓）；
   - `cloud_detail_64.bin`：64³ Worley FBM 细节噪声（侵蚀边缘成絮状、内部蓬松密度变化）。
2. **沿用原仓库的云密度模型**（`cloud_common.glslinc` 手绘化移植）：
   - 2D 天气场控制局部覆盖率与云型；
   - `shape_noise * cloud_height_gradient` → 按局部 coverage 重映射 → `detail_noise` 侵蚀边缘 + 内部密度调制；
   - 云层采用参考预设的真实尺度：base≈1300m、thickness≈1700m、shape_scale≈5600–11000m、detail_scale≈900–1600m。
3. **体积光线步进与光照**：
   - 38–56 步非均匀步进（入口密、深处疏）+ 5 段向太阳光程自阴影；
   - 双瓣 Henyey-Greenstein 前向散射（银边/暖边）、Beer-Powder 透射、多次散射补光、冷色环境光与地平线暖反射；
   - 高空卷云薄纱 + 增强的太阳光晕/日盘 + 环境泛光（`env.glow_*` 调强）。
4. **天气预设与时间**（参考 `CloudPreset` 参数改编）：
   `fair / clear / cloudy / overcast / storm / golden`，影响天空、云影与水面风浪/云影；
   ```gdscript
   GameState.map_node.set_cloud_preset("cloudy", 8.0)
   GameState.map_node.set_time_of_day(16.75)  # 默认 9.0；16.75≈黄金时刻/日落氛围
   ```
   默认仍为 9:00 + fair，不改变原游戏流程；设置时间后可复现参考截图那种低角度暖阳 + 长太阳路径 + 粉紫/金边体积云的黄昏效果。

## 水（`shaders/map_water.gdshader` + `assets/textures/water/water_wave_grad.png` + `MapNZ`）
1. **多尺度风浪法线贴图**：用 Python 按 JONSWAP 风格风浪谱生成 **整数波矢、无缝平铺**的多频段坡度贴图（512²，已开启 mipmap 且关闭 3D VRAM 压缩，避免锯齿/块状反射伪影），在着色器中三层不同尺度/方向滚动叠加 + 解析风浪波列。
2. **真实感水面着色结构**（参考 `ocean_system` 着色思路）：
   - Schlick 菲涅耳反射（F0=0.02），自定义深蓝天空反射 + 太阳光晕反射，避免 256 分辨率环境立方体贴图在镜面水面放大出块状伪影；
   - **与天空一致的体积云倒影**：直接采样同一套烘焙 Perlin-Worley 形状/细节噪声 + 天气场；
   - 锐利太阳闪光 + 金色光路，随波面法线闪烁；
   - 分通道 Beer-Lambert 深度吸收、浅水沙底、水下焦散、逆光浪峰透光；
   - 岸线 SDF 浅水带（沙→浅青→深青）+ 拍岸花边泡沫 + 湖面阵风白浪条纹 + 河流白水 + 海面白浪；
   - 云影与天空天气预设同步；风力预设驱动湖面/海面波浪强度（`wind_wave`）。
3. 湖水配色加深（Waka: shallow `52c0c2` / deep `07495c`），呈现参考截图那种深蓝基底 + 细碎高光 + 暖色太阳路径。

## 预览
`docs/previews/environment/water_cloud/`：
- 上午/湖面：`clouds_fair_town.png`、`waka_lake_wide.png`、`waka_shore_foam.png`、`waka_sun_glints.png`
- 黄昏/黄金时刻：`golden_hour_lake.png`、`golden_hour_lake_low.png`、`golden_hour_town.png`、`sunset_water.png`、`sunset_town.png`
- 天气预设：`clouds_fair_waka.png`、`clouds_clear_waka.png`、`clouds_cloudy_waka.png`、`clouds_overcast_waka.png`、`clouds_storm_waka.png`

## 回归测试
TownPhysicsTest 4、BuildGameplayTest 27、AxleTest 24、NZMapTest 42、DeepBuildTest 122、EditorGroundTest 239，全部 PASS。
