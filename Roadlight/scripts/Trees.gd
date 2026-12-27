extends RefCounted
## Procedural trees: curved, tapered limbs with a root flare, and leaf cards
## that carry a canopy-shaped shading normal. Each species is built once and
## instanced; the far version reuses the same skeleton with fewer sides and
## fewer, larger cards.
const UP := Vector3.UP

static func limb(st: SurfaceTool, pts: Array, radii: Array, sides: int, flare: bool, base: int) -> int:
	# A tube along pts. UV.x wraps the limb, UV.y is the distance along it, so
	# the bark pattern keeps its scale on every branch.
	var rings := pts.size()
	var ref := Vector3.RIGHT
	var frames := []
	for i in rings:
		var a: Vector3 = pts[maxi(i - 1, 0)]
		var b: Vector3 = pts[mini(i + 1, rings - 1)]
		var t := (b - a).normalized()
		ref = ref - t * ref.dot(t)
		if ref.length() < 0.01:
			ref = t.cross(Vector3.FORWARD)
		ref = ref.normalized()
		frames.append([ref, t.cross(ref).normalized()])
	var v := 0.0
	var stride := sides + 1
	for i in rings:
		if i > 0:
			v += (pts[i] - pts[i - 1]).length()
		var n: Vector3 = frames[i][0]
		var bn: Vector3 = frames[i][1]
		var r: float = radii[i]
		for j in stride:
			var ang := TAU * j / sides
			var d := n * cos(ang) + bn * sin(ang)
			# Root flare: the foot of the trunk swells and grows buttresses.
			var rr := r
			if flare and i < 2:
				rr = r * (1.0 + 0.55 * (1.0 - i * 0.5) * (1.0 + 0.28 * cos(ang * 5.0)))
			st.set_normal(d)
			st.set_uv(Vector2(float(j) / sides, v))
			st.add_vertex(pts[i] + d * rr)
	for i in rings - 1:
		for j in sides:
			var a := base + i * stride + j
			var b := a + stride
			for q in [a, b, a + 1, a + 1, b, b + 1]:
				st.add_index(q)
	return rings * stride

static func grow(rng: RandomNumberGenerator, limbs: Array, tips: Array, p: Vector3, dir: Vector3, length: float, radius: float, depth: int, c: Dictionary) -> void:
	# One limb: a wandering, tapering path, then children along its upper part.
	var segs: int = c.segs[depth]
	var pts := [p]
	var radii := [radius]
	var d := dir
	var q := p
	var sl := length / segs
	for i in segs:
		d = (d + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * c.wander[depth] + UP * c.lift[depth]).normalized()
		q += d * sl
		pts.append(q)
		radii.append(radius * (1.0 - c.taper[depth] * (i + 1) / segs))
	limbs.append([pts, radii, c.sides[depth], depth])
	tips.append([q, d])
	if depth >= c.depth:
		tips.append([pts[segs - 1], d])
		return
	var n: int = c.kids[depth]
	for k in n:
		var t := lerpf(c.spawn[depth], 1.0, (k + rng.randf()) / n)
		var f := t * segs
		var i0 := mini(int(f), segs - 1)
		var base: Vector3 = pts[i0].lerp(pts[i0 + 1], f - i0)
		var r0: float = lerpf(radii[i0], radii[i0 + 1], f - i0) * c.ratio[depth]
		var axis := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		var cd := d.rotated(axis, rng.randf_range(c.spread[depth], c.spread[depth] * 1.6))
		cd = (cd + UP * c.up[depth]).normalized()
		grow(rng, limbs, tips, base, cd, length * c.shrink[depth] * rng.randf_range(0.85, 1.1), r0, depth + 1, c)

