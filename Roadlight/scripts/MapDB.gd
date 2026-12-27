extends RefCounted
## Seamless world-map blocks unlocked by story progression (Witcher-style).
## The world itself is one continuous drivable space; each map id describes a
## region/biome with its own environment builder and story unlock gate.
const ORDER=["nz_south","nz_north","nz_fiord"]
const MAPS={
	"nz_south":{
		"id":"nz_south","name":"新西兰 · 南岛湖岭","short":"南岛湖岭",
		"subtitle":"Aotearoa · Southern Lakes","biome":"冰川湖 / 雪山 / 金色草甸 / 原生林",
		"unlocked_by":"序章 · 初始开放","unlock_after":"",
		"desc":"南岛内陆的冰川湖与南阿尔卑斯山麓：绿松石色湖水、雪山、草甸与山毛榉林，16×10 km 无缝开放地图块：南阿尔卑斯雪岭、瓦卡湖/冰川湖/雾湖、金色草甸盆地、南岸牧场与三座细节城镇；房车基地+步行步道探索，支线可驶离公路越野。"
	},
	"nz_north":{
		"id":"nz_north","name":"新西兰 · 北岛火山地热","short":"北岛火山",
		"subtitle":"Aotearoa · Central Plateau","biome":"火山高原 / 地热喷泉 / 雨林",
		"unlocked_by":"完成「南岛湖岭」主线","unlock_after":"nz_south",
		"desc":"北岛火山高原与地热河谷——尚未开放。"
	},
	"nz_fiord":{
		"id":"nz_fiord","name":"新西兰 · 峡湾秘境","short":"峡湾秘境",
		"subtitle":"Aotearoa · Fiordland","biome":"峡湾 / 瀑布 / 雨林",
		"unlocked_by":"完成「北岛火山」主线","unlock_after":"nz_north",
		"desc":"西南峡湾的峭壁与瀑布走廊——尚未开放。"
	}
}
static func map_def(id:String) -> Dictionary:
	return MAPS.get(id,{})
static func first_map() -> String:
	return ORDER[0]
static func order() -> Array:
	return ORDER.duplicate()
static func title(id:String) -> String:
	return str(map_def(id).get("name",id))
static func short_title(id:String) -> String:
	return str(map_def(id).get("short",title(id)))
