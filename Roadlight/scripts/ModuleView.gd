extends Node
const G=preload("res://scripts/Geo.gd")
const Art=preload("res://scripts/ModuleArt.gd")
const GOLD="ffc374"
const MINT="7ff4ce"
const RED="ff966c"
var hud
var rig
var board
var head
var title
var subtitle
var items=[]
var capacity
var bar
var hp_text
var warehouse
var ghost
var source=[]
var preview_color=StandardMaterial3D.new()
var ghost_origin
var welder
var light
var torch

func _ready():
	var world=get_parent()
	hud=world.ui
	rig=world.rig
	board=hud.panel(hud.game,-339,97,312,367,"102832f4",1,0,13)
	head=hud.label(board,"",20,10,284,25,14,GOLD)
	title=hud.label(board,"",20,39,280,36,23)
	subtitle=hud.label(board,"",20,74,280,27,15,MINT)
	hud.panel(board,20,109,272,1,"7097918a")
	for j in 8:
		var bg=hud.panel(board,13,116+j*25,286,24,"00000000",0,0,5)
		items.append([bg,hud.label(bg,"",9,0,201,24,15),hud.label(bg,"",197,0,80,24,14,MINT,2)])
	hud.panel(board,20,330,272,1,"7097918a")
	capacity=hud.label(board,"",20,332,278,30,14,GOLD)
	bar=hud.panel(board,20,100,272,5,MINT)
	hp_text=hud.label(hud.game,"",-333,470,301,59,16,GOLD,2,1)
	warehouse=hud.label(hud.game,"",31,235,340,135,16,MINT)
	warehouse.add_theme_constant_override("outline_size",6)
	warehouse.add_theme_color_override("font_outline_color",Color("102832"))
	preview_color.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	preview_color.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	preview_color.no_depth_test=true
	preview_color.render_priority=3
	welder=G.group(world.camera,Vector3(.283,-.252,-.531))
	welder.rotation.y=.21
	welder.rotation.x=.13
	G.part(welder,Vector3(0,-.074,.05),Vector3(.092,.222,.129),"213443","rubber")
	G.part(welder,Vector3.ZERO,Vector3(.165,.152,.324),"b44e32","enamel",.028)
	G.part(welder,Vector3(0,.072,.064),Vector3(.133,.043,.15),"263540")
	for i in 4:G.part(welder,Vector3((i-1.5)*.023,.096,.084),Vector3(.014,.006,.047),MINT)
	for j in 4:G.cyl(welder,Vector3(0,0,-.182-j*.027),.077-j*.007,.02,"bb8540").rotation.x=PI*.5
	G.cyl(welder,Vector3(0,0,-.345),.029,.22,"475765").rotation.x=PI*.5
	torch=G.oval(welder,Vector3(0,0,-.452),Vector3.ONE*.062,"b9fffd")
	light=OmniLight3D.new()
	light.light_color=Color("86edff")
	light.omni_range=2.1
	world.add_child(light)
	clear()

func clear():
	board.hide()
	hp_text.hide()
	warehouse.hide()
	welder.hide()
	light.hide()
	if ghost:ghost.hide()

func preview(spec,k,p):
	if !spec.has("box"):return
	var box=spec.box
	var key=[k,box.size,p.spin,spec.get("id",-1),spec.get("sign",0),spec.get("d",{}).get("side",0)]
	if key!=source:
		if ghost:ghost.queue_free()
		ghost=Art.new()
		rig.car.add_child(ghost)
		source=key
		ghost_origin=box.get_center()
		if spec.has("d"):ghost.draw_part(spec.d)
		else:
			var center=ghost_origin
			G.box(ghost,center,box.size,"81eaca")
			for a in 3:
				for s in [-1,1]:
					for t in [-1,1]:
						var v=Vector3.ZERO
						v[(a+1)%3]=s
						v[(a+2)%3]=t
						var size=Vector3.ONE*.024
						size[a]=box.size[a]
						G.box(ghost,center+v*box.size*.5,size,"81eaca")
		for n in ghost.find_children("*","MeshInstance3D",true,false):
			n.material_override=preview_color
			n.cast_shadow=0
		for n in ghost.find_children("*","Label3D",true,false):n.hide()
	ghost.position=box.get_center()-ghost_origin
	preview_color.albedo_color=Color("ff633247" if spec.why else "35f0bc37")
	ghost.show()

func draw_beam(w,p,hit,dt):
	var beam=w.flux
	var arc=p.gear==rig.WELD
	var point=w.car.to_global(hit.at)
	beam.mesh.clear_surfaces()
	beam.lens.hide()
	beam.camera=w.camera
	beam.clock+=dt
	beam.tint=Color("ffba67" if arc else "77ffce")
	beam.show()
	var end=point+point.direction_to(w.camera.position)*.046
	var dist=end.distance_to(w.camera.position)
	beam.ring(end,.016*dist,.0017*dist)
	if arc and p.welding>0.:
		light.show()
		light.global_position=end
		light.light_energy=1.1+absf(sin(beam.clock*74.))*2.
		beam.beam(torch.global_position,end)
	elif !arc and p.gear:beam.strands(w.gun,end)

