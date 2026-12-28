extends Node
## Offline tool: vertex-cluster decimates the 10 Quay building shells into far-LOD meshes
## (cell ~0.6m). Keeps representative vertex attributes (position/normal/UV/colour) and the
## runtime paint material is reused, so the simplified shells keep silhouette + painted colours.
const OUT_DIR="res://assets/quay/"
const IDS=["coffee","clinic","cinema","record","market","book","post","boat","supply","motor"]
const CELL:=0.60

func _cluster(mesh:ArrayMesh,cell:float)->ArrayMesh:
	var out=ArrayMesh.new()
	for si in mesh.get_surface_count():
		var a=mesh.surface_get_arrays(si)
		var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		var idx=a[Mesh.ARRAY_INDEX]
		if idx==null:
			idx=PackedInt32Array();idx.resize(v.size())
			for i in v.size():idx[i]=i
		var map={};var rep:Array=[];var remap:=PackedInt32Array();remap.resize(v.size())
		for i in v.size():
			var p:=v[i]
			var key:=Vector3i(int(floor(p.x/cell+0.5)),int(floor(p.y/cell+0.5)),int(floor(p.z/cell+0.5)))
			if !map.has(key):
				map[key]=rep.size();rep.append(i)
			remap[i]=int(map[key])
		var seen={};var new_idx:=PackedInt32Array()
		for t in range(0,idx.size(),3):
			var a0:=remap[idx[t]];var b0:=remap[idx[t+1]];var c0:=remap[idx[t+2]]
			if a0==b0 or b0==c0 or a0==c0:continue
			var tri=[a0,b0,c0];tri.sort()
			var tk="%d,%d,%d"%[tri[0],tri[1],tri[2]]
			if seen.has(tk):continue
			seen[tk]=true
			new_idx.append(a0);new_idx.append(b0);new_idx.append(c0)
		if new_idx.is_empty():continue
		var nv:=PackedVector3Array();var nn:=PackedVector3Array();var nu:=PackedVector2Array();var nc:=PackedColorArray()
		var has_n=a[Mesh.ARRAY_NORMAL]!=null
		var has_u=a[Mesh.ARRAY_TEX_UV]!=null
		var has_c=a[Mesh.ARRAY_COLOR]!=null
		for j in rep:
			nv.append(v[j])
			if has_n:nn.append(a[Mesh.ARRAY_NORMAL][j])
			if has_u:nu.append(a[Mesh.ARRAY_TEX_UV][j])
			if has_c:nc.append(a[Mesh.ARRAY_COLOR][j])
		var na=[];na.resize(Mesh.ARRAY_MAX)
		na[Mesh.ARRAY_VERTEX]=nv
		if has_n:na[Mesh.ARRAY_NORMAL]=nn
		if has_u:na[Mesh.ARRAY_TEX_UV]=nu
		if has_c:na[Mesh.ARRAY_COLOR]=nc
		na[Mesh.ARRAY_INDEX]=new_idx
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,na)
		out.surface_set_material(out.get_surface_count()-1,mesh.surface_get_material(si))
	return out

func _tris(m:ArrayMesh)->int:
	var t=0
	for si in m.get_surface_count():
		var idx=m.surface_get_arrays(si)[Mesh.ARRAY_INDEX]
		t+=int(idx.size()/3) if idx!=null else 0
	return t

func _ready():
	var total_in=0;var total_out=0
	for id in IDS:
		var src=load(OUT_DIR+id+"_shell.res") as ArrayMesh
		if src==null:continue
		var lod=_cluster(src,CELL)
		var tin=_tris(src);var tout=_tris(lod)
		total_in+=tin;total_out+=tout
		var err=ResourceSaver.save(lod,OUT_DIR+id+"_shell_lod.res")
		print("QLOD %s %d -> %d tris (err=%d)"%[id,tin,tout,err])
	print("QLOD_TOTAL %d -> %d tris" % [total_in,total_out])
	get_tree().quit()
