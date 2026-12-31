extends Control
const UI=preload("res://scripts/RoadUI.gd")
## Full-screen world map overlay opened with M.
## Shows the v2 design map with an explicit X/Y km grid, cursor coordinates
## and the live player / RV position marker. Drag to pan, wheel to zoom.
const MAP_KM_W := 16.0
const MAP_KM_H := 10.0
# world -> map km: map_x = 7.95 + x/1000 ; map_y(north) = 7.0875 - z/1000
const MAP_OFFSET_X := 7.95
const MAP_OFFSET_Y := 7.0875
const INK=UI.INK
const DARK=UI.DEEP
const CREAM=UI.PAPER
const MUTED=UI.SUB
const AMBER=UI.GOLD
const TEAL=UI.MINT
const GRID_MINOR := Color(0.93, 0.97, 0.94, 0.20)
const GRID_MAJOR := Color(0.96, 0.88, 0.66, 0.55)

var live_plate=UI.new()
var cursor_plate=UI.new()
var world
var opened := false
var map_tex: Texture2D
var font: Font
var font_bold: Font
var zoom := 1.0
var pan := Vector2.ZERO
var map_area := Rect2(70, 86, 1140, 592)
var map_base_pos := Vector2.ZERO
var map_base_size := Vector2.ZERO
var cursor_valid := false
var cursor_screen := Vector2.ZERO
var cursor_km := Vector2.ZERO
var cursor_world := Vector3.ZERO
var cursor_in_map := false
var dragging := false
var drag_last := Vector2.ZERO
var drag_moved := 0.0

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)
	set_process_input(true)
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	map_tex = load("res://data/map/nz_south_map_ui.png")
	font=UI.TYPE
	font_bold=UI.TYPE
	for plate in [live_plate,cursor_plate]:
		add_child(plate)
		plate.strength=.78
	resized.connect(_on_resized)

func _on_resized():
	_layout()

func _layout():
	var W = size.x
	var H = size.y
	if W < 16.0 or H < 16.0:
		return
	# fixed viewport-like usable area: header 72, footer/axis 42, left axis 66, right 20
	map_area = Rect2(66.0, 82.0, W - 86.0, H - 82.0 - 40.0)
	var s = minf(map_area.size.x / 1760.0, map_area.size.y / 1100.0)
	map_base_size = Vector2(1760.0, 1100.0) * s
	map_base_pos = map_area.position + (map_area.size - map_base_size) * 0.5
	_clamp_pan()

func _clamp_pan():
	if zoom <= 1.001:
		pan = Vector2.ZERO
		return
	var sw = map_base_size.x * zoom
	var sh = map_base_size.y * zoom
	var min_x = minf(0.0, map_area.end.x - (map_base_pos.x + sw) - 16.0)
	var max_x = maxf(0.0, map_area.position.x - map_base_pos.x + 16.0)
	var min_y = minf(0.0, map_area.end.y - (map_base_pos.y + sh) - 16.0)
	var max_y = maxf(0.0, map_area.position.y - map_base_pos.y + 16.0)
	pan.x = clampf(pan.x, min_x, max_x)
	pan.y = clampf(pan.y, min_y, max_y)

func can_open() -> bool:
	if !world or !world.active or world.paused:
		return false
	var wc=world.get("combat")
	if wc!=null and wc.relay.active():return false
	var ex=world.get("expedition")
	if ex!=null and ex.active_run():return false
	if world.editor and world.editor.active:
		return false
	return true

func open():
	if opened or !can_open():
		return
	if world.tablet and world.tablet.opened:
		world.tablet.toggle(false)
	opened = true
	UI.window(self,true,.953)
	mouse_filter = Control.MOUSE_FILTER_STOP
	zoom = 1.0
	pan = Vector2.ZERO
	dragging = false
	cursor_valid = false
	cursor_in_map = false
	_layout()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	queue_redraw()

