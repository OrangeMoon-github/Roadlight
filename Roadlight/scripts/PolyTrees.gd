extends RefCounted
## Poly Haven cold-climate tree sprites + deadwood helpers.
## Sprites rendered offline from full-resolution Poly Haven CC0 models (fir_sapling_medium,
## fir_sapling, pine_sapling_small) with their original PBR textures; deadwood uses the
## Blender-decimated Poly Haven meshes (dead_tree_trunk_02, dry_branches_medium_01).
const BASE := "res://assets/vegetation/polyhaven/"
const SPRITES := {
	"fir_tall_a": {"tex": "sprites/fir_tall_a.png", "height": 8.83, "aspect": 0.75},
	"fir_tall_b": {"tex": "sprites/fir_tall_b.png", "height": 7.80, "aspect": 0.75},
	"fir_tall_c": {"tex": "sprites/fir_tall_c.png", "height": 5.91, "aspect": 0.75},
	"fir_small_a": {"tex": "sprites/fir_small_a.png", "height": 1.30, "aspect": 0.6667},
	"fir_small_b": {"tex": "sprites/fir_small_b.png", "height": 0.95, "aspect": 0.6667},
	"fir_small_c": {"tex": "sprites/fir_small_c.png", "height": 0.74, "aspect": 0.6667},
	"pine_small_a": {"tex": "sprites/pine_small_a.png", "height": 1.05, "aspect": 0.6667},
	"pine_small_b": {"tex": "sprites/pine_small_b.png", "height": 1.30, "aspect": 0.6667},
	"pine_small_c": {"tex": "sprites/pine_small_c.png", "height": 0.96, "aspect": 0.6667},
}
static var _mats := {}
static var _quad: ArrayMesh

static func quad() -> ArrayMesh:
	if _quad != null:
		return _quad
	# bottom-origin unit quad; billboard shader expands instance scale and faces Y-camera
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for v in [[-0.5, 0.0, 0, 0], [0.5, 0.0, 1, 0], [0.5, 1.0, 1, 1], [-0.5, 0.0, 0, 0], [0.5, 1.0, 1, 1], [-0.5, 1.0, 0, 1]]:
		st.set_uv(Vector2(v[2], v[3]))
		st.add_vertex(Vector3(v[0], v[1], 0.0))
	_quad = st.commit()
	return _quad

static func material(key: String) -> ShaderMaterial:
	if _mats.has(key):
		return _mats[key]
	var info: Dictionary = SPRITES.get(key, {})
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/poly_tree_card.gdshader")
	if info.has("tex"):
		m.set_shader_parameter("tree_tex", load(BASE + String(info["tex"])))
	_mats[key] = m
	return m

static func height(key: String) -> float:
	return float(SPRITES.get(key, {}).get("height", 6.0))

static func aspect(key: String) -> float:
	return float(SPRITES.get(key, {}).get("aspect", 0.7))

static func cold_bark_material(diff: String, nor: String, tint: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(BASE + "textures/" + diff)
	m.albedo_color = tint
	m.roughness = 0.93
	m.metallic = 0.0
	m.normal_enabled = true
	m.normal_texture = load(BASE + "textures/" + nor)
	m.normal_scale = 0.75
	return m

static func billboard_node(key: String, pos: Vector3, target_height: float, tint: Color = Color(0.94, 0.99, 0.98)) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = quad()
	mi.material_override = material(key)
	mi.cast_shadow = 1
	mi.layers = 1
	var w := target_height * aspect(key)
	mi.transform = Transform3D(Basis.from_scale(Vector3(w, target_height, 1.0)), pos)
	# reuse instance color via vertex color? MeshInstance3D has no instance color; modulate via material is shared,
	# so tint is stored in geometry instance instance shader parameter if needed; keep default shared material.
	return mi
