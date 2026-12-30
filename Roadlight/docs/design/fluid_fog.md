# 湖畔镇夜间流体雾（2D 浅水厚度图 + 解析光线步进）

根据用户提供的 KANA / TechNeko《流体海雾：在 POLYSEA 里做出〈时之笛〉式会动的雾》文章思路实现：
**不存三维雾体**，只维护一张记录“雾有多厚”的 2D 地图，把它当成一层比空气重的浅水，
在 GPU 上按浅水流体方程更新；玩家/房车/爆发会推开雾、挖出洞并在边缘堆起雾脊，之后慢慢流回。
绘制时每像素用解析线段积分做光线步进（14 段，无随机抖动、无台阶、无颗粒），
雾顶随厚度软过渡、头顶浓雾自阴影，细节纹理跟着流动坐标走。

## 已有基础
- 原有 18 个地形跟随 `FogVolume`（`ground_fog.gdshader`）继续负责全城镇低层环境雾与真实灯光体积散射；
- 流体雾是独立的 **Lakeside 局部**层，覆盖 x∈[-64,68]、z∈[-156,80]（132×236 m）。

## 数据结构与模拟（GPU，96×160 网格）
文件：`shaders/fluid_fog_sim.gdshader`（CanvasItem，在 `SubViewport` 中渲染）
- 每格状态（HDR 2D RGBH 纹理）：
  - `R` = 雾厚度（归一化 0..1.05，对应 0..5.5m 世界厚度）
  - `G/B` = 流速 x/y（m/s）
- 网格：96×160（约 1.38×1.48m/格；模拟更新按 30Hz 累加步进，降低回读/模拟开销），天气底雾由 2D `cloud_noise` 沿风漂移生成：
  - 贴地但有体积的雾堤厚度 `base_h = (0.11 + 0.50*wblob) * low_mask * edge`，配合 `max_height=4.2m` → 约 **0.46–2.5 m** 的雾体，低洼处更厚、雾团之间保留空隙；
- 每帧（最多 1/30s 步长）浅水更新：
  1. **半拉格朗日平流**：按速度回追采样上一帧厚度；
  2. **厚度梯度力**：`v -= gravity_gain * grad(h) * dt`（厚处向薄处流，重力增益 3.0）；
  3. **散度/汇聚**：`h = h_adv - dt * div(v) * h * divergence_gain`（散开变薄、汇聚堆高，增益 1.7）；
  4. **速度平滑**：`v += vel_smooth * dt * laplacian(v)`（4.0 m²/s，消掉推力后的格点锯齿）；
  5. **风拖曳 + 摩阻**：风场约 0.35 m/s，摩阻 `exp(-1.1t)`；
  6. **边缘扩散**：`h += edge_diffusion * dt * laplacian(h)`（2.4 m²/s，软化洞边/雾堤）；
  7. **堆高上限**：每格最多为邻格最大值的 1.30× 或底雾的 1.48×，避免陡坎；
  8. **天气弛豫**：`h = mix(h, base_h, 1-exp(-dt/22))`——被挖开的洞约 10–20 秒缓慢合拢；
  9. **边界**：边缘速度/厚度平滑衰减。
- **细节坐标平流**：`shaders/fluid_fog_detail.gdshader` 维护一张 2D 标签图（RG=随流平流的材质坐标），
  每帧用同一速度场反向平流，并按 14s 时间常数轻微拉回世界 UV，既跟随流动又不会无限剪切拉伸。

### 为什么单 SubViewport + 回读
- 最初尝试双 `SubViewport` + `ViewportTexture` 互相采样 ping-pong：跨 SubViewport 的 CanvasItem 采样拿到默认白纹理，模拟会瞬间饱和；
- 改为**单个模拟 SubViewport**：每步开始时 `get_texture().get_image()` 回读上一帧状态/细节图，
  更新成普通 `ImageTexture` 作为下一帧输入；渲染 overlay 直接采样当前 SubViewport 的 `ViewportTexture`（空间 shader 采样正常）。
- 这样只在模拟步进时回读两张 96×160 小图（30Hz 步进），逻辑稳定。

## 推雾交互
- `MapNZ._collect_fluid_impulses(dt)` 每帧收集最多 12 个冲量：
  - **步行玩家**（不在车内）：半径 3.4m，按移动速度施加向外流速与内部变薄（速度 >0.2 m/s 生效；速度 3.6 m/s 时推力 ≈5.5 m/s、变薄率 ≈4.2/s），第一人称走过会留下清晰的暗色通道；
  - **房车**：半径 4.8m，按车速施加向外推力/内部变薄（速度 >0.5 m/s）；
  - **一次性爆发** `MapNZ.add_fluid_fog_burst(pos, radius, strength, thin, life)`：
    旋转踢/爆炸/落水式径向推开 + 挖洞，默认半径 5.0m、推力 8.5、变薄 5.2、持续 0.85s 后衰减；边缘因散度汇聚自然堆起雾脊，之后由弛豫/回流慢慢合拢。
