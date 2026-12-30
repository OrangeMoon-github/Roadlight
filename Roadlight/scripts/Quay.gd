extends RefCounted
## Local batches share a single coordinate frame for the visual model,
## fixtures and compound collision. No interior teleport or scene swap.
const ROOT="res://assets/quay/"
const LIDO="res://assets/lido/"
const RIVA="res://assets/riva/"
const BORGO="res://assets/borgo/"
const ROOMS=preload("res://shaders/lido_window.gdshader")
const VEG=preload("res://scripts/VegetationArt.gd")
const PAINT=preload("res://shaders/quay.gdshader")
const GLASS=preload("res://shaders/quay_glass.gdshader")
const CLOTH=preload("res://shaders/cloth_flag.gdshader")
const CONTACT=preload("res://shaders/contact_shadow.gdshader")
const CONTACT_BUILDINGS=["coffee","clinic","cinema","record","market","book","post","boat","supply","motor"]
const LAMP_GLASS=preload("res://shaders/lamp_glass.gdshader")
const LAMP_WICK=preload("res://shaders/lamp_wick.gdshader")
const LAMP_POSTS=[-91.0,-72.0,-61.0,-48.0,-31.0,-14.0,3.0,14.0,30.0,46.0]
const LAMP_LIGHT_POSTS=[-91.0,-61.0,-31.0,-14.0,14.0]
const FLAG_RED="res://assets/textures/town/lakeside_flag_red.png"
const FLAG_JADE="res://assets/textures/town/lakeside_flag_jade.png"
const FLAG_ZS=[-91.0,-61.0,-31.0,-14.0,14.0]

static func vec(a,i):
	return Vector3(a[i],a[i+1],a[i+2])

static func _wick_centers(mesh:Mesh)->Array:
	# Cluster wick-bulb vertices into individual lantern fixture centres. Some town/district
	# catalogue entries include the lampglass/wick meshes but forgot their `lights` arrays,
	# leaving visible lanterns glowing with no actual OmniLight; this recovers their positions.
	var out:Array=[]
	if mesh==null:return out
	var arrays=mesh.surface_get_arrays(0)
	if arrays.size()<=Mesh.ARRAY_VERTEX:return out
	var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var sums:Array=[]
	var counts:Array=[]
	var rad2:=0.85*0.85
	for v in verts:
		var found:=-1
		for i in sums.size():
			var c:Vector3=sums[i]/float(counts[i])
			if c.distance_squared_to(v)<rad2:
				found=i;break
		if found<0:
			sums.append(v);counts.append(1)
		else:
			sums[found]+=v;counts[found]+=1
	for i in sums.size():
		if int(counts[i])>=2:
			out.append((sums[i]/float(counts[i])) as Vector3)
	return out

