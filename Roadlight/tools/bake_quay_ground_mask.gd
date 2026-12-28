extends SceneTree
## Bakes a 0.5 m "paved / hard ground" mask for the new Lakeside Quay district by rasterising
## the actual upward-facing ground-level triangles of assets/quay/*.res meshes.
## GrassField uses it to bind grass growth to unpaved grass ground only.
const ROOT="res://assets/quay/"
const OUT_JSON="res://data/map/lakeside_paved.json"
const OUT_BIN="res://data/map/lakeside_paved.bin"
const X0=-80.0
const Z0=-140.0
const CELL=0.5
const W=450
const H=440
const GROUND_Y_MAX=0.34

func _raster_tri(mask:PackedByteArray,a:Vector3,b:Vector3,c:Vector3)->void:
	var minx=minf(a.x,minf(b.x,c.x));var maxx=maxf(a.x,maxf(b.x,c.x))
	var minz=minf(a.z,minf(b.z,c.z));var maxz=maxf(a.z,maxf(b.z,c.z))
	var x0=clampi(int(floor((minx-X0)/CELL)),0,W-1);var x1=clampi(int(floor((maxx-X0)/CELL)),0,W-1)
	var z0=clampi(int(floor((minz-Z0)/CELL)),0,H-1);var z1=clampi(int(floor((maxz-Z0)/CELL)),0,H-1)
	var d=(b.z-c.z)*(a.x-c.x)+(c.x-b.x)*(a.z-c.z)
	if absf(d)<1e-9:return
	for zi in range(z0,z1+1):
		var pz=Z0+(float(zi)+0.5)*CELL
		for xi in range(x0,x1+1):
			var px=X0+(float(xi)+0.5)*CELL
			var w0=((b.z-c.z)*(px-c.x)+(c.x-b.x)*(pz-c.z))/d
			var w1=((c.z-a.z)*(px-c.x)+(a.x-c.x)*(pz-c.z))/d
			var w2=1.0-w0-w1
			if w0>=-0.015 and w1>=-0.015 and w2>=-0.015:
				mask[zi*W+xi]=1
	# ensure thin/small triangles always mark their own corners
	for v in [a,b,c]:
		var ix=clampi(int(floor((v.x-X0)/CELL)),0,W-1);var iz=clampi(int(floor((v.z-Z0)/CELL)),0,H-1)
		mask[iz*W+ix]=1

func _init():
	var catalog=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"district.json"))
	var mask=PackedByteArray();mask.resize(W*H);mask.fill(0)
	var total_tris:=0;var kept:=0
	var minx:=1e9;var maxx:=-1e9;var minz:=1e9;var maxz:=-1e9
	for id in catalog:
		var spec=catalog[id]
		var at=spec.at;var yaw=float(spec.yaw)
		var xf=Transform3D(Basis(Vector3.UP,yaw),Vector3(float(at[0]),float(at[1]),float(at[2])))
		for part in spec.batches:
			var mesh=load(ROOT+str(id)+"_"+str(part)+".res") as Mesh
			if mesh==null:continue
			for s in mesh.get_surface_count():
				var arr=mesh.surface_get_arrays(s)
				var verts=arr[Mesh.ARRAY_VERTEX] as PackedVector3Array
				if verts.is_empty():continue
				var wv=PackedVector3Array();wv.resize(verts.size())
				for i in verts.size():wv[i]=xf*verts[i]
				var idx=arr[Mesh.ARRAY_INDEX]
				var ntri=int((idx.size()/3) if idx!=null and idx.size()>0 else verts.size()/3)
				for ti in ntri:
					var i0=0;var i1=0;var i2=0
					if idx!=null and idx.size()>0:
						i0=int(idx[ti*3]);i1=int(idx[ti*3+1]);i2=int(idx[ti*3+2])
					else:
						i0=ti*3;i1=ti*3+1;i2=ti*3+2
					total_tris+=1
					var a=wv[i0];var b=wv[i1];var c=wv[i2]
					# only upward-facing, ground-level pavement / asphalt / floor slabs
					if a.y>GROUND_Y_MAX or b.y>GROUND_Y_MAX or c.y>GROUND_Y_MAX:continue
					var n=(c-a).cross(b-a)
					if n.y<=0.0:continue
					n=n.normalized()
					if n.y<0.55:continue
					kept+=1
					minx=minf(minx,minf(a.x,minf(b.x,c.x)));maxx=maxf(maxx,maxf(a.x,maxf(b.x,c.x)))
					minz=minf(minz,minf(a.z,minf(b.z,c.z)));maxz=maxf(maxz,maxf(a.z,maxf(b.z,c.z)))
					_raster_tri(mask,a,b,c)
	# dilate 1 cell (0.5 m) so grass never clips pavement edges
	var src=mask.duplicate()
	for z in H:
		for x in W:
			if src[z*W+x]!=0:continue
			if (x>0 and src[z*W+x-1]!=0) or (x<W-1 and src[z*W+x+1]!=0) or (z>0 and src[(z-1)*W+x]!=0) or (z<H-1 and src[(z+1)*W+x]!=0):
				mask[z*W+x]=1
	var f=FileAccess.open(OUT_BIN,FileAccess.WRITE)
	f.store_buffer(mask);f.close()
	var meta={"x0":X0,"z0":Z0,"cell":CELL,"w":W,"h":H,"source":"assets/quay/*.res ground triangles","ground_y_max":GROUND_Y_MAX}
	var jf=FileAccess.open(OUT_JSON,FileAccess.WRITE);jf.store_string(JSON.stringify(meta));jf.close()
	print("quay ground mask baked: tri_total=",total_tris," kept=",kept," paved_cells=",Array(mask).count(1)," bbox x=",minx,"..",maxx," z=",minz,"..",maxz)
	quit()
