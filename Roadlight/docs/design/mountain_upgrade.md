# 山峰重构（自然高山岩峰 + 柔和真实材质 + 阶地雪岩条带）

目标：摆脱原先“软馒头山/规则花纹贴图”的感觉，做出参考图那种**自然舒展的岩脊、陡壁、雪原与岩层条带**，同时保持本项目干净的手绘 PBR 风格。

## 1. 山体造型（`docs/design/bake_t3d.py`）
仅改写视觉地形 `data/map/t3d_height.bin`（Terrain3D 4m 精度），源高度 `nz_south_height.bin` 不变，玩法碰撞/道路/城镇/测试不受影响。
- **多尺度连续山脊**：主山脊 + 中尺度支脉 + 斜向支脊（buttress）+ 岩面碎裂细节，形成舒展分叉的山系而不是针状石林。
- **自然沉积阶地**：在高山区域加入带噪声扰动的波浪状岩层阶地（约 38m 一层），平台/缓坎容易积雪，陡坎露出岩石，形成参考图里的雪岩层状条带。
- **远山天际线变化**：南/东/东北三片远景雪山用宽噪声调制山体高低，产生鞍部与不同高度的峰群，减少重复锯齿感。
- **安全遮罩**：道路、三座城镇、POI、湖泊/河岸、低地(<40m)不位移；山脚过渡保留草甸/碎石裙，陡峭山脚统一为干净岩石/碎石，避免草地/河滩被拉成竖向条纹。

## 2. 控制图层（`data/map/t3d_control.bin`）
- 雪线由新高度 + 不规则雪线噪声 + 坡度/阶地共同决定；高海拔与远山拥有更连贯饱满的雪盖，陡壁/山脊露岩，阶地平台形成横向雪带。
- 陡峭山坡强制转为岩石/碎石，只保留缓坡山脚的 tussock 草甸与碎石过渡；修复海岸/河滩 shingle 误染高山的问题（保留 tarn 环碎石）。
- `blend_sharpness` 降到 0.040，让雪/岩交界更柔和自然，避免硬边与碎裂花斑。

## 3. 新绘高山材质（`tools/gen_alpine_layers.py`）
1024² 无缝 RGBA PBR 贴图（albedo + normal）：
- **岩石**：无缝多尺度谱噪声生成的蓝灰板岩，柔和层理、暖色风化面、稀疏弯曲裂隙；**去掉了 Voronoi 单元花纹**，不会出现重复鳞片/砖块感。
- **积雪**：冷白风吹雪面、蓝色雪窝、柔和雪脊法线。
- **碎石**：较细的灰褐 talus 碎石与柔和棱面。

Terrain3D 材质设置（`scripts/MapNZ.gd`）：
- 大幅放大山体平铺尺度（岩石 uv 0.019、积雪 0.024、碎石 0.022），并保留去平铺旋转与中性 macro variation，远景几乎看不到贴图重复；
- 加强岩/碎石法线深度（rock 1.45 / scree 1.40 / snow 1.05）与 AO，让岩壁有更真实的起伏质感，同时保持干净舒适的色彩对比。

## 预览
`docs/previews/environment/mountains/`：
- `lakeside_peak_morning.png`、`lakeside_peak_golden.png`
- `peak_snow_close.png`、`peak_range_snow.png`、`peak_snow_golden.png`
- `tussock_east_range.png`
- `southfield_south_range.png`、`southfield_south_golden.png`

## 回归测试
TownPhysicsTest 4、BuildGameplayTest 27、AxleTest 24、NZMapTest 42、DeepBuildTest 122、EditorGroundTest 239，全部 PASS。

## 后续更新：茶色草地与山脚过渡
草地/草甸已整体改为茶褐/麦金色系，平地到山地改为茶色草地→茶金草丘→碎石裙→岩石/积雪的多层平滑过渡，详见 `docs/design/tea_grass_transition.md`。

## 后续更新：山间雾气
各山脉山谷、山坡与岩壁周围已改为真正的 FogVolume 体积雾（全局贴坡雾 + 局部高密度雾团），随昼夜与天气变化，详见 `docs/design/grass_flicker_and_mountain_mist.md`。