static func build(parent:Node3D):
	var catalog=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"district.json"))
	var finish=ShaderMaterial.new()
	finish.shader=PAINT
	var panes=ShaderMaterial.new()
	panes.shader=GLASS
	var district=Node3D.new()
	district.name="SouthernQuay"
	var fountain_water:Array[ShaderMaterial]=[]
	district.set_meta("fountain_water",fountain_water)
	parent.add_child(district)
	_build_lamp_fixtures(district)
	var rooms=ShaderMaterial.new()
	rooms.shader=ROOMS
	district.set_meta("rooms",rooms)
	district.set_meta("quay_finish",finish)
	district.set_meta("quay_panes",panes)
	var lido=JSON.parse_string(FileAccess.get_file_as_string(LIDO+"district.json"))
	catalog.erase("lodge")
	catalog.merge(lido)
	var riva=JSON.parse_string(FileAccess.get_file_as_string(RIVA+"district.json"))
	catalog.merge(riva,true)
	var borgo=JSON.parse_string(FileAccess.get_file_as_string(BORGO+"district.json"))
	catalog.merge(borgo,true)
	# The port and old town now have separate access roads around the market gardens.
	var plan=JSON.parse_string(FileAccess.get_file_as_string(BORGO+"plan.json"))
	for id in plan.remove:catalog.erase(id)
	for id in plan.moves:catalog[id].merge(plan.moves[id],true)
	district.set_meta("lanes",plan.roads)
	for id in catalog:
		var site=catalog[id]
		var source=site.get("prototype",id)
		var spec=catalog[source]
		var path=(RIVA if riva.has(source) else (LIDO if lido.has(source) else ROOT))+source
		if borgo.has(source):path=BORGO+source
		var local=Node3D.new()
		if site.get("float",false):
			local.set_script(preload("res://scripts/Mooring.gd"))
			local.configure(site.ties)
		local.name="LakesideInnModel" if id=="LakesideInn" else id
		local.position=vec(site.at,0)
		local.rotation.y=site.yaw
		district.add_child(local)
		var wick_fixture_centers:Array=[]
		for part in spec.batches:
			var mesh=MeshInstance3D.new()
			mesh.name=part
			var src_mesh=load(path+"_"+part+".res")
			# the old rigid W/LAKE flag panels are stripped from the lamp meshes and replaced
			# with animated cloth flags below (same artwork, same position, gentle wind motion)
			if part=="detail" and (str(id)=="lamps0" or str(id)=="lamps1"):
				mesh.mesh=_strip_rigid_flag_panels(src_mesh)
			else:
				mesh.mesh=src_mesh
			if part=="wick":
				wick_fixture_centers=_wick_centers(mesh.mesh)
			mesh.material_override=panes if part=="glass" else finish
			if part=="parallax":mesh.material_override=rooms
			if part=="lampglass":mesh.material_override=district.get_meta("lamp_glass_mat")
			if part=="wick":mesh.material_override=district.get_meta("lamp_wick_mat")
			if part in ["pool","jets"]:
				var water=ShaderMaterial.new()
				water.shader=preload("res://shaders/map_water.gdshader")
				water.set_shader_parameter("mode",4 if part=="pool" else 5)
				water.set_shader_parameter("depth_scale",1.95)
				water.set_shader_parameter("fresnel_f0",.075)
				fountain_water.append(water)
				mesh.material_override=water
				mesh.layers=8
				mesh.extra_cull_margin=.04
				mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if part=="walk":
				var pavement=StaticBody3D.new()
				pavement.collision_layer=1
				pavement.collision_mask=0
				var cs=CollisionShape3D.new()
				cs.shape=src_mesh.create_trimesh_shape()
				local.add_child(pavement)
				pavement.add_child(cs)
			if part in ["lampglass","parallax","wick","glass"]:mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# near-detail ranges: interiors/glass/lamp detail culled much earlier; full shell replaced by far LOD
			var lod_path=path+"_shell_lod.res"
			var has_shell_lod=(part=="shell" and ResourceLoader.exists(lod_path))
			if part=="room":mesh.visibility_range_end=72.0
			elif part in ["glass","lampglass","wick"]:mesh.visibility_range_end=105.0
			elif part=="detail":mesh.visibility_range_end=125.0
			elif part=="parallax":mesh.visibility_range_end=217.0
			elif has_shell_lod:mesh.visibility_range_end=95.0
			else:mesh.visibility_range_end=650.0
			mesh.visibility_range_end_margin=8.
			# interiors / glass / surface detail are excluded from the extra water-reflection camera render
			if part in ["glass","lampglass","wick","parallax","detail","room"]:mesh.layers=16
			local.add_child(mesh)
			if has_shell_lod:
				var far=MeshInstance3D.new()
				far.name=str(part)+"_far"
				far.mesh=load(lod_path)
				far.material_override=finish
				far.layers=1
				far.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				far.visibility_range_begin=88.0
				far.visibility_range_begin_margin=8.0
				far.visibility_range_end=650.0
				far.visibility_range_end_margin=20.0
				far.extra_cull_margin=2.0
				local.add_child(far)
		if site.get("orbit",false):
			district.set_meta("orrery",local)
		for pot in site.get("pots",[]):
			var pot_pos=vec(pot,0)
			VEG.shrub(local,pot_pos,.93,"ef9375")
			VEG.flower_clump(local,pot_pos+Vector3(0,.226,0),"ffc44f",1.051)
		for tree in site.get("grove",[]):
			VEG.deciduous(local,vec(tree,0),tree[3],int(tree[4]),false)
		for shrub in site.get("hedge",[]):
			if shrub[3]>0.:VEG.shrub(local,vec(shrub,0),shrub[3])
		if spec.has("bloom"):_plant_border(local,spec.bloom)
		for tree in site.get("trees",[]):
			VEG.deciduous(local,vec(tree,0),tree[3],int(tree[4]),true)
		for g in site.get("gardens",[]):
			var pos=vec(g,0)
			VEG.shrub(local,pos,.59,"ef9375" if pos.x<0 else "ffbc42")
			for offset in [-.69,0.,.69]:
				VEG.flower_clump(local,pos+Vector3(offset,0,0),"ef9375" if pos.x<0 else "ffbc42",.74)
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
			if id=="LakesideInn":light.set_meta("indoor",true)
			light.omni_range=a[3]
			light.light_energy=a[4]
			light.light_color=Color(a[5])
			light.light_volumetric_fog_energy=.08
			light.distance_fade_enabled=true
			light.distance_fade_begin=34
			light.distance_fade_length=14
			local.add_child(light)
		# Auto-repair missing fixture lights: some catalogue entries carry visible lampglass/wick
		# meshes but no `lights` array at all (e.g. LanternRow2/3/5, SolariaGarden, villas/rows).
		# Only when a site has NO authored lights, place matching warm OmniLights at its wick
		# fixture centres; authored-light buildings are already covered and must not be doubled.
		if spec.lights.is_empty():
			var auto_added:=0
			for wc in wick_fixture_centers:
				if auto_added>=12:break
				var al:=OmniLight3D.new()
				al.name="AutoFixtureLight_%s_%d"%[str(id),auto_added]
				al.position=wc
				al.omni_range=5.6
				al.light_energy=0.72
				al.light_color=Color("ffcf90")
				al.omni_attenuation=1.0
				al.light_volumetric_fog_energy=.08
				al.distance_fade_enabled=true
				al.distance_fade_begin=34
				al.distance_fade_length=14
				local.add_child(al)
				auto_added+=1
	# fill the rounded pavement-block corner cut-outs with the same avenue asphalt so no
	# terrain/grass wedges show between the road and the curved kerbs (seamless same material/grain)
	var fill=_build_avenue_corner_fill(finish)
	if fill!=null:district.add_child(fill)
	_build_cloth_flags(district)
	_build_contact_shadows(catalog,district)
	return district

