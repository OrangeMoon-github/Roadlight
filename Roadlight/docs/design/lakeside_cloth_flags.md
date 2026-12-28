# 湖畔镇道路两侧旗帜布料化 + 随风轻动

## 目标
精修湖湾镇（Lakeside · South Quay）生动感：把主街两侧路灯上的 W / LAKE 竖旗从硬质矩形板升级为有织物感的布料，并能随风轻轻摆动；原有红/青配色、金色横条、W / L A K E 字样与位置保持一致。

## 实现
### 1. 动态布旗几何（不覆盖旧素材）
- 旧旗帜面板原本合并烘焙在 `assets/quay/lamps0_detail.res`、`lamps1_detail.res` 里。
- 在 `scripts/Quay.gd` 中运行时剥离旧刚性旗面：`_strip_rigid_flag_panels()` 按已知本地包围区（x 0.16–1.28, y 1.66–3.507, z ±0.26）剔除旧旗面/字样/金条三角面，**保留顶部金色横杆作为固定挂杆**，也保留路灯、灯罩、灯臂等全部原几何；磁盘上的 `.res` 素材原样未改。
- `_make_cloth_flag_mesh()` 生成 16×22 细分布旗网格（0.98×1.79m，顶部 UV.y=0 固定，向下垂挂），位置与原旗面完全一致（中心 x=±5.18m，顶部 y≈3.565m，z 为 -91/-61/-31/-14/14 五处）。
- 每处路灯左右各一面，共 10 面：西侧红色（#b53f3b）、东侧青色（#156369），与原标准灯具左右配色一致。

### 2. 布料材质与随风轻动（`shaders/cloth_flag.gdshader`）
- **顶点摆动**：
  - 顶部边（UV.y=0）完全固定；下摆权重 `pow(UV.y, 1.22)` 逐渐增大；
  - 4 组低频正弦波叠加：慢摆（~0.9s 级）、中幅波动、沿布面传播的细涟漪、极慢阵风起伏（gust 0.72–1.0），布面振幅叠加约 0.05–0.16m，保持“轻轻随风动”而非剧烈拍打；
  - 每面旗帜用世界位置计算相位（origin.z*0.63 + origin.x*0.37），各旗不同步；
  - 轻微横向飘动（±2cm）与下摆随风抬起；
  - 用有限差分实时计算布料解析法线，受光面/背光面随波浪真实变化。
- **布料质感**：
  - 双面渲染（cull_disabled），背面自动翻转 UV.x，使 W / LAKE 字样从马路两侧看都正读、不镜像；
  - 贴图（`assets/textures/town/lakeside_flag_{red,jade}.png`，512×936，由 `tools/gen_lakeside_flag_art.py` 生成）复刻原旗帜的 W、L A K E、金条排版，并烘焙细腻织物经纬纹、柔和布褶与颜料透布质感；
  - 片元叠加细织纹高光变化、粗糙度 0.86、低镜面反射；
  - `BACKLIGHT` 暖色透光 + 与 Quay 材质同风格的克制天光反弹自发光（`EMISSION = c * vec3(0.080,0.083,0.100)`），让布料在有光照/背光时与周围手绘城镇协调；
  - 每面 `extra_cull_margin=0.6` 避免风摆时被视锥裁掉。

### 3. 贴图生成
- `tools/gen_lakeside_flag_art.py`：按原 `tools/quay/district.py` 中旗帜排版数值（W 高 .61/宽 .69、LAKE 高 .106/宽 .71、金条 k=+0.76/-0.69/-0.81）生成红/青两面布料贴图，字体用 Georgia Bold（W）+ Times New Roman Bold（LAKE）近似原 C059-Bold/URWGothic 衬线。
- 导入：`godot --headless --path . --import`。

## 预览（`docs/previews/environment/lakeside_town/`）
- `flag_textures_preview.png`（红/青布旗贴图）
- `cloth_flag_red_close.png`（西侧红旗近景：布面微弯、下摆轻摆、字样清晰）
- `cloth_flag_red_back.png`（背面视角：字样仍正向可读、透光自然）
- `cloth_flag_jade_close.png`（东侧青旗近景）
- `cloth_flags_street_t0.png` / `cloth_flags_street_t1.png`（相隔约 1 秒：旗面弧度与下摆随微风变化）
- `lakeside_street_with_cloth_flags.png`（主街全景，两侧布旗融入街景）

## 回归测试
TownPhysicsTest 33、BuildGameplayTest 27、AxleTest 24、NZMapTest 42、DeepBuildTest 122、EditorGroundTest 239，全部 PASS。

## 修复：旧刚性旗面残留 / 双面字样镜像
- **旧旗面未剥离的原因**：`tools/quay/mesh.py` 烘焙时已把路灯的 `at(x, .06, z, yaw)` 变换写进 `lamps0/1_detail.res` 网格，旧旗面实际位于网格本地坐标 `x=±4.69..5.67m、y=1.775..3.565m、z=flag_z`，而不是以灯柱为原点的 0.72m 处；初次过滤范围错误导致旧旗面仍在渲染，与布旗重叠。
- 现已修正 `_in_old_flag_panel()`：`|x|∈[4.55,5.72]`、`y∈[1.74,3.569]`、`z` 距五个旗位（-91/-61/-31/-14/14）±0.24m；仅剔除旧旗面/字样/金条三角面，保留 `y≈3.571..3.629` 的顶部金色横杆与路灯主体（灯柱在 |x|≈5.77..6.03 之外）。
- **双面文字修正**：网格绕序使面向 +Z（主街常见视角）的一面是 Godot 的背面（`FRONT_FACING=false`），原先在 `!FRONT_FACING` 时翻转 UV 导致该面文字镜像；已改为 `FRONT_FACING` 面翻转 UV 与法线，现在从街道两侧看 W / LAKE 都正向可读、布料光照也正确。
- 已重新拍摄预览（红/青旗正反面、街景与相邻帧动态对比），确认画面中只剩单层动态布旗。
