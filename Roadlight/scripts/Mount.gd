extends RefCounted
const FLANK=AABB(Vector3(-1.55,.67,-1.23),Vector3(3.10,2.12,6.69))
const FUEL=AABB(Vector3(1.39,.54,1.19),Vector3(1.23,1.49,1.14))

# Build a wall from a rectangle with real openings. Local coordinates are
# width along Z for the flanks and along X for the rear.
static func face(origin,size,axis):
	var extent=Vector3(size.x,size.y,.12) if axis==2 else Vector3(.12,size.y,size.x)
	return AABB(origin-extent*.5,extent)

static func clear(box,obstacles,padding=0.):
	for obstacle in obstacles:
		if box.grow(padding).intersects(obstacle):return false
	return true

# The same rectangle subtraction is used by the coach skin and furniture faces.
static func subtract(rect,openings):
	var pieces=[rect]
	for hole in openings:
		var next=[]
		for region in pieces:
			var overlap=region.intersection(hole)
			if !overlap.has_area():
				next.append(region)
				continue
			var a=region.position
			var b=region.end
			var x=overlap.position
			var y=overlap.end
			for part in [Rect2(a.x,a.y,x.x-a.x,b.y-a.y),Rect2(y.x,a.y,b.x-y.x,b.y-a.y),Rect2(x.x,a.y,y.x-x.x,x.y-a.y),Rect2(x.x,y.y,y.x-x.x,b.y-y.y)]:
				if part.size.x>.001 and part.size.y>.001:next.append(part)
		pieces=next
	return pieces

static func supported(base,box,normal):
	for axis in 3:
		if axis==normal:continue
		if box.position[axis]<base.position[axis]-.002 or box.end[axis]>base.end[axis]+.002:return false
	return true

static func cast(a,ray,axis,value):
	if absf(ray[axis])<.001:return null
	var t=(value-a[axis])/ray[axis]
	return a+ray*t if t>0 and t<4.5 else null

# Assist hand aiming at flush edges without quantizing available space.
static func align(base,box,axis,tolerance=.105):
	var shift=Vector3.ZERO
	for i in 3:
		if axis==i or box.size[i]>base.size[i]+.001:continue
		var room=maxf(0.,base.size[i]-box.size[i])*.5
		var delta=box.get_center()[i]-base.get_center()[i]
		var correction=clampf(delta,-room,room)-delta
		if absf(correction)<tolerance:shift[i]=correction
	return shift

static func axis(side):
	return 1 if !side else 2 if abs(side)==2 else 0