# Keep batches local. A garden seen across the bay should not submit all the
# flowers in the upper town. Large shrubs and low bedding use different LODs.
static func _plant_border(parent:Node3D,beds:Array)->void:
	var groups={}
	for i in beds.size():
		var bed=beds[i]
		if bed[3]<=0.:continue
		var p=vec(bed,0)
		var low=i%3!=0 and beds.size()>8
		var key=Vector3i(floori(p.x/42.),int(low),floori(p.z/42.))
		if !groups.has(key):groups[key]=[]
		var yaw=fposmod(p.x*1.12-p.z*.772+i,TAU)
		var size=bed[3]*(1.84 if low else 1.)
		groups[key].append(Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*size),p))
	for key in groups:
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		var tint=6 if posmod(key.x-key.z,3) else 4
		mm.mesh=VEG.wildflowers(tint,true) if key.y else VEG._get_shrub_mesh(posmod(key.x+key.z,3),tint)
		mm.instance_count=groups[key].size()
		for i in mm.instance_count:mm.set_instance_transform(i,groups[key][i])
		var plants=MultiMeshInstance3D.new()
		plants.multimesh=mm
		plants.visibility_range_end=52. if key.y else 84.
		plants.visibility_range_end_margin=5.
		plants.layers=16
		if key.y:plants.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(plants)