static func cards(rng: RandomNumberGenerator, st: SurfaceTool, tips: Array, center: Vector3, size: float, per: int, stride: int, axial: bool) -> void:
	# Leaf cards around the twig tips. They face outward from the crown, and
	# carry a normal that is mostly the canopy sphere, so the crown lights as
	# one mass. Vertex colour is occlusion times a per-card tone.
	var reach := 0.0
	for tip in tips:
		reach = maxf(reach, (tip[0] - center).length())
	var o := 0
	for ti in tips.size():
		if ti % stride != 0:
			continue
		var p: Vector3 = tips[ti][0]
		for k in per:
			var c := p + Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.5, 0.9), rng.randf_range(-1, 1)) * size * 0.42
			var hub := Vector3(center.x, c.y, center.z) if axial else center
			var out := c - hub
			if axial:
				out.y += size * 0.3
			else:
				out.y = out.y * 0.8 + size * 0.35
			out = (out.normalized() + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.5).normalized()
			var a := out.cross(UP)
			if a.length() < 0.05:
				a = out.cross(Vector3.RIGHT)
			a = a.normalized().rotated(out, rng.randf() * TAU)
			var b := out.cross(a)
			var hs := size * rng.randf_range(0.42, 0.62)
			var sn := ((c - hub).normalized() * 0.7 + out * 0.2 + UP * 0.3).normalized()
			var inner := clampf((c - center).length() / reach, 0.0, 1.0)
			var ao := lerpf(0.5, 1.0, inner) * lerpf(0.78, 1.0, clampf((c.y - center.y) / reach * 0.8 + 0.5, 0.0, 1.0))
			var tone := Color(ao * rng.randf_range(0.84, 1.0), ao * rng.randf_range(0.9, 1.0), ao * rng.randf_range(0.78, 1.0))
			var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
			if rng.randf() < 0.5:
				uvs = [Vector2(1, 0), Vector2(0, 0), Vector2(0, 1), Vector2(1, 1)]
			var corners := [c - a * hs - b * hs, c + a * hs - b * hs, c + a * hs + b * hs, c - a * hs + b * hs]
			for vi in 4:
				st.set_normal(sn)
				st.set_color(tone)
				st.set_uv(uvs[vi])
				st.add_vertex(corners[vi])
			for q in [0, 1, 2, 0, 2, 3]:
				st.add_index(o + q)
			o += 4

static func build(seed_: int, c: Dictionary, bark: Material, leaf: Material) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var limbs := []
	var tips := []
	grow(rng, limbs, tips, Vector3.ZERO, UP, c.length, c.radius, 0, c)
	var center := Vector3.ZERO
	for tip in tips:
		center += tip[0]
	center /= tips.size()
	var woods := []
	var crowns := []
	for lod in 2:
		var w := SurfaceTool.new()
		w.begin(Mesh.PRIMITIVE_TRIANGLES)
		var base := 0
		for l in limbs:
			if lod == 0:
				base += limb(w, l[0], l[1], l[2], l[3] == 0, base)
			elif l[3] <= 1:
				base += limb(w, l[0], l[1], 5 if l[3] == 0 else 4, l[3] == 0, base)
		var wood := w.commit()
		wood.surface_set_material(0, bark)
		woods.append(wood)
		var f := SurfaceTool.new()
		f.begin(Mesh.PRIMITIVE_TRIANGLES)
		cards(rng, f, tips, center, c.card * (1.0 if lod == 0 else 2.6), c.cards if lod == 0 else 1, 1 if lod == 0 else 2, false)
		var crown := f.commit()
		crown.surface_set_material(0, leaf)
		crowns.append(crown)
	return [woods[0], woods[1], crowns[0], crowns[1]]

static func broadleaf(seed_: int, bark: Material, leaf: Material) -> Array:
	var c := {
		"depth": 3, "segs": [6, 4, 3, 2], "sides": [10, 7, 5, 4], "taper": [0.45, 0.6, 0.65, 0.7],
		"wander": [0.07, 0.2, 0.28, 0.34], "lift": [0.2, 0.14, 0.06, 0.0], "kids": [5, 3, 3],
		"spawn": [0.5, 0.4, 0.35], "ratio": [0.55, 0.6, 0.55], "spread": [0.6, 0.5, 0.5], "up": [0.15, 0.1, 0.05],
		"shrink": [0.64, 0.62, 0.55], "length": 3.6, "radius": 0.26, "card": 1.15, "cards": 4
	}
	return build(seed_, c, bark, leaf)