func close():
	if !opened:
		return
	opened = false
	live_plate.dismiss(true)
	cursor_plate.dismiss(true)
	UI.window(self,false,.953)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	dragging = false
	if world and world.active and !world.paused:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	queue_redraw()

func toggle():
	if opened:
		close()
	elif can_open():
		open()

func reset_view():
	zoom = 1.0
	pan = Vector2.ZERO
	queue_redraw()

func world_to_map_km(wx: float, wz: float) -> Vector2:
	return Vector2(MAP_OFFSET_X + wx / 1000.0, MAP_OFFSET_Y - wz / 1000.0)

func map_km_to_world(mx: float, my: float) -> Vector2:
	# returns world x,z
	return Vector2((mx - MAP_OFFSET_X) * 1000.0, (MAP_OFFSET_Y - my) * 1000.0)

func map_km_to_screen(mx: float, my: float) -> Vector2:
	var uv = Vector2(mx / MAP_KM_W, 1.0 - my / MAP_KM_H)
	return map_base_pos + pan + uv * map_base_size * zoom

func screen_to_map_km(pos: Vector2) -> Vector2:
	var uv = (pos - map_base_pos - pan) / (map_base_size * zoom)
	return Vector2(uv.x * MAP_KM_W, (1.0 - uv.y) * MAP_KM_H)

func _input(event):
	if event is InputEventKey:
		if event.pressed and !event.echo and event.keycode == KEY_M:
			if opened:
				close()
				get_viewport().set_input_as_handled()
			elif can_open():
				open()
				get_viewport().set_input_as_handled()
			return
		if !opened:
			return
		if event.pressed and !event.echo:
			match event.keycode:
				KEY_ESCAPE: close()
				KEY_R: reset_view()
				KEY_LEFT, KEY_A: pan.x += 64.0; _clamp_pan()
				KEY_RIGHT, KEY_D: pan.x -= 64.0; _clamp_pan()
				KEY_UP, KEY_W: pan.y += 64.0; _clamp_pan()
				KEY_DOWN, KEY_S: pan.y -= 64.0; _clamp_pan()
				KEY_EQUAL, KEY_KP_ADD, KEY_PAGEUP:
					_zoom_at(size * 0.5, 1.2)
				KEY_MINUS, KEY_KP_SUBTRACT, KEY_PAGEDOWN:
					_zoom_at(size * 0.5, 1.0 / 1.2)
			queue_redraw()
		get_viewport().set_input_as_handled()

func _gui_input(event):
	if !opened:
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_zoom_at(event.position, 1.18)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_zoom_at(event.position, 1.0 / 1.18)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				if event.double_click:
					reset_view()
				else:
					dragging = true
					drag_last = event.position
					drag_moved = 0.0
			else:
				dragging = false
			accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			reset_view()
			accept_event()
	elif event is InputEventMouseMotion:
		cursor_screen = event.position
		if dragging:
			var delta = event.position - drag_last
			drag_last = event.position
			drag_moved += absf(delta.x) + absf(delta.y)
			if zoom > 1.001:
				pan += delta
				_clamp_pan()
		_update_cursor(event.position)
		queue_redraw()

func _update_cursor(pos: Vector2):
	cursor_screen = pos
	var uv = (pos - map_base_pos - pan) / (map_base_size * zoom)
	cursor_in_map = uv.x >= 0.0 and uv.x <= 1.0 and uv.y >= 0.0 and uv.y <= 1.0
	cursor_valid = cursor_in_map
	if cursor_in_map:
		cursor_km = Vector2(uv.x * MAP_KM_W, (1.0 - uv.y) * MAP_KM_H)
		var wz = map_km_to_world(cursor_km.x, cursor_km.y)
		cursor_world = Vector3(wz.x, 0.0, wz.y)