static func _build_contact_shadows(catalog:Dictionary,district:Node3D)->void:
	var mat=ShaderMaterial.new()
	mat.shader=CONTACT
	for id in CONTACT_BUILDINGS:
		if !catalog.has(id):continue
		var spec=catalog[id]
		var shell_path=ROOT+id+"_shell.res"
		if !ResourceLoader.exists(shell_path):continue
		var shell=load(shell_path) as ArrayMesh
		if shell==null:continue
		# tight footprint from low shell vertices (wall bases/plinths) so overhanging roofs,
		# balconies and awnings do not push the contact skirt away from the walls
		var x0:=1e9;var x1:=-1e9;var z0:=1e9;var z1:=-1e9
		for si in shell.get_surface_count():
			var arr=shell.surface_get_arrays(si)
			var vv=arr[Mesh.ARRAY_VERTEX] as PackedVector3Array
			for vtx in vv:
				if vtx.y<=0.55:
					x0=minf(x0,vtx.x);x1=maxf(x1,vtx.x)
					z0=minf(z0,vtx.z);z1=maxf(z1,vtx.z)
		if x0>x1 or z0>z1:
			var aabb=shell.get_aabb()
			x0=aabb.position.x;x1=aabb.position.x+aabb.size.x
			z0=aabb.position.z;z1=aabb.position.z+aabb.size.z
		var w:=1.35
		var y:=0.0085
		var verts=PackedVector3Array();var norms=PackedVector3Array();var uvs=PackedVector2Array();var idx=PackedInt32Array()
		# One continuous mitered ring around the footprint: inner edge at the wall (u=0, full shadow)
		# to the outer expanded edge (u=1, faded). Adjacent sides share the diagonal corner edge, so
		# the old 4 overlapping strips (which double-blended a dark square at every building corner) are gone.
		var corners=[
			Vector2(x0,z0),Vector2(x1,z0),Vector2(x1,z1),Vector2(x0,z1),
		]
		var outer=[
			Vector2(x0-w,z0-w),Vector2(x1+w,z0-w),Vector2(x1+w,z1+w),Vector2(x0-w,z1+w),
		]
		for ci in 4:
			var cj=(ci+1)%4
			var a=corners[ci];var b=corners[cj];var c=outer[cj];var d=outer[ci]
			var base=verts.size()
			verts.append(Vector3(a.x,y,a.y));norms.append(Vector3(0,1,0));uvs.append(Vector2(0,float(ci)/4.0))
			verts.append(Vector3(b.x,y,b.y));norms.append(Vector3(0,1,0));uvs.append(Vector2(0,float(ci+1)/4.0))
			verts.append(Vector3(c.x,y,c.y));norms.append(Vector3(0,1,0));uvs.append(Vector2(1,float(ci+1)/4.0))
			verts.append(Vector3(d.x,y,d.y));norms.append(Vector3(0,1,0));uvs.append(Vector2(1,float(ci)/4.0))
			idx.append_array(PackedInt32Array([base,base+1,base+2,base,base+2,base+3]))
		var arrays=[];arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=verts;arrays[Mesh.ARRAY_NORMAL]=norms;arrays[Mesh.ARRAY_TEX_UV]=uvs;arrays[Mesh.ARRAY_INDEX]=idx
		var mesh=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var mi=MeshInstance3D.new()
		mi.name="ContactShadow_"+str(id)
		mi.mesh=mesh
		mi.material_override=mat
		mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers=16
		mi.visibility_range_end=140.0
		mi.visibility_range_end_margin=8.0
		district.get_node(str(id)).add_child(mi)

static func _in_old_lamp_globe(cen:Vector3,col:Color,uv:Vector2)->bool:
	# old street-lamp globes: ivory finish-2 lathes at local x=±{5.0,6.8}, y=3.86..4.39, z=lamp post z
	if absf(uv.x-2.0)>0.08:return false
	if col.r<0.93 or col.g<0.78 or col.g>0.98 or col.b<0.58 or col.b>0.82:return false
	if cen.y<3.835 or cen.y>4.42:return false
	var ax=absf(cen.x)
	if ax<4.55 or ax>7.25:return false
	for lz in LAMP_POSTS:
		if absf(cen.z-float(lz))<0.40:return true
	return false

static func _append_lathe(v:Array,n:Array,c:Array,u:Array,idx:Array,profile:Array,segs:int,col:Color,with_color:bool)->void:
	var base=v.size()
	var rings=profile.size()
	for j in rings:
		var dy=float(profile[j][0]);var r=float(profile[j][1])
		var j0=maxi(j-1,0);var j1=mini(j+1,rings-1)
		var dr=float(profile[j1][1])-float(profile[j0][1])
		var ddy=float(profile[j1][0])-float(profile[j0][0])
		var nr=ddy;var ny=-dr
		var nl=sqrt(nr*nr+ny*ny)
		if nl<1e-5:nr=1.0;ny=0.0;nl=1.0
		nr/=nl;ny/=nl
		for i in segs+1:
			var a=TAU*float(i)/float(segs)
			var ca=cos(a);var sa=sin(a)
			v.append(Vector3(ca*r,dy,sa*r))
			n.append(Vector3(ca*nr,ny,sa*nr).normalized())
			if with_color:c.append(col)
			u.append(Vector2(float(i)/float(segs),float(j)/float(maxi(rings-1,1))))
	for j in rings-1:
		for i in segs:
			var a=base+j*(segs+1)+i;var b=a+1;var d=a+segs+1;var e=d+1
			idx.append(a);idx.append(d);idx.append(b);idx.append(b);idx.append(d);idx.append(e)

