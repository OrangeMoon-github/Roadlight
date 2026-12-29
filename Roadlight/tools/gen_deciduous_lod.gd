extends Node
## Bake the two distant tree atlases. Pass -- fir to update just conifers.
const V=preload("res://scripts/VegetationArt.gd")
var cell=Vector2i(512,768)
var fir=false
const FRAME_H=9.6
const FRAME_CY=4.0

func _leaf_mat()->StandardMaterial3D:
	var m=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture=load(V.FIR_TEX if fir else V.DECI_LEAF_TEX)
	m.vertex_color_use_as_albedo=true
	m.albedo_color=Color(0.86,0.95,0.93) if fir else Color(0.89,0.94,0.86)
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold=0.28
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

func _bark_mat(species:String)->StandardMaterial3D:
	var m=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture=load(V.BASE+"textures/dead_tree_trunk_02_diff_1k.jpg") if fir else load(str(V.DECI_BARK.get(species,"res://assets/textures/vegetation/bark_linden.png")))
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

func _render_variant(v:int, leaf_m:StandardMaterial3D)->Image:
	var vp=SubViewport.new()
	vp.size=cell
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
	var entry=V._get_fir(v) if fir else V._get_deciduous(v,false)
	var mi=MeshInstance3D.new()
	mi.mesh=entry.mesh
	vp.add_child(mi)
	var sp="" if fir else str(V._deci_config(v).species)
	mi.set_surface_override_material(0,_bark_mat(sp))
	mi.set_surface_override_material(1,leaf_m)
	for i in 4:await get_tree().process_frame
	var img=vp.get_texture().get_image()
	remove_child(vp)
	vp.queue_free()
	return img

func _ready():
	for i in 3:await get_tree().process_frame
	if not "fir" in OS.get_cmdline_user_args():
		await _bake(4,V.DECI_LOD_TEX,"deciduous")
	fir=true
	cell=Vector2i(256,384)
	await _bake(3,V.FIR_LOD_TEX,"conifer")
	get_tree().quit()

func _bake(cols:int,path:String,label:String):
	var leaf_m=_leaf_mat()
	var atlas=Image.create(cell.x*cols,cell.y*2,false,Image.FORMAT_RGBA8)
	for v in range(2*cols):
		var img=await _render_variant(v,leaf_m)
		if img.get_format()!=Image.FORMAT_RGBA8:img.convert(Image.FORMAT_RGBA8)
		atlas.blit_rect(img,Rect2i(Vector2i.ZERO,cell),Vector2i((v%cols)*cell.x,(v/cols)*cell.y))
		print("LOD_CELL ",v," frame ",img.get_used_rect())
	if atlas.save_png(path)!=OK:
		push_error("Cannot write "+path)
		get_tree().quit(1)
		return
	var folder="res://docs/previews/environment/vegetation/"
	if DirAccess.dir_exists_absolute(folder):
		var pv=Image.create(atlas.get_width(),atlas.get_height(),false,Image.FORMAT_RGBA8)
		pv.fill(Color("c9c2b4"))
		pv.blend_rect(atlas,Rect2i(Vector2i.ZERO,atlas.get_size()),Vector2i.ZERO)
		pv.convert(Image.FORMAT_RGB8)
		pv.save_png(folder+label+"_tree_lod_atlas_preview.png")
	print("LOD_ATLAS_SAVED ",atlas.get_size())
