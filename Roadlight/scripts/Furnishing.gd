extends RefCounted
# v1.2. Stable indices match the fixtures, packing labels and saved serials.
const COLORS=["e1e5ed","70bfff","ca98ff","ffd06b"]
const FUNCTIONS=["烹饪","种植","养殖","温度","舒适","照明","储物","制作","安全","装饰","显示","控制","其他"]
const SURFACES=["平面","壁挂","天花板","壁挂 · 嵌入式","平面 · 嵌入式","壁挂"]
const LABELS=["温度高","温度特高","温度极高","易爆","易燃","易碎","产湿","除湿","通风","辐射","漏电","辐射屏蔽","高噪音","低噪音","有气味","吸引生物","驱赶生物","可折叠","可展开","违禁可疑","模块联动"]
const PARTS=[1,2,3,5]
const SPECS=[
	{"kg":35,"hp":125,"roles":["制作"],"text":"台面可嵌炉灶，侧面可嵌壁柜。"},
	{"kg":29,"hp":110,"roles":["舒适","储物"],"text":"躺下恢复生命，床下可储物。"},
	{"kg":2,"hp":60,"roles":["照明"],"watts":18,"tags":["易碎"],"text":"照亮所在区域。"},
	{"kg":6,"hp":75,"roles":["温度","舒适"],"watts":52,"cool":3.,"tags":["通风","高噪音"],"text":"缓慢降低所在区域的温度。"},
	{"kg":1,"hp":50,"modes":[1,0],"roles":["显示"],"tags":["易碎"],"text":"测量周围的环境温度。"},
	{"kg":3,"hp":80,"roles":["舒适"],"text":"便携的木质坐具。"},
	{"kg":21,"hp":95,"roles":["储物"],"text":"利用墙面空间收纳小件。"},
	{"kg":17,"hp":90,"roles":["储物"],"text":"利用墙面空间收纳小件。"},
	{"kg":10,"hp":85,"roles":["储物"],"text":"在手边保管随身用品。"},
	{"kg":13,"hp":80,"roles":["储物"],"text":"嵌在岛台侧面，独立收纳。"},
	{"kg":8,"hp":80,"roles":["烹饪"],"watts":720,"skill":.1,"heat":9.,"tags":["温度高"],"text":"组合食材，控制火候完成料理。"},
	{"kg":32,"hp":115,"roles":["储物","温度"],"watts":86,"tags":["低噪音"],"text":"通电开启后减缓食物腐败。"},
	{"kg":9,"hp":65,"roles":["其他"],"generate":125,"tags":["易碎"],"text":"接入电源后，在车顶发电。"},
	{"kg":15,"hp":90,"roles":["舒适"],"tags":["可展开"],"text":"在车外展开遮阳布。"},
	{"kg":5,"hp":120,"roles":["温度","控制"],"grade":2,"watts":32,"cool":8.,"start":25.,"stop":22.,"tags":["通风","低噪音"],"text":"随舱温自动启停。"},
	{"kg":1,"hp":45,"roles":["装饰"],"text":"装点车内或车外的墙面。"}
]

static func temperature_label(value):
	if value>=100:return "温度极高"
	if value>=70:return "温度很高"
	if value>=30:return "温度高"
	if value<=0:return "冰冷"
	return "偏凉" if value<15 else "常温"

static func surface(mode):
	if mode is Array:
		var names=[]
		for m in mode:names.append(SURFACES[m])
		return " / ".join(names)
	return SURFACES[mode]

static func card(room,k):
	var d=room.pieces[k]
	var spec=SPECS[k]
	var util=room.world.utility
	var state="完好"
	var tags=spec.get("tags",[]).duplicate()
	var running=d.on or (k==10 and !util.jobs.is_empty())
	var electric=spec.has("watts")
	if electric:state="未通电" if !util.powered(k) else "运行" if running else "待机"
	if k==13:state="已展开" if d.on else "已收起"
	if k==12:state="发电中" if util.cables.has(k) and d.pos.y>2.85 else "未发电"
	if k==4:state=room.reading()
	if !d.hp:state="已损坏"
	if room.wet(k):state+=" · 湿润"
	var rows=[" · ".join(spec.roles)+"    /    "+surface(spec.get("modes",room.MODE[k])),
		"%d kg     耐久 %d / %d     %s型箱"%[spec.kg,d.hp,spec.hp,room.Packing.SIZE_TEXT[room.Packing.SIZES[k]]]]
	if electric:rows.append("需要通电  ·  能耗 %d W"%spec.watts)
	if tags:rows.append(" · ".join(tags))
	rows.append(spec.text)
	rows.append("状态   "+state)
	return {"title":room.LABEL[k],"grade":room.QUALITY[d.grade],"tint":Color(COLORS[d.grade]),"rows":rows,"info":state,"mount":rows[0]}
