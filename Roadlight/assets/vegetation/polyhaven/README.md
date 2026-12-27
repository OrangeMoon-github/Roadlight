# Poly Haven cold-climate vegetation (CC0)

Source: https://polyhaven.com (CC0 1.0 Universal, see LICENSE.txt)
Original models:
- `fir_sapling_medium`, `fir_sapling` (firs)
- `pine_sapling_small` (pines)
- `dead_tree_trunk_02` (fallen log)
- `dry_branches_medium_01` (dead branches)

Pipeline:
- Conifers: raw Poly Haven meshes are 0.4–1.5M tris each, so full-resolution source models with original PBR textures were rendered offline in Godot SubViewports (front orthographic, transparent RGBA) into 768×1024 / 512×768 sprites in `sprites/`. In-game they are Y-billboards with `shaders/poly_tree_card.gdshader` (cold desaturated conifer grade, winter wind sway, soft wrap/backlit lighting) — full realistic Poly Haven foliage at ~69k instances for 2 draw-call-equivalent MultiMesh nodes per species variant.
- Deadwood: Blender-decimated into 2 LODs (`meshes/dead_log_lod0/1.glb`, `dry_branch_{a,b,c}_lod0/1.glb`) with original PBR textures in `textures/`.
