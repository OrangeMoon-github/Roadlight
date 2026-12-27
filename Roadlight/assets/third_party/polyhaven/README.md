# Poly Haven CC0 Starter Kit

Source: https://polyhaven.com/textures
License: **CC0 1.0 Universal (Public Domain)** — free for commercial use, modification and redistribution, no attribution required.
Downloaded: 2026-12-26, 1K JPG maps (`diff`, `nor_gl`, `rough`, `ao`, `disp`).

Manifest with exact asset IDs, authors, categories and source URLs: `manifest.json`.

## Included assets (planned use)

| Asset ID | Planned use |
|---|---|
| `patio_tiles` | 广场 / 咖啡露台赤陶方砖 |
| `precast_stone_paving` | 人行道 / 广场石板铺装 |
| `sandy_gravel` | 砂石路 / 路肩 / 房车营地 |
| `gravel_floor_02` | 细砾石地面 / 营地 / 停车场 |
| `dirt` | 菜园 / 营地泥土小径 |
| `coast_sand_02` | 湖岸沙地 / 沙滩 |
| `white_plaster_02` | 镇屋灰泥墙面 |
| `roof_tiles` | 村镇屋顶瓦片 |
| `brown_planks_09` | 木栈道 / 地板 / 家具木板 |

## 使用约定

- 这些是 **写实 PBR 基底**，不要直接把写实 diffuse 原样贴进简约手绘风场景；
- 推荐流程：保留/简化其 `nor_gl`、`rough`、`ao`、`disp`，把 `diff` 通过我们的手绘管线重绘成干净色块 + 细颗粒色板；
- 贴图保持在 `assets/third_party/polyhaven/` 下，商业发行无需署名（CC0），但建议在 Credits 里注明 Poly Haven。