- 当前用于玩家/房车连续推开；后续可把爆炸、战斗命中直接调用 `add_fluid_fog_burst`。

## 渲染（屏幕空间 raymarch）
文件：`shaders/fluid_fog_raymarch.gdshader`（spatial `FluidFogOverlay`，`layers=4`、`render_priority=110`、`blend_mix`）
- 根据 `hint_depth_texture` 重建视线和场景距离，跳过天空/超远（raw depth >230m）；
- 与 Lakeside 局部雾盒求交后走 **14 段**，每段两端各采样一次 2D 厚度图 + 流动细节图（15 次共享端点采样，端点同时复用采样地形高度）；
- 雾顶高度 = 地形高度 + 厚度图（米）；厚度图在段内按线性插值；
- **三层垂直结构**（体积感 + 层次感，全部解析积分）：
  - 低层贴地纱：厚度下方约 0–50%，软顶 `soft=max(0.46*低层厚度, 0.10)`；
  - 中层雾堤：约 30%–78% 厚度之间，由随流细节 `d1`（`smoothstep(0.40,0.66)`）间断开启，形成滚动雾堤；
  - 上层卷须：约 58%–100% 厚度之间，由随流细节 `d2`（`smoothstep(0.48,0.74)`）间断开启，形成翻卷的顶部薄团；
  - 每层用 `clamp_antideriv` 精确积分；带层用“顶面 ramp − 底面 ramp”取带内积分；
- **解析积分**：`g=(top-y)/soft`，`soft = max(0.5*厚度, 0.30)`，用 `clamp_antideriv` 精确计算该段落在软雾顶内的平均密度（无抖动、无颗粒、无台阶）；
- **软雾顶**：厚度越大，顶部渐淡范围越宽；细节图还会调制顶部软过渡与密度，形成随流纹理；
- **自阴影**：越靠近雾底（头顶雾气越厚）越暗（`self_sh = exp(-depth*0.95)`），雾顶受光更亮；
- 散射光：
  - 冷环境光 `fog_tint=(0.29,0.41,0.67)*ambient_power(0.16)`；
  - 月光前向/后向相函数散射 `moon_power=0.46`；
  - 每帧挑 4 盏最靠近视野焦点的湖畔夜灯做暖色距离衰减散射，雾在路灯附近泛暖光；
- 密度 `density_per_m=0.56`（体积变厚后降低密度避免一整片死白），透过率 `exp(-tau)`，输出 `ALBEDO=acc/a, ALPHA=a`；
- 时间窗：`fluid_fog_amount = ground_fog_strength * smoothstep(0.05,0.45,night_strength) * (0.38+0.62*fog_phase)`；
  21:30 约 0.38，午夜 1.0，清晨淡出，白天为 0 且 overlay 隐藏；相机距湖畔镇中心 >245m 自动隐藏。

## 预览
`docs/previews/environment/night_fluid_fog/`
- `compare_player_trail.png`：步行前（有体积感的贴地三层雾）vs 步行后（第一人称走过留下一道清晰暗色通道）
- `vol_base_0030.png`：贴地但有体积、带中层雾堤/上层卷须和空隙的层次雾
- `player_walk_trail_0030.png`：真实步行玩家移动产生的通道效果
- `vol_street2_0030.png`：商业街雾景
- `vol_day.png`：白天关闭

## 可调参数
- 模拟：`relax_tau=24`（洞合拢时间）、`gravity_gain=3.0`、`divergence_gain=1.7`、`edge_diffusion=2.4`、`vel_smooth=4.0`、`wind_vel≈0.35`、`base_h=(0.11+0.50*wblob)`
- 渲染：`density_per_m=0.56`、`max_height=4.2`、`ambient_power=0.16`、`moon_power=0.46`、`lamp_power=1.70`；`base_h=(0.11+0.50*wblob)`
- 交互：`add_fluid_fog_burst` 半径/推力/变薄/持续时间；玩家/房车半径与推力在 `_collect_fluid_impulses` 中

## 测试
全量测试：TownPhysicsTest 45、BuildGameplayTest 27、AxleTest 24、NZMapTest 92、DeepBuildTest 122、EditorGroundTest 239、LidoTest 14。