static func cypress(bark: Material, leaf: Material) -> Array:
	# A straight tapering trunk wrapped in short upward branches on a conical
	# spiral: the dense column of an Italian cypress.
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var limbs := []
	var tips := []
	var pts := []
	var radii := []
	for i in 7:
		var t := i / 6.0
		pts.append(Vector3(0.06 * sin(t * 3.0), -0.2 + 6.5 * t, 0.0))
		radii.append(lerpf(0.24, 0.03, pow(t, 0.8)))
	limbs.append([pts, radii, 8, 0])
	for i in 40:
		var t := i / 39.0
		var h := lerpf(0.9, 6.4, t)
		var r := 0.9 * pow(1.0 - t, 0.7) * smoothstep(0.0, 0.18, t) + 0.05
		var ang := i * 2.39996
		var base := Vector3(0, h - 0.55, 0)
		var tip := Vector3(cos(ang) * r, h, sin(ang) * r)
		var dir := (tip - base).normalized()
		limbs.append([[base, base.lerp(tip, 0.55) + UP * 0.08, tip], [0.05, 0.035, 0.012], 4, 3])
		tips.append([tip, dir])
		tips.append([base.lerp(tip, 0.55), dir])
	var center := Vector3(0, 3.6, 0)
	var woods := []
	var crowns := []
	for lod in 2:
		var w := SurfaceTool.new()
		w.begin(Mesh.PRIMITIVE_TRIANGLES)
		var base := limb(w, limbs[0][0], limbs[0][1], 8 if lod == 0 else 5, true, 0)
		if lod == 0:
			for k in range(1, limbs.size()):
				base += limb(w, limbs[k][0], limbs[k][1], 4, false, base)
		var wood := w.commit()
		wood.surface_set_material(0, bark)
		woods.append(wood)
		var f := SurfaceTool.new()
		f.begin(Mesh.PRIMITIVE_TRIANGLES)
		cards(rng, f, tips, center, 0.85 * (1.0 if lod == 0 else 2.4), 2 if lod == 0 else 1, 1 if lod == 0 else 2, true)
		var crown := f.commit()
		crown.surface_set_material(0, leaf)
		crowns.append(crown)
	return [woods[0], woods[1], crowns[0], crowns[1]]

static func _leaf(img: Image, base: Vector2, ang: float, length: float, width: float, hue: float) -> void:
	var n := img.get_width()
	var dir := Vector2(cos(ang), sin(ang))
	var nrm := Vector2(-dir.y, dir.x)
	var mid := base + dir * (length * 0.5)
	var hx := int(absf(dir.x) * length * 0.5 + absf(nrm.x) * width * 0.5) + 2
	var hy := int(absf(dir.y) * length * 0.5 + absf(nrm.y) * width * 0.5) + 2
	var col := Color(0.72 + 0.16 * hue, 0.82 + 0.08 * hue, 0.52 + 0.12 * (1.0 - hue), 1.0)
	for y in range(maxi(int(mid.y) - hy, 0), mini(int(mid.y) + hy + 1, n)):
		for x in range(maxi(int(mid.x) - hx, 0), mini(int(mid.x) + hx + 1, n)):
			var d := Vector2(x + 0.5, y + 0.5) - base
			var u := d.dot(dir) / length
			if u <= 0.0 or u >= 1.0:
				continue
			var v := absf(d.dot(nrm))
			var w := width * 0.5 * pow(sin(PI * pow(u, 0.75)), 0.9)
			var edge := w - v
			if edge <= 0.0:
				continue
			var c := col.lerp(Color(0.96, 0.97, 0.8, 1.0), clampf(1.0 - v / 1.5, 0.0, 1.0) * 0.55)
			c = c.darkened(0.2 * v / maxf(w, 0.01))
			c.a = clampf(edge / 1.5, 0.0, 1.0)
			img.set_pixel(x, y, c)

static func leaf_texture() -> ImageTexture:
	# Five twigs fan from the foot of the card, each with alternating leaves.
	# The colour is a light detail map: the instance tint supplies the hue.
	var n := 256
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.78, 0.84, 0.6, 0.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var foot := Vector2(n * 0.5, n * 0.98)
	for twig in 5:
		var ta := -PI * 0.5 + (twig - 2) * 0.42 + rng.randf_range(-0.1, 0.1)
		var td := Vector2(cos(ta), sin(ta))
		var tl := n * (0.86 if twig == 2 else rng.randf_range(0.6, 0.78))
		var steps := int(tl)
		for s in steps + 1:
			var q := foot + td * (tl * s / float(steps))
			var px := int(q.x)
			var py := int(q.y)
			if px > 1 and px < n - 2 and py > 1 and py < n - 2:
				for dx in [-1, 0, 1]:
					for dy in [-1, 0, 1]:
						img.set_pixel(px + dx, py + dy, Color(0.5, 0.42, 0.3, 1.0))
		for i in 8:
			var t := 0.2 + 0.8 * i / 7.0
			var side := 1.0 if i % 2 == 0 else -1.0
			var la := ta + side * rng.randf_range(0.6, 1.1) * (1.0 - 0.3 * t)
			var ll := rng.randf_range(30.0, 44.0) * (1.0 - 0.25 * t)
			_leaf(img, foot + td * (tl * t), la, ll, ll * rng.randf_range(0.36, 0.48), rng.randf())
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