static func _append_disc(v:Array,n:Array,c:Array,u:Array,idx:Array,y:float,r:float,ny:float,segs:int,col:Color,with_color:bool)->void:
	var base=v.size()
	v.append(Vector3(0,y,0));n.append(Vector3(0,ny,0));u.append(Vector2(0.5,0.5))
	if with_color:c.append(col)
	for i in segs+1:
		var a=TAU*float(i)/float(segs)
		v.append(Vector3(cos(a)*r,y,sin(a)*r));n.append(Vector3(0,ny,0));u.append(Vector2(0.5+0.5*cos(a),0.5+0.5*sin(a)))
		if with_color:c.append(col)
	for i in segs:
		idx.append(base);idx.append(base+1+i);idx.append(base+2+i)

static func _commit_lathe_mesh(v:Array,n:Array,c:Array,u:Array,idx:Array,with_color:bool)->ArrayMesh:
	var arrays=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=PackedVector3Array(v)
	arrays[Mesh.ARRAY_NORMAL]=PackedVector3Array(n)
	arrays[Mesh.ARRAY_TEX_UV]=PackedVector2Array(u)
	if with_color:arrays[Mesh.ARRAY_COLOR]=PackedColorArray(c)
	arrays[Mesh.ARRAY_INDEX]=PackedInt32Array(idx)
	var m=ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return m

static func _make_lamp_glass_mesh()->ArrayMesh:
	var v=[];var n=[];var c=[];var u=[];var idx=[]
	var segs:=20
	var prof=[[-0.61,0.150],[-0.54,0.196],[-0.42,0.232],[-0.26,0.255],[-0.12,0.260],[-0.08,0.230]]
	var white=Color(1,1,1,1)
	_append_lathe(v,n,c,u,idx,prof,segs,white,false)
	_append_disc(v,n,c,u,idx,-0.61,0.150,-1.0,segs,white,false)
	_append_disc(v,n,c,u,idx,-0.08,0.230,1.0,segs,white,false)
	return _commit_lathe_mesh(v,n,c,u,idx,false)

static func _make_lamp_wick_mesh()->ArrayMesh:
	var v=[];var n=[];var c=[];var u=[];var idx=[]
	var segs:=14
	var metal_col=Color(0.17,0.14,0.11,0.0)
	var cup_col=Color(0.24,0.20,0.15,0.0)
	var bulb_col=Color(0.88,0.77,0.60,1.0)
	# dark stem + ceramic cup inside the bottom of the glass
	_append_lathe(v,n,c,u,idx,[[-0.60,0.024],[-0.34,0.024]],segs,metal_col,true)
	_append_lathe(v,n,c,u,idx,[[-0.615,0.088],[-0.555,0.082],[-0.535,0.060]],segs,cup_col,true)
	_append_disc(v,n,c,u,idx,-0.615,0.088,-1.0,segs,cup_col,true)
	# warm filament bulb / wick core visible through the clear glass
	var bulb_prof=[[-0.520,0.030],[-0.485,0.056],[-0.425,0.076],[-0.345,0.074],[-0.285,0.056],[-0.250,0.032]]
	_append_lathe(v,n,c,u,idx,bulb_prof,segs,bulb_col,true)
	_append_disc(v,n,c,u,idx,-0.520,0.030,-1.0,segs,bulb_col,true)
	_append_disc(v,n,c,u,idx,-0.250,0.032,1.0,segs,bulb_col,true)
	return _commit_lathe_mesh(v,n,c,u,idx,true)