func _zoom_at(screen_pos: Vector2, factor: float):
	if map_base_size.x <= 0.0:
		_layout()
	var nz = clampf(zoom * factor, 1.0, 4.5)
	if absf(nz - zoom) < 0.0001:
		return
	var before = screen_pos - map_base_pos - pan
	var base_pt = before / zoom
	zoom = nz
	pan = screen_pos - map_base_pos - base_pt * zoom
	_clamp_pan()
	_update_cursor(screen_pos)
	queue_redraw()

func _coordinates(km:Vector2,pos:Vector3):
	return ["地图坐标    X %.2f    Y %.2f km"%[km.x,km.y],"世界坐标    X %.0f    Z %.0f m"%[pos.x,pos.z]]

func _process(_dt):
	if !opened:return
	var mouse=get_local_mouse_position()
	if world and world.car:
		var me=world.players.get(world.multiplayer.get_unique_id())
		var walking=me!=null and !me.inside and !me.driving()
		var at=me.position if walking else world.car.global_position
		var km=world_to_map_km(at.x,at.z)
		var town=GameState.town_def(GameState.nearest_station(at))
		var lines=_coordinates(km,at)
		var distance=GameState.station_distance(at)
		var where=town.name+(" · 镇内" if distance<120. else " · %.1f km"%(distance/1000.))
		live_plate.under_pointer("live",Rect2(map_area.position+Vector2(14,14),Vector2(286,111)),
			{"title":where,"tag":"步行" if walking else "房车","tint":TEAL,"rows":lines},mouse)
	if cursor_in_map:
		cursor_plate.under_pointer("cursor",Rect2(Vector2(map_area.end.x-300.,map_area.position.y+14.),Vector2(286,111)),
			{"title":"光标坐标","tag":"定位","tint":AMBER,"rows":_coordinates(cursor_km,cursor_world)},mouse)
	else:cursor_plate.dismiss()
	queue_redraw()

# ---------------- drawing helpers ----------------
func _txt(pos: Vector2, text: String, fs: int, col: Color, bold := false, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0):
	var f = font_bold if bold else font
	draw_string(f, pos, text, align, width, fs, col)

func _txt_center(center: Vector2, text: String, fs: int, col: Color, bold := false):
	var f = font_bold if bold else font
	var sz = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs)
	draw_string(f, Vector2(center.x - sz.x * 0.5, center.y + sz.y * 0.34), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, col)

func _panel(rect: Rect2, bg: Color, border: Color, border_w := 1.5):
	var b=UI.style(bg,9,border)
	b.set_border_width_all(roundi(border_w))
	draw_style_box(b,rect)

func _draw_marker(pos: Vector2, yaw: float, col: Color, label: String, sub: String, emphasis := true):
	var dir = Vector2(-sin(yaw), -cos(yaw))
	if dir.length() < 0.001: dir = Vector2(0, -1)
	dir = dir.normalized()
	var perp = Vector2(-dir.y, dir.x)
	var r = 15.0 if emphasis else 9.0
	# pulse ring
	draw_arc(pos, r + 8.0, 0.0, TAU, 32, Color(col.r, col.g, col.b, 0.35), 2.0, true)
	draw_circle(pos, r + 3.0, Color(0.04, 0.08, 0.07, 0.9))
	draw_arc(pos, r + 3.0, 0.0, TAU, 32, Color(CREAM, 0.95), 2.0, true)
	var pts = PackedVector2Array([
		pos + dir * (r + 6.0),
		pos - dir * (r * 0.62) + perp * (r * 0.66),
		pos - dir * (r * 0.24),
		pos - dir * (r * 0.62) - perp * (r * 0.66),
	])
	draw_colored_polygon(pts, col)
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(INK, 0.95), 1.6, true)
	if emphasis and label != "":
		# label card near marker, kept inside map area
		var title_w = font_bold.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15).x
		var sub_w = font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12).x
		var w = maxf(title_w, sub_w) + 20.0
		var h = 43.0
		var lx = pos.x + 24.0
		var ly = pos.y - h - 8.0
		if lx + w > map_area.end.x - 8.0: lx = pos.x - w - 24.0
		if ly < map_area.position.y + 8.0: ly = pos.y + 20.0
		_panel(Rect2(Vector2(lx, ly), Vector2(w, h)), Color(0.055, 0.10, 0.09, 0.93), Color(col, 0.85))
		_txt(Vector2(lx + 10.0, ly + 18.0), label, 15, CREAM, true)
		_txt(Vector2(lx + 10.0, ly + 34.0), sub, 12, Color(col.lightened(0.25), 0.95))

