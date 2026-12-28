extends Node3D
const G=preload("res://scripts/Geo.gd")
const F=preload("res://scripts/Fixtures.gd")
const SURFACE=1<<12
var feeds=[]
var timer=0.
var reflected:Environment
func _ready():
	for s in [-1,1]:
		var hinge=Vector3(s*1.93,2.04,-2.62)
		F.rod(self,Vector3(s*1.51,1.48,-2.65),hinge-Vector3.UP*.148,.038,"193943")
		F.rod(self,Vector3(s*1.525,1.533,-2.34),hinge-Vector3.UP*.15,.024,"26373e")
		var holder=G.group(self,hinge)
		holder.rotation.y=-s*(.53 if s<0 else .68)
		G.part(holder,Vector3.ZERO,Vector3(.415,.621,.152),"286766","enamel",.072)
		G.part(holder,Vector3(0,0,.073),Vector3(.387,.598,.057),"142733","rubber",.027)
		add_feed(holder,Vector2(.35,.55),.104,Vector3(s*1.935,2.045,-2.48),Vector3(.115*s,-.145,1.),Vector2i(224,352),60.)
	var inside=G.group(self,Vector3(.122,2.464,-2.493))
	inside.rotation.y=-.24
	inside.rotation.x=.147
	G.part(inside,Vector3(0,.195,0),Vector3(.056,.4,.062),"172b36","rubber")
	G.part(inside,Vector3.ZERO,Vector3(.559,.171,.057),"152936","rubber",.026)
	add_feed(inside,Vector2(.517,.141),.031,Vector3(0,2.2,-.4),Vector3(0,-.33,1.),Vector2i(480,132),42.)

func add_feed(parent,dim,z,eye,dir,resolution,fov):
	var view=SubViewport.new()
	view.size=resolution
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	view.gui_disable_input=true
	add_child(view)
	var cam=Camera3D.new()
	cam.cull_mask=1|G.TREE_LAYER|16
	cam.near=.06
	cam.far=172.
	cam.fov=fov
	view.add_child(cam)
	cam.current=true
	var panel=MeshInstance3D.new()
	panel.mesh=QuadMesh.new()
	panel.mesh.size=dim
	parent.add_child(panel)
	panel.position.z=z
	panel.layers=SURFACE
	panel.cast_shadow=0
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://shaders/rearview.gdshader")
	mat.set_shader_parameter("rear",view.get_texture())
	panel.material_override=mat
	feeds.append([view,cam,panel,Transform3D(Basis.looking_at(dir.normalized()),eye)])

func update_feeds(dt,observer,inside):
	timer-=dt
	if timer>0.:return
	timer=.05 if inside else .1
	if feeds.size()>2 and get_parent() and get_parent().get("rig"):
		var rg=get_parent().rig
		if rg and rg.has_method("has_main") and rg.has_main():
			var b=rg.main_box()
			feeds[2][3]=Transform3D(Basis.looking_at(Vector3(0,-.26,1.).normalized()),Vector3(0,b.end.y-.16,b.end.z+.55))
		else:
			feeds[2][3]=Transform3D(Basis.looking_at(Vector3(0,-.26,1.).normalized()),Vector3(0,2.2,-.4))
	for data in feeds:
		var panel=data[2]
		var delta=observer.global_position-panel.global_position
		if (!inside and delta.length_squared()>81.) or delta.dot(panel.global_basis.z)<0 or observer.is_position_behind(panel.global_position):continue
		var screen=observer.unproject_position(panel.global_position)
		if !observer.get_viewport().get_visible_rect().grow(208).has_point(screen):continue
		# Share the sky and palette, without rendering three additional 3D fog grids.
		var source=observer.get_world_3d().environment
		if source:
			if !reflected:
				reflected=source.duplicate()
				reflected.volumetric_fog_enabled=false
				reflected.ssao_enabled=false
				reflected.ssil_enabled=false
				reflected.ssr_enabled=false
				reflected.glow_enabled=false
			reflected.ambient_light_color=source.ambient_light_color
			reflected.ambient_light_energy=source.ambient_light_energy
			reflected.fog_light_color=source.fog_light_color
			reflected.fog_density=source.fog_density+source.volumetric_fog_density*.38
			data[1].environment=reflected
		data[1].global_transform=global_transform*data[3]
		data[0].render_target_update_mode=SubViewport.UPDATE_ONCE
