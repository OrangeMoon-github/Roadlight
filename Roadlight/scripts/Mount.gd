extends RefCounted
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
