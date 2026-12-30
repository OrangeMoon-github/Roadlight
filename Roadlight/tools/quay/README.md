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

## Riva waterfront

Build this layer from the project root after the Lido assets are in place.
It reads the existing Lido manifest for prototype positions. Use the same
Python environment and fonts as Lido. Only the baked assets are needed at
runtime.

```sh
export QUAY_OUT="$(mktemp -d)"
python3 tools/quay/riva.py
godot --headless --script res://tools/quay/bake.gd -- riva
godot --headless --fixed-fps 60 res://tests/LidoTest.tscn -- solo
godot --headless --fixed-fps 60 res://tests/TownPhysicsTest.tscn -- solo
godot --headless --fixed-fps 60 res://tests/NZMapTest.tscn -- solo
```

* Merge Riva into the catalog before resolving prototypes. Windows use
  room UVs, independent of the finish IDs on the metal, enamel and canvas.
* curves.py sweeps cross sections along splines. The smooth bake averages
  corner normals by angle across UV seams, with a 44 degree crease limit.
  Keep architectural reveals and folded edges sharp.
* Walk south from the ferry shelter along x = -400, turn west at z = -36,
  then descend to the berths at x = -436.68. The vessels are scenery.
  Their collision proxies are stable while the visible hulls heave and roll.
  Tie records store the fixed and moving endpoints in vessel-local metres.
  Each line mesh must have the same index as its tie record.

## Borgo — lighthouse and two bays

The built scene still uses the Quay, Lido and Riva mesh libraries. The
Borgo plan removes the obsolete boulevard and its stops, moves the original
nodes in place and registers the new street meshes. Shop keys, interior
fixtures and materials are shared. Position any future interaction using
the local transform of the shop. The inn stairs follow the inn itself.

From the project root, with the older manifests in place and Shapely 2.1,
NumPy, matplotlib and the URW Base35 fonts available, run

```sh
export QUAY_OUT="$(mktemp -d)"
python3 tools/quay/borgo.py
godot --headless --script res://tools/quay/bake.gd -- borgo
godot --headless --fixed-fps 60 res://tests/LidoTest.tscn -- solo
godot --headless --fixed-fps 60 res://tests/TownPhysicsTest.tscn -- solo
godot --headless --fixed-fps 60 res://tests/NZMapTest.tscn -- solo
```

* The beacon is at (-399.84, -70) in XZ. North Quay has the inn and produce
  market. The boat shop and café flank the marina. The cinema, record shop
  and bookshop face the crescent to the south. The highway entrance keeps
  the garage, clinic, tavern, post office and supplies.
* In the Python plan, `line` accepts westing and Z. Serialized coordinates
  are always world XZ. Road shoulders and intersections use unions before
  meshing. The walk mesh is also the collision surface. The five stair
  flights use the continuous grade beneath the treads for capsule movement.
* The 512 by 432 byte exclusion raster starts at (-512, -272), one metre
  per cell. Apply the sparse Borgo height edits after Lido. The original
  height file remains unchanged. Export both manifests, the raster, the
  grade file and the referenced mesh batches.
* Timber finish 5 follows local X and finish 17 follows local Z on deck
  tops. The separate instanced jetty samples the untransformed unit board.

### Corte street and frontage pass

Use the Borgo bake above. Keep its temporary mesh buffers until the clearance
check has finished. The bake now fails if an oriented solid crosses the road
polygon, if a curb face or paving sample is inside the asphalt, or if a stoop
loses its paved connection. LidoTest also sweeps both shoulders using the
half-widths in plan.json. The meshes, plan, district and paved mask ship together.

* Extend each open road through its adjoining street or turning court before
  buffering the curb. Generate outer walls from the public outline and then
  cut into render tiles. A tile edge must never get an end cap.
* Store the real door offset and stoop depth on each Entry. Adjust the whole
  elevation with its trim. Keep the foot of the flight and the service door
  clear when dressing a parcel. Shared templates live in courts.py.
* The angular beds are derived from interior pavement rings. Low bedding
  uses local MultiMesh batches. Finish 19 is herringbone stone, 20 is soil.
* The west trail is tested across both edges of its strip. Older street
  links are still authored in district.py in the service neighbourhood.

### Giardino / Solaria

The Borgo pass also bakes overrides for Pontile, LakesideInn, Solarium and
Ephemeris. Ship them in assets/borgo so their previous mesh batches do not
draw a second time. The rose is a partition of the 32 m square apron. Every
inlay is cut out of the remaining field before triangulation. Keep all pieces
at local Y = 0. The beacon courses (finish 21) use the tower axis in Pontile
coordinates. The fountain pool and jet batches share map_water.gdshader with Waka.
UV.x carries the tier. Match the fall endpoints to the radii in fountain_field.

In giardino.py the same polygon defines the park boundary and gate piers.
Keep greenways in the pavement mask. The garden path mesh carries its own
collision and excludes the existing footpaths. Test the four entrances and
the passage to the instrument with TownPhysicsTest after moving any gates.

Garden fences follow inset parcel edges. Keep corners and end posts paired,
and reserve the gates, stoops and existing walls when adding new runs.
Run trim_borders after the park paths are available. It checks the planted
radius against the combined road and walk footprint. Zero-sized records
preserve the deterministic planting sequence and are skipped at runtime.

### Loggia / street facades

The Borgo bake uses facades.py for canted bays, curved balcony guards,
attic lights and clerestory returns. Keep projections in local +Z and use
an individual parallax quad for each angled pane. Mesh colour alpha in
the parallax batch selects the room type (0.25 for workshops, 1 for homes).
The hotel and its staircase are built by lido.hotel() as a Borgo override.
Run LidoTest and TownPhysicsTest after rebaking to check the shopfronts,
hotel stairs, gallery rail, awnings and road clearance.
