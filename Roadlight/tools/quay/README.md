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
Layer 32 blocks the RV. The tavern retains its GLB and tray anchors.

## Via Waka and the Meridian

The old town and the new blocks have independent manifests. Build the
promenade separately from the same project root. Both districts use the
same glass, filament, clock and finish shaders.

```sh
export QUAY_OUT="$(mktemp -d)"
python3 tools/quay/lido.py
godot --headless --script res://tools/quay/bake.gd -- lido
godot --headless --fixed-fps 60 res://tests/LidoTest.tscn -- solo
godot --headless --fixed-fps 60 res://tests/TownPhysicsTest.tscn -- solo
godot --headless --fixed-fps 60 res://tests/NZMapTest.tscn -- solo
```

* The inn is now a two-level walkable mesh at (17, 0, -78.7).
  Its upper residential floors use window parallax. Keep its ramp in
  TownBuilder and the stair opening in lido.py aligned. Clock hands
  use finish IDs 13 and 14 and the tower pivot in quay.gdshader.
* Turn west at z = -66 and follow Via Waka through the hill district.
  The centre of the turning court is (-381, -6.413, -80).
  The gangway joins the angled jetty to the shelter at the west curb.
* The 38 closed buildings share 16 mesh sets and local collision shapes.
  Each parallax pane is one quad with its bottom left corner first.
  The UVs on these meshes are normalized room coordinates.
* grade.json contains sparse absolute samples for nz_south_height.bin.
  The base map remains intact. Rebuild the patch if the map grid changes.
  The terrain import in MapNZ follows the same road centre and falloff.
  paved.bin is a 480 by 192 byte mask at one metre per pixel starting
  at (-440, -160). Export both files with the manifest.
* The road surface is the layer 1 collision mesh. LidoTest checks that
  the surface is continuous and a vehicle-sized box clears the route.
  TownPhysicsTest walks a capsule in both directions at the landing.
