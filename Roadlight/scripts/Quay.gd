extends RefCounted
## Local batches share a single coordinate frame for the visual model,
## fixtures and compound collision. No interior teleport or scene swap.
const ROOT="res://assets/quay/"
const PAINT=preload("res://shaders/quay.gdshader")
const GLASS=preload("res://shaders/quay_glass.gdshader")

static func vec(a,i):
	return Vector3(a[i],a[i+1],a[i+2])

static func build(parent:Node3D):
	var catalog=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"district.json"))
	var finish=ShaderMaterial.new()
	finish.shader=PAINT
	var panes=ShaderMaterial.new()
	panes.shader=GLASS
	var district=Node3D.new()
	district.name="SouthernQuay"
	parent.add_child(district)
	for id in catalog:
		var spec=catalog[id]
		var local=Node3D.new()
		local.name=id
		local.position=vec(spec.at,0)
		local.rotation.y=spec.yaw
		district.add_child(local)
		for part in spec.batches:
			var mesh=MeshInstance3D.new()
			mesh.name=part
			mesh.mesh=load(ROOT+id+"_"+part+".res")
			mesh.material_override=panes if part=="glass" else finish
			if part=="glass":mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mesh.visibility_range_end=96. if part=="room" else 155. if part in ["glass","detail"] else 650.
			mesh.visibility_range_end_margin=6.
			local.add_child(mesh)
		var groups={}
		for b in spec.boxes:
			var layer=1 if b[15] else 32
			if !groups.has(layer):
				var body=StaticBody3D.new()
				body.collision_layer=layer
				body.collision_mask=0
				local.add_child(body)
				groups[layer]=body
			var cs=CollisionShape3D.new()
			var shape=BoxShape3D.new()
			shape.size=vec(b,12)
			cs.shape=shape
			cs.transform=Transform3D(Basis(vec(b,3),vec(b,6),vec(b,9)).orthonormalized(),vec(b,0))
			groups[layer].add_child(cs)
		for a in spec.lights:
			var light=OmniLight3D.new()
			light.position=vec(a,0)
			light.omni_range=a[3]
			light.light_energy=a[4]
			light.light_color=Color(a[5])
			light.light_volumetric_fog_energy=.08
			light.distance_fade_enabled=true
			light.distance_fade_begin=34
			light.distance_fade_length=14
			local.add_child(light)
	return district
