# Lakeside · South Quay

The town loads prebuilt Godot 4.4 ArrayMesh resources from `assets/quay`.
The first settlement keeps its existing id, map coordinates, spawn, service
zone and the Chinese map name 湖湾镇. The other towns still use TownArch.

## Editing the district

* Work in metres, Y up. Shop origins sit on the front threshold, with
  the street towards +Z. A positive quarter turn faces east.
* Edit `district.py` for geometry, shop layouts, light positions and collision.
  `mesh.py` writes flat shaded triangles, material numbers in UV.x and a
  brightness factor in UV.y. Keep material numbers in sync with the shader.
* Rebuild from the project directory with Python 3.11+, NumPy, Matplotlib,
  Shapely 2.1 and URW Base 35 OTF fonts. Set QUAY_FONTS to their directory
  if they are outside /usr/share/fonts/opentype/urw-base35.

```sh
export QUAY_OUT="$(mktemp -d)"
python3 tools/quay/district.py
godot --headless --script res://tools/quay/bake.gd
godot --headless --fixed-fps 60 res://tests/TownPhysicsTest.tscn -- solo
godot --headless --fixed-fps 60 res://tests/NZMapTest.tscn -- solo
```

Commit the regenerated `.res` files and `district.json` together. JSON holds
the transforms, compound boxes and lamps. Walkable floors use layer 1.
Layer 32 blocks the RV. Preserve the separate inn and tavern GLB roots
for their stair ramps, furniture placement and drink tray anchors.