static func _build_lamp_fixtures(district:Node3D)->void:
	var glass_mat=ShaderMaterial.new();glass_mat.shader=LAMP_GLASS
	var wick_mat=ShaderMaterial.new();wick_mat.shader=LAMP_WICK
	district.set_meta("lamp_glass_mat",glass_mat)
	district.set_meta("lamp_wick_mat",wick_mat)
	var glass_mesh=_make_lamp_glass_mesh()
	var wick_mesh=_make_lamp_wick_mesh()
	var root=Node3D.new();root.name="LampGlassFixtures";district.add_child(root)
	for s in [-1,1]:
		for z in LAMP_POSTS:
			for arm in [-1,1]:
				var x=float(s)*5.9+float(arm)*0.9*(1.0 if s<0 else -1.0)
				var pos=Vector3(x,0.06+4.41,float(z))
				var glass=MeshInstance3D.new()
				glass.name="LampGlass_%s_%d_%d"%["W" if s<0 else "E",int(absf(z)),arm]
				glass.mesh=glass_mesh
				glass.material_override=glass_mat
				glass.position=pos
				glass.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				glass.layers=16
				glass.visibility_range_end=140.0
				glass.visibility_range_end_margin=8.0
				root.add_child(glass)
				var wick=MeshInstance3D.new()
				wick.name="LampWick_%s_%d_%d"%["W" if s<0 else "E",int(absf(z)),arm]
				wick.mesh=wick_mesh
				wick.material_override=wick_mat
				wick.position=pos
				wick.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				wick.layers=16
				wick.visibility_range_end=140.0
				wick.visibility_range_end_margin=8.0
				root.add_child(wick)
	# some lamp posts (non-flag positions) had emissive globes but no real light; add matching
	# OmniLights so every street lamp actually lights up at dusk and scatters in the night fog
	for z in LAMP_POSTS:
		if float(z) in LAMP_LIGHT_POSTS:continue
		for s in [-1,1]:
			var light=OmniLight3D.new()
			light.name="StreetLampLight_%s_%d"%["W" if s<0 else "E",int(absf(z))]
			light.position=Vector3(float(s)*5.9,3.75,float(z)-float(s)*0.05)
			light.omni_range=5.8
			light.light_energy=0.64
			light.light_color=Color("ffcf90")
			light.light_volumetric_fog_energy=0.08
			light.distance_fade_enabled=true
			light.distance_fade_begin=34.0
			light.distance_fade_length=14.0
			district.add_child(light)

static func _in_old_flag_panel(p:Vector3)->bool:
	# NOTE: district.py's mesh.py bakes the lamp transform into the detail mesh, so the old
	# rigid banner sits in lamps0/lamps1 local space at x=±5.18m, y=1.775..3.565m, z=flag z.
	# (the top gold cross-bar at y≈3.571..3.629 is kept as the rigid mounting bar; the lamp
	# pole at |x|≈5.77..6.03 is outside the x range below)
	if absf(p.x)<4.55 or absf(p.x)>5.72:return false
	if p.y<1.74 or p.y>3.569:return false
	for fz in FLAG_ZS:
		if absf(p.z-float(fz))<0.24:return true
	return false

static func _strip_rigid_flag_panels(src:ArrayMesh)->ArrayMesh:
	if src==null:return null
	var out=ArrayMesh.new()
	for si in src.get_surface_count():
		var arr=src.surface_get_arrays(si)
		var verts=arr[Mesh.ARRAY_VERTEX] as PackedVector3Array
		var cols=arr[Mesh.ARRAY_COLOR] as PackedColorArray
		var uvs=arr[Mesh.ARRAY_TEX_UV] as PackedVector2Array
		if verts.is_empty():continue
		var src_idx=arr[Mesh.ARRAY_INDEX]
		var count=src_idx.size() if src_idx!=null and src_idx.size()>0 else verts.size()
		var keep=PackedInt32Array()
		for t in range(0,count,3):
			var i0=int(src_idx[t]) if src_idx!=null and src_idx.size()>0 else t
			var i1=int(src_idx[t+1]) if src_idx!=null and src_idx.size()>0 else t+1
			var i2=int(src_idx[t+2]) if src_idx!=null and src_idx.size()>0 else t+2
			var cen=(verts[i0]+verts[i1]+verts[i2])/3.0
			if _in_old_flag_panel(cen):continue
			# strip the old permanently-glowing lantern globe lathes (ivory, finish 2);
			# they are replaced by runtime glass globes + inner wick fixtures below
			if cols.size()>i0 and uvs.size()>i0 and _in_old_lamp_globe(cen,cols[i0],uvs[i0]):continue
			keep.append(i0);keep.append(i1);keep.append(i2)
		var n_arr=arr.duplicate()
		n_arr[Mesh.ARRAY_INDEX]=keep
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,n_arr)
	return out

