extends SceneTree
# Run after district.py using Godot 4.4 headless --script res://tools/quay/bake.gd
func read_block(f):
	return f.get_buffer(f.get_32())

func vectors(f,tag,stride):
	var raw=read_block(f)
	var bytes=PackedInt32Array([tag,raw.size()/stride]).to_byte_array()
	bytes.append_array(raw)
	return bytes_to_var(bytes)

func _initialize():
	var src=OS.get_environment("QUAY_OUT")
	if src.is_empty():src="quay_bake"
	var raw=FileAccess.get_file_as_string(src+"/district.json")
	var data=JSON.parse_string(raw)
	var output="res://assets/lido/" if "lido" in OS.get_cmdline_user_args() else "res://assets/quay/"
	if "riva" in OS.get_cmdline_user_args():output="res://assets/riva/"
	DirAccess.make_dir_recursive_absolute(output)
	if "borgo" in OS.get_cmdline_user_args():output="res://assets/borgo/"
	var total=0
	for key in data:
		if data[key].has("prototype"):continue
		for batch in data[key].batches:
			var id=key+"_"+batch
			var f=FileAccess.open(src+"/"+id+".meshbin",FileAccess.READ)
			var arrays=[]
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX]=vectors(f,TYPE_PACKED_VECTOR3_ARRAY,12)
			arrays[Mesh.ARRAY_NORMAL]=vectors(f,TYPE_PACKED_VECTOR3_ARRAY,12)
			arrays[Mesh.ARRAY_COLOR]=vectors(f,TYPE_PACKED_COLOR_ARRAY,16)
			arrays[Mesh.ARRAY_TEX_UV]=vectors(f,TYPE_PACKED_VECTOR2_ARRAY,8)
			arrays[Mesh.ARRAY_INDEX]=read_block(f).to_int32_array()
			total+=arrays[Mesh.ARRAY_INDEX].size()/3
			var mesh=ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			if ResourceSaver.save(mesh,output+id+".res",ResourceSaver.FLAG_COMPRESS)!=OK:
				quit(1)
				return
	var file=FileAccess.open(output+"district.json",FileAccess.WRITE)
	file.store_string(raw)
	file.close()
	print("Quay triangles ",total)
	quit()