func update(w,p,dt):
	clear()
	if w.tablet.opened or w.paused:return
	var k=p.gear
	if k<0:
		if p.hammer and rig.stored:
			var names=[]
			for i in rig.stored:names.append(rig.car.cabin.LABEL[i])
			warehouse.text="家具临时仓库   /   %d\n"%names.size()+"、".join(names).replace("、","\n")+"\n← → / 滚轮选择   ·   E 重新安装"
			warehouse.show()
		if p.held<0 and !p.hammer and !p.driving() and !p.sleeping:
			var aimed=rig.target(p)
			if aimed and rig.parts.has(aimed.id) and !w.ui.inspector.focus:
				var d=rig.parts[aimed.id]
				hud.detail.text=rig.title(d.id)+"   /   耐久 %d%%"%rig.hp[d.id]
				if d.k==rig.PUMP:hud.bottom.text="E "+("关闭" if d.on else "开启")+"冷机    ·    G 组件    V 焊枪"
				elif d.k==rig.DECK and d.side:hud.bottom.text="E "+("展开" if d.fold else "收起")+"平台    ·    G 组件    V 焊枪"
				elif d.k==rig.BAY:
					hud.detail.text+="   /   %.1f °C"%d.zone.degrees
					if !p.inside:hud.bottom.text="E "+("展开" if d.fold else "收起")+"侧舱    ·    G 组件"
		return
	if k==rig.WELD and hud.inspector.cabin_focus in range(rig.car.cabin.CURTAIN):
		welder.visible=true
		var part=rig.car.cabin.pieces[hud.inspector.cabin_focus]
		hud.bottom.text="长按左键维修   ·   焊枪 %d%%   ·   零件 %d   ·   %s维修证书"%[p.life.condition(7),p.life.parts,rig.car.cabin.QUALITY[p.life.certificate]]
		hud.detail.text="需要 %d 零件"%rig.car.cabin.Spec.PARTS[part.grade] if !part.paid else "已付材料"
		if p.welding>0.:draw_beam(w,p,{"at":part.pos},dt)
		return
	board.show()
	w.gun.visible=k!=rig.WELD and p.life.has_kind(5) and !w.combat.cannon_active
	welder.visible=k==rig.WELD
	hud.inspector.clear()
	var hit=rig.target(p)
	var info=rig.plan(p,hit)
	var id=hit.get("id",-1)
	var alt=k==rig.WELD or k==0
	head.text="维修工具    /    ARC   01" if k==rig.WELD else "牵引手套    /    车辆装配"
	title.text=rig.title(id) if alt and id>=0 else rig.TOOL[k]
	bar.visible=alt and id>=0
	if bar.visible:
		bar.size.x=maxf(.01,2.72*rig.hp[id])
		bar.add_theme_stylebox_override("panel",hud.style(MINT if rig.hp[id]>40 else RED,3))
		subtitle.text="部件耐久    %d / 100"%rig.hp[id]
	elif alt:subtitle.text="对准车身、门窗或外挂组件"
	elif k==rig.DOOR:subtitle.text="加固门    /    R 切换" if p.spin else "标准门    /    R 切换"
	elif k==rig.WINDOW:subtitle.text="优先全景窗    /    R 切换" if p.spin else "优先旅行窗    /    R 切换"
	elif k==rig.COACH:subtitle.text="目标    /    "+rig.title(6-rig.coach)
	else:
		var stock=rig.available(k)
		subtitle.text="已全部安装" if stock<0 else "质量 %d kg   ·   耐久 %d%%"%[rig.MASS[rig.template(stock)],rig.hp[stock] if stock<rig.hp.size() else 100]
	for j in items.size():
		var row=items[j]
		var current=j==k
		row[0].add_theme_stylebox_override("panel",hud.style("295650" if current else "00000000",6))
		row[1].text=("›   " if current else "    ")+rig.TOOL[j]
		row[1].add_theme_color_override("font_color",Color(MINT if current else "f5ecd8"))
		var detail=""
		if j in [1,2,3,7]:
			detail="%d 件"%rig.parts.values().filter(func(part):return part.k==j).size()
		if j==4:detail="高顶" if rig.coach else "标准"
		if j==5:detail="%d 件"%(2-rig.doors.count(-1)+rig.skin.extra.filter(func(d):return d and !d[0]).size())
		if j==6:
			var count=0
			for loc in rig.skin.lights:
				if loc[0]:count+=1
			detail="%d 件"%(count+rig.pods().filter(func(pod):return pod.glazed).size()+rig.skin.extra.filter(func(d):return d and d[0]).size())
		row[2].text=detail
	capacity.text="附加载重 %d kg    ·    暂存家具 %d 件"%[roundi(rig.mass),rig.stored.size()]
	hud.detail.text="对准组件查看状态" if id<0 else rig.title(id)+"   ·   耐久 %d%%"%rig.hp[id]
	hud.bottom.text="← → / 滚轮 切换组件    右键 回收    V 焊枪    G 退出"
	if k==rig.WELD:hud.bottom.text="左键 焊修 25 点    ·    V 收起焊枪"
	elif k>0:
		preview(info,k,p)
		var count=info.get("store",[]).size()
		hud.detail.text=info.why if info.why else "可以安装  ·  "+rig.title(info.id)+("    /    将暂存 %d 件家具"%count if count else "")
		hud.bottom.text="← → / 滚轮 切换    左键 安装    右键 回收    R 方向或款式    G 退出"
		if hit and id>=0:
			hp_text.text="目标   /   %s    %d%%"%[rig.title(id),rig.hp[id]]
			hp_text.show()
	if hit and hit.has("extra"):
		var row=rig.skin.extra[hit.extra]
		var name_tag=w.utility.name_of(200+hit.extra)
		if alt:
			title.text=name_tag
			bar.size.x=maxf(.01,2.72*row[5])
			subtitle.text="部件耐久    %d / 100"%row[5]
			hud.detail.text=name_tag+"   ·   耐久 %d%%"%row[5]
		else:hp_text.text=name_tag+"   %d%%"%row[5]
	if hit:draw_beam(w,p,hit,dt)
