extends Node
## Editor/CLI helper: renders the current 3D deciduous tree variants (no planter, flat unlit
## materials) into a 4x2 orthographic billboard atlas used by the far-distance tree LOD.
const V=preload("res://scripts/VegetationArt.gd")
const CELL=Vector2i(512,768)
const FRAME_H=8.2
const FRAME_CY=3.85

func _leaf_mat()->StandardMaterial3D:
	var m=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture=load(V.DECI_LEAF_TEX)
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold=0.28
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

func _bark_mat(species:String)->StandardMaterial3D:
	var m=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture=load(str(V.DECI_BARK.get(species,"res://assets/textures/vegetation/bark_linden.png")))
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

func _render_variant(v:int, leaf_m:StandardMaterial3D)->Image:
	var vp=SubViewport.new()
	vp.size=CELL
	vp.transparent_bg=true
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	vp.msaa_3d=Viewport.MSAA_4X
	vp.own_world_3d=true
	add_child(vp)
	var cam=Camera3D.new()
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=FRAME_H
	cam.near=0.1
	cam.far=100.0
	cam.position=Vector3(0.0,FRAME_CY,20.0)
	vp.add_child(cam)
	cam.look_at(Vector3(0.0,FRAME_CY,0.0),Vector3.UP)
	cam.current=true
	var entry=V._get_deciduous(v,false)
	var mi=MeshInstance3D.new()
	mi.mesh=entry.mesh
	vp.add_child(mi)
	var sp=str(V._deci_config(v).species)
	mi.set_surface_override_material(0,_bark_mat(sp))
	mi.set_surface_override_material(1,leaf_m)
	for i in 4:await get_tree().process_frame
	var img=vp.get_texture().get_image()
	remove_child(vp)
	vp.queue_free()
	return img

func _ready():
	for i in 3:await get_tree().process_frame
	var leaf_m=_leaf_mat()
	var atlas=Image.create(CELL.x*4,CELL.y*2,false,Image.FORMAT_RGBA8)
	atlas.fill(Color(0,0,0,0))
	for v in range(8):
		var img=await _render_variant(v,leaf_m)
		if img.get_format()!=Image.FORMAT_RGBA8:img.convert(Image.FORMAT_RGBA8)
		atlas.blit_rect(img,Rect2i(0,0,CELL.x,CELL.y),Vector2i((v%4)*CELL.x,(v/4)*CELL.y))
		print("LOD_CELL ",v," corner_alpha=",img.get_pixel(0,0).a," center_alpha=",img.get_pixel(CELL.x/2,CELL.y/2).a)
	atlas.save_png("res://assets/textures/vegetation/deciduous_lod_atlas.png")
	var pv=Image.create(atlas.get_width(),atlas.get_height(),false,Image.FORMAT_RGBA8)
	pv.fill(Color("c9c2b4"))
	pv.blend_rect(atlas,Rect2i(0,0,atlas.get_width(),atlas.get_height()),Vector2i.ZERO)
	pv.convert(Image.FORMAT_RGB8)
	pv.save_png("res://docs/previews/environment/vegetation/deciduous_tree_lod_atlas_preview.png")
	print("LOD_ATLAS_SAVED ",atlas.get_width(),"x",atlas.get_height())
	get_tree().quit()
