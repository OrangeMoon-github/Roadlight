# 车辆家具床铺柔软化 + 睡觉快速跳过时间

## 一、床模型与材质改造

### 结构（`scripts/BedSoftArt.gd` + `FurnitureArt._setup`）
保留原 `assets/models/furniture/bed.glb` 的床架 `Frame`、床头板 `Headboard`、镀铬饰条、抽屉与拉手、床脚；在 `FurnitureArt._setup(id="bed")` 时调用 `BedSoftArt.decorate(inst)`：
- 隐藏原本块状硬朗的 `Mattress / MattressPiping / Pillow / PillowPiping / BedspreadTop / BedspreadSide_L/R / BedspreadFoot / BedspreadFold / ThrowLower / ThrowUpper`；
- 新增蓬松超椭球布料网格（`SoftMattress / SoftPillow / SoftDuvet / SoftThrowLower / SoftThrowUpper`），带平滑法线与轻微褶皱顶点位移：
  - **SoftMattress**：圆润洗水棉床垫/床单垫（0.86×0.224×1.91m 包围，圆角）；
  - **SoftPillow**：蓬松燕麦亚麻枕头（0.65×0.15×0.40m，微倾摆放，柔软鼓面）；
  - **SoftDuvet**：厚实青绿绗缝被（0.95×0.18×1.62m，圆润垂覆床垫、带柔和褶皱）；
  - **SoftThrowLower / Upper**：床尾双层折叠樱桃红针织毯（两块叠放的柔软折叠织物）。
- 修正了 Godot 顺时针正面绕序，保证布料网格闭合无破洞。

### 织物贴图（`tools/gen_bed_fabrics.py` → `assets/textures/furniture/`）
程序化生成 512×512 可平铺的 Albedo + Normal（每套 2 张，共 8 张，无外部版权资源）：
1. `bed_sheet_*`：象牙白洗水棉，细密平纹 + 轻微褶皱与纱线色差；
2. `bed_pillow_*`：燕麦色亚麻，竹篮编织 + 粗节纱线（slub）+ 柔和针织压痕；
3. `bed_quilt_*`：青绿绗缝被（匹配原床罩色 #1b9a94 附近），菱形绗缝鼓包 + 缝沟阴影 + 缝线细点；
4. `bed_throw_*`：樱桃红粗针织毯，竖向罗纹 + 针织纹路 + 羊毛绒面颗粒。
- 预览：`docs/previews/environment/furniture/bed_fabrics_preview.png`（上排 Albedo、下排 Normal，各自 2×2 平铺）。

### 柔软布料着色器（`shaders/soft_fabric.gdshader`）
- 三平面（Triplanar）采样 Albedo/Normal，避免超椭球 UV 极点放射状畸变；按物体坐标每米重复数（`tex_scale`）映射；
- 三平面法线扰动（`NORMAL` 在物体空间叠加后转视图空间）；
- 布料高粗糙度（0.92–0.95）、低 Specular（0.20）、Fuzz RIM（0.20–0.34）毛绒边缘、轻微 Backlight 漫透散射、贴图亮度 AO；
- 通过 `BedSoftArt` 缓存 4 套材质，每类布料独立 `tex_scale / normal_depth / fuzz`。

### 预览
- `docs/previews/environment/furniture/`
  - `bed_soft_34.png`：新床 3/4 视角（床垫、枕头、绗缝被、针织毯）
  - `bed_soft_pillow.png`：枕头亚麻材质近景
  - `bed_soft_foot.png`：床尾针织毯与被子
  - `bed_in_rv_day.png` / `bed_in_rv_side.png`：房车内实际光照效果
  - `bed_fabrics_preview.png`：4 套织物贴图预览

## 二、睡觉与自选睡醒时间

### 操作流程
- 床同时具有「睡觉」和「储物」两个功能：**按 `E` 进入睡觉并打开「选择睡醒时间」面板**，**按鼠标左键打开床下储物抽屉**；
- 面板显示：
  - 当前时间与时段（如 `现在 09:00 白昼`）；
  - 目标睡醒时间大标题（如 `次日 06:30 清晨` 或 `12:00 白昼`）；
  - 睡眠时长（如 `睡眠时长 21 小时 30 分 · 醒来后自动起床`）；
- 可自由选择任意睡醒时间（15 分钟步进）：
  - 按钮：`-1时` / `-15分` / `+15分` / `+1时`；
  - 快捷预设按钮：`06:30 清晨`、`08:00 白昼`、`12:00 正午`、`18:00 黄昏`；
  - 键盘：`A/D` 或 `←/→` 调整 15 分钟，`W/S` 或 `↑/↓` 调整 1 小时；
  - 确认：按 `E` / `Enter` / `Space` 或点击「开始睡觉」；
  - 取消：按 `Q` / `Esc` 或点击「起身」（直接下床，回到上床前位置）；
