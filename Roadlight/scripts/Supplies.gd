extends Node3D
const G=preload("res://scripts/Geo.gd")
const S=preload("res://scripts/Survival.gd")
const KINDS=[1,4,0]
var goods=[]
var taken=0

func _ready():
	for i in GameState.STOPS+1:
		var stand=Vector3(6.55,0.,-i*GameState.DISTANCE+2.55)
		G.part(self,stand+Vector3.UP*.39,Vector3(.61,.78,1.54),"1f545b","enamel")
		G.part(self,stand+Vector3.UP*.79,Vector3(.68,.064,1.61),"c08252","oak")
		G.wall(self,stand+Vector3.UP*.41,Vector3(.68,.82,1.61))
		G.sign_text(self,stand+Vector3(-.31,.46,0),"SUPPLIES","f8dc97",.17,-PI/2)
		for j in 3:
			var item=G.group(self,stand+Vector3(0,.822,(j-1)*.47))
			goods.append(item)
			match j:
				0:
					G.cyl(item,Vector3.UP*.123,.12,.246,"449781")
					for y in [.012,.24]:G.cyl(item,Vector3.UP*y,.126,.022,"d5d7c8")
					G.cyl(item,Vector3.UP*.12,.121,.055,"ffe3aa")
				1:
					G.cyl(item,Vector3.UP*.15,.093,.30,"5bbbd9")
					G.cyl(item,Vector3.UP*.14,.095,.1,"ebf6ec")
					G.cyl(item,Vector3.UP*.33,.094,.063,"5bbbd9",.47)
					G.cyl(item,Vector3.UP*.38,.046,.04,"126d94")
				2:
					G.part(item,Vector3.UP*.05,Vector3(.167,.10,.30),"f0a74e","hide")
					G.part(item,Vector3.UP*.05,Vector3(.17,.11,.095),"ffecbc","hide")
			var marker=G.sign_text(item,Vector3.UP*.56,"+","96ffdb",.128)
			marker.billboard=BaseMaterial3D.BILLBOARD_ENABLED
			marker.outline_size=6
			marker.visibility_range_end=16.

func sync(mask):
	if taken==mask:return
	taken=mask
	for i in goods.size():goods[i].visible=!(mask&(1<<i))

func target(p):
	if p.inside or p.hammer or p.held>=0:return -1
	var origin=p.eye()
	var nearest=-1
	var best=3.
	for i in goods.size():
		var item=goods[i]
		if !item.visible:continue
		var center=item.global_position+Vector3.UP*.14
		var d=center-origin
		var depth=d.dot(p.aim())
		if depth<=0. or depth>best or (d-p.aim()*depth).length()>.216:continue
		var ray=PhysicsRayQueryParameters3D.create(origin,center,G.INTERACT_MASK)
		if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			best=depth
			nearest=i
	return nearest

func pickup(p,i):
	if !p.life.add(KINDS[i%3]):return "背包空间不足"
	sync(taken|(1<<i))
	return S.NAMES[KINDS[i%3]]+" 已放入背包"