func _draw():
	if !opened and !get_meta("exiting",false):
		return
	_layout()
	var W = size.x
	var H = size.y
	# dark backdrop
	draw_rect(Rect2(0, 0, W, H), Color(UI.DEEP,.975), true)
	# header
	draw_rect(Rect2(0, 0, W, 70), UI.INK, true)
	draw_line(Vector2(0, 70), Vector2(W, 70), Color(UI.MINT,.35), 2.0)
	draw_rect(Rect2(24, 18, 5, 36), AMBER, true)
	_txt(Vector2(42, 36), "世界地图  WORLD MAP", 25, CREAM, true)
	_txt(Vector2(42, 57), "南岛 · 湖岭  /  16.0 × 10.0 km 开放地图块", 14, AMBER)
	_txt(Vector2(W - 28, 31), "M / Esc 关闭    ·    拖拽平移    ·    滚轮缩放    ·    R 重置视图", 14, MUTED, false, HORIZONTAL_ALIGNMENT_RIGHT, 620.0)
	_txt(Vector2(W - 28, 54), "图中坐标：横轴 X km（西 → 东）  /  纵轴 Y km（南 → 北）", 13, Color(CREAM, 0.8), false, HORIZONTAL_ALIGNMENT_RIGHT, 620.0)
	# map area panel
	_panel(map_area, UI.INSET, Color(0.25, 0.38, 0.33, 0.9), 1.5)
	if map_tex:
		var R = Rect2(map_base_pos + pan, map_base_size * zoom)
		# draw only the visible clipped portion so zoom/pan never overflows the map area
		var C = R.intersection(map_area.grow(-1.0))
		if C.size.x > 0.0 and C.size.y > 0.0:
			var tex_size = Vector2(map_tex.get_width(), map_tex.get_height())
			var src = Rect2((C.position - R.position) / R.size * tex_size, C.size / R.size * tex_size)
			draw_texture_rect_region(map_tex, C, src)
			# coordinate grid lines clipped to the visible map image
			for i in range(0, 17):
				var xk = float(i)
				var sx = map_base_pos.x + pan.x + (xk / MAP_KM_W) * map_base_size.x * zoom
				if sx < map_area.position.x - 1.0 or sx > map_area.end.x + 1.0:
					continue
				var major = i % 5 == 0
				draw_line(Vector2(sx, C.position.y), Vector2(sx, C.end.y), GRID_MAJOR if major else GRID_MINOR, 2.0 if major else 1.0)
				# bottom axis tick + label
				draw_line(Vector2(sx, map_area.end.y), Vector2(sx, map_area.end.y + 5.0), Color(CREAM, 0.85), 1.5)
				_txt_center(Vector2(sx, map_area.end.y + 16.0), str(i), 12, CREAM if major else MUTED, major)
			for i in range(0, 11):
				var yk = float(i)
				var sy = map_base_pos.y + pan.y + (1.0 - yk / MAP_KM_H) * map_base_size.y * zoom
				if sy < map_area.position.y - 1.0 or sy > map_area.end.y + 1.0:
					continue
				var major_y = i % 5 == 0
				draw_line(Vector2(C.position.x, sy), Vector2(C.end.x, sy), GRID_MAJOR if major_y else GRID_MINOR, 2.0 if major_y else 1.0)
				draw_line(Vector2(map_area.position.x - 5.0, sy), Vector2(map_area.position.x, sy), Color(CREAM, 0.85), 1.5)
				_txt(Vector2(map_area.position.x - 30.0, sy + 4.0), str(i), 12, CREAM if major_y else MUTED, major_y, HORIZONTAL_ALIGNMENT_RIGHT, 24.0)
	# axis titles (both on the footer band, away from the header)
	_txt(Vector2(map_area.position.x + 8.0, map_area.end.y + 33.0), "纵轴 Y / km  ↑ 北", 13, AMBER, true)
	_txt(Vector2(map_area.end.x - 240.0, map_area.end.y + 33.0), "横轴 X / km  （西 → 东）", 13, AMBER, true, HORIZONTAL_ALIGNMENT_RIGHT, 236.0)
	# cursor crosshair inside map
	if cursor_in_map:
		var cx = cursor_screen.x
		var cy = cursor_screen.y
		var mrect = Rect2(map_base_pos + pan, map_base_size * zoom).intersection(map_area)
		draw_dashed_line(Vector2(cx, mrect.position.y), Vector2(cx, mrect.end.y), Color(AMBER, 0.45), 1.0, 8.0)
		draw_dashed_line(Vector2(mrect.position.x, cy), Vector2(mrect.end.x, cy), Color(AMBER, 0.45), 1.0, 8.0)
		draw_arc(Vector2(cx, cy), 7.0, 0.0, TAU, 20, Color(CREAM, 0.95), 1.5, true)
		draw_line(Vector2(cx - 12.0, cy), Vector2(cx + 12.0, cy), Color(CREAM, 0.9), 1.2)
		draw_line(Vector2(cx, cy - 12.0), Vector2(cx, cy + 12.0), Color(CREAM, 0.9), 1.2)
	# live position marker(s)
	if world and world.car:
		var me = null
		if world.players.has(world.multiplayer.get_unique_id()):
			me = world.players[world.multiplayer.get_unique_id()]
		var car = world.car
		var walking = me != null and !me.inside and !me.driving()
		var active_pos: Vector3 = car.global_position
		var active_yaw: float = car.rotation.y
		var label = "房车 · 当前位置"
		if walking:
			active_pos = me.position
			active_yaw = me.rotation.y
			label = "步行 · 当前位置"
		var km = world_to_map_km(active_pos.x, active_pos.z)
		var mpos = map_base_pos + pan + Vector2(km.x / MAP_KM_W, 1.0 - km.y / MAP_KM_H) * map_base_size * zoom
		# clamp indicator to map area if zoomed away
		if walking:
			var ckm = world_to_map_km(car.global_position.x, car.global_position.z)
			var cpos = map_base_pos + pan + Vector2(ckm.x / MAP_KM_W, 1.0 - ckm.y / MAP_KM_H) * map_base_size * zoom
			_draw_marker(cpos, car.rotation.y, Color("d9c7a2"), "", "", false)
		var nearest_idx = GameState.nearest_station(active_pos)
		var town = GameState.town_def(nearest_idx)
		var dist = GameState.station_distance(active_pos)
		var where = town.name + ("（镇内）" if dist < 120.0 else " 外 %.1f km" % (dist / 1000.0))
		_draw_marker(mpos, active_yaw, AMBER if walking else TEAL, label, "%s  ·  X %.2f  Y %.2f km" % [where, km.x, km.y], true)
	if !cursor_in_map:
		# footer hint between axis titles (only when not hovering the map)
		_txt_center(Vector2(size.x * 0.5, map_area.end.y + 29.0), "将鼠标移到地图上查看坐标  ·  坐标原点 (0,0) 在地图西南角", 12, MUTED)
	# zoom readout bottom-right inside map
	var zrect = Rect2(Vector2(map_area.end.x - 170.0, map_area.end.y - 40.0), Vector2(156, 28))
	_panel(zrect, Color(INK,.95), Color(TEAL,.36))
	_txt(zrect.position + Vector2(10, 19), "缩放 %.1f×   ·   1 格 = 1 km" % zoom, 12, CREAM)