- 若选择的时间距当前不足 15 分钟，自动按次日该时间计算；
- 确认后约 **1.8 秒** 平滑快进到所选时间并自动起床；HUD 遮罩显示「睡眠中…」与跳动时钟，期间隐藏准星/提示条并屏蔽鼠标视角输入；按 `Esc` 不打开暂停菜单而是取消睡眠回到正常状态（睡眠快进过程中暂停仍可冻结时间）。

### 实现（`Main.gd` + `Hud.gd` + `FurnitureSystem.gd`）
- `Main` 新增状态：`sleep_skip_active / sleep_skip_t / sleep_skip_duration(1.8) / sleep_skip_start_hour / sleep_skip_delta / sleep_skip_target_hour / sleep_skip_prev_cycle / sleep_skip_player`，以及时间选择状态 `sleep_picker_open / sleep_pick_player / sleep_choice_hour(默认6.5) / sleep_pick_delta`；
- `_open_sleep_picker(p)`：显示面板、把鼠标设为可见、隐藏游戏准星/提示；在 `Main._process` 检测到任一入睡状态（且非快进/暂停/编辑器）也会自动打开，兼容联机同步；
- `_sleep_adjust` / `_sleep_set` / `_refresh_sleep_picker`：15 分钟步进调整并刷新目标时间/次日提示/时长；
- `_confirm_sleep_choice` → `_start_sleep_skip(p, target_hour)`：按所选目标计算顺延小时数（`delta = fposmod(target-cur,24)`，不足 0.25h 则 +24h），临时关闭 `MapNZ.day_cycle_enabled`；
- `_tick_sleep_skip`：缓动推进 `day_hour` 并逐帧调用 `MapNZ._light`，让天空/太阳/雾/夜景同步变化；遮罩显示实时跳动的时钟；
- 快进结束：设置到所选目标小时、恢复原昼夜循环开关、隐藏遮罩、推进等效生存时间（`delta_hours * day_length / 24` 等价的真实秒，分 36 段调用 `p.life.tick(..., sleeping=true)`：食物消耗/易腐品衰减/睡眠回血 +2/s 封顶）、自动起床（`sleeping=false`、`offset=bed_return`、`update_pose`、镜头 snap_next），并提示「一觉睡到 HH:MM · 时间快速跳过」；
- `Main._unhandled_input` 在面板打开时接管按键（A/D/←→ ±15分、W/S/↑↓ ±1时、E/Enter/Space 确认、Q/Esc 起身），屏蔽其他交互和鼠标视角；
- `finish / play` 会取消睡眠/面板状态并恢复昼夜循环与鼠标捕获，避免残留；
- `Installables.gd` 床描述更新为：「睡一觉快速跳到清晨并恢复体力，床下抽屉可以储物。」

### 交互修复（2026-12-28）
- 原因：`FurnitureSystem.action` 先检查 `d.has("locker")`，床同时配置了 `locker:"bed"` 与 `interact:"sleep"`，导致 E 被储物柜逻辑截走。
- 修复：`FurnitureSystem.interaction / action` 优先处理 `interact=="sleep"`：`use`(E) → 躺下并选择睡醒时间，`grab`(左键) → `open_storage` 床下抽屉；HUD 底部提示与检视卡新增「左键 床下储物抽屉」。旧版 `Cabin.gd` 同步修正优先级。

### 验证（无头探针 + 实拍）
- 09:00 对准床按 E：`sleeping=true`、`tablet.opened=false`、面板打开、准星隐藏、默认目标 `次日 06:30 清晨`（21 小时 30 分）；
- 按 W → `次日 07:30 白昼`（22 小时 30 分）；按 D → `次日 07:45 白昼`（22 小时 45 分）；
- 点击/触发 `12:00 正午` 预设 → `12:00 白昼`（睡眠时长 3 小时）；按 E 确认 → 快进结束于 12:00 并自动起床；
- 按 `Q` 取消 → 面板关闭、`sleeping=false`、自动回到上床前位置；
- 12:45 自定义时间/时长显示正确；左键仍可打开床下储物抽屉 `locker=1`。

### 预览
- `docs/previews/environment/furniture/sleep_time_picker.png`：选择睡醒时间面板（默认 06:30）
- `sleep_time_picker_custom.png`：自定义 12:45 预览
- `sleep_overlay.png`：睡眠快进中遮罩与时间显示
- `sleep_morning.png`：睡醒自动起床后的游戏画面

## 回归测试
全部测试通过：TownPhysicsTest 34、BuildGameplayTest 27、AxleTest 24、NZMapTest 57、DeepBuildTest 122、EditorGroundTest 239（全部 exit 0，无失败）。