static func _make_cloth_flag_mesh()->ArrayMesh:
	var w:=0.98;var h:=1.79;var cols:=16;var rows:=22
	var verts=PackedVector3Array();var norms=PackedVector3Array();var uvs=PackedVector2Array();var idx=PackedInt32Array()
	for r in range(rows+1):
		var v:=float(r)/float(rows)
		for c in range(cols+1):
			var u:=float(c)/float(cols)
			verts.append(Vector3((u-0.5)*w,-v*h,0.0))
			norms.append(Vector3(0,0,1))
			uvs.append(Vector2(u,v))
	for r in rows:
		for c in cols:
			var a:=r*(cols+1)+c;var b:=a+1;var d:=a+cols+1;var e:=d+1
			idx.append(a);idx.append(d);idx.append(b)
			idx.append(b);idx.append(d);idx.append(e)
	var arrays=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts;arrays[Mesh.ARRAY_NORMAL]=norms;arrays[Mesh.ARRAY_TEX_UV]=uvs;arrays[Mesh.ARRAY_INDEX]=idx
	var m=ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return m

static func _build_cloth_flags(district:Node3D)->void:
	var flag_mesh=_make_cloth_flag_mesh()
	var red_mat=ShaderMaterial.new();red_mat.shader=CLOTH;red_mat.set_shader_parameter("flag_tex",load(FLAG_RED))
	var jade_mat=ShaderMaterial.new();jade_mat.shader=CLOTH;jade_mat.set_shader_parameter("flag_tex",load(FLAG_JADE))
	var root=Node3D.new();root.name="ClothFlags";district.add_child(root)
	# top edge pinned just under the existing rigid gold cross-bar; same centre/width/height as old panel
	var top_y=0.06+3.505
	for z in FLAG_ZS:
		for s in [-1,1]:
			var mi=MeshInstance3D.new()
			mi.name="ClothFlag_%s_%d"%["W" if s<0 else "E",int(absf(z))]
			mi.mesh=flag_mesh
			mi.material_override=red_mat if s<0 else jade_mat
			mi.position=Vector3(s*5.18,top_y,z)
			mi.extra_cull_margin=0.6
			mi.visibility_range_end=220.0
			mi.visibility_range_end_margin=8.0
			root.add_child(mi)

static func _build_avenue_corner_fill(finish:ShaderMaterial)->MeshInstance3D:
	const R=2.53
	const TOP_Y=0.0402
	# avenue pavement blocks (same rectangles as tools/quay/district.py block())
	var blocks=[]
	for s in [-1,1]:
		var x0=5.0 if s>0 else -29.0
		var x1=29.0 if s>0 else -5.0
		for zr in [[-92.0,-70.5],[-61.5,-26.5],[-17.5,17.5],[26.5,48.0]]:
			blocks.append([x0,x1,float(zr[0]),float(zr[1])])
	var cross_edges=[-70.5,-61.5,-26.5,-17.5,17.5,26.5]
	var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fill_col=Color("55505b")
	var seg=14
	var tri_count=0
	for b in blocks:
		var x0=float(b[0]);var x1=float(b[1]);var z0=float(b[2]);var z1=float(b[3])
		for cz in [z0,z1]:
			if not cross_edges.has(cz):continue
			for cx in [x0,x1]:
				var dx=1.0 if cx==x0 else -1.0
				var dz=1.0 if cz==z0 else -1.0
				var ccx=cx+dx*R;var ccz=cz+dz*R
				var p=Vector3(cx,TOP_Y,cz)
				var prev=Vector3(cx,TOP_Y,cz+dz*R)
				for k in range(1,seg+1):
					var th=(float(k)/float(seg))*PI*0.5
					var cur=Vector3(ccx-dx*R*cos(th),TOP_Y,ccz-dz*R*sin(th))
					var a=p;var v1=prev;var v2=cur
					var ny=(v1-a).cross(v2-a).y
					if ny>0.0:
						var tmp=v1;v1=v2;v2=tmp
					for v in [a,v1,v2]:
						st.set_normal(Vector3.UP)
						st.set_uv(Vector2(8.0,1.0))
						st.set_color(fill_col)
						st.add_vertex(v)
					tri_count+=1
					prev=cur
	if tri_count==0:return null
	var mi=MeshInstance3D.new()
	mi.name="AvenueCornerFill"
	mi.mesh=st.commit()
	mi.material_override=finish
	mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
