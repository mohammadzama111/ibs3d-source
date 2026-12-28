class_name MeshBuilder
extends RefCounted





var _st: SurfaceTool
var _started: = false


func begin() -> void :
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_started = true


func commit(material: Material) -> ArrayMesh:
	if not _started:
		begin()
	var mesh: = _st.commit()
	if mesh and material and mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, material)
	return mesh


func _v(p: Vector3, n: Vector3, uv: = Vector2.ZERO) -> void :
	_st.set_normal(n)
	_st.set_uv(uv)
	_st.add_vertex(p)


func tri(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void :
	_v(a, na)
	_v(b, nb)
	_v(c, nc)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void :
	tri(a, b, c, n, n, n)
	tri(a, c, d, n, n, n)


func quad_n(a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3) -> void :
	tri(a, b, c, na, nb, nc)
	tri(a, c, d, na, nc, nd)



func tube(a: Vector3, b: Vector3, r0: float, r1: float, segs: = 10, caps: = true) -> void :
	var axis: = (b - a)
	if axis.length() < 0.0001:
		return
	var dir: = axis.normalized()
	var up: = Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var t1: = dir.cross(up).normalized()
	var t2: = dir.cross(t1).normalized()
	for i in range(segs):
		var a0: = TAU * float(i) / float(segs)
		var a1: = TAU * float(i + 1) / float(segs)
		var n0: = (t1 * cos(a0) + t2 * sin(a0))
		var n1: = (t1 * cos(a1) + t2 * sin(a1))
		var p0: = a + n0 * r0
		var p1: = a + n1 * r0
		var p2: = b + n1 * r1
		var p3: = b + n0 * r1
		quad_n(p0, p1, p2, p3, n0, n1, n1, n0)
		if caps:
			_v(a, - dir)
			_v(p1, - dir)
			_v(p0, - dir)
			_v(b, dir)
			_v(p3, dir)
			_v(p2, dir)




func loft(sections: Array, cap_start: = true, cap_end: = true) -> void :
	if sections.size() < 2:
		return
	var rings: Array = sections
	for s in range(rings.size() - 1):
		var r0: Array = rings[s]
		var r1: Array = rings[s + 1]
		var count: int = r0.size()
		if count < 2:
			continue
		var centre0: = Vector3.ZERO
		var centre1: = Vector3.ZERO
		for p in r0:
			centre0 += p
		centre0 /= float(count)
		for p in r1:
			centre1 += p
		centre1 /= float(count)
		for i in range(count):
			var j: = (i + 1) % count
			var a: Vector3 = r0[i]
			var b: Vector3 = r0[j]
			var c: Vector3 = r1[j]
			var d: Vector3 = r1[i]
			var na: = (a - centre0).normalized()
			var nb: = (b - centre0).normalized()
			var nc: = (c - centre1).normalized()
			var nd: = (d - centre1).normalized()
			quad_n(a, b, c, d, na, nb, nc, nd)
	if cap_start:
		_cap_ring(rings[0], -1.0)
	if cap_end:
		_cap_ring(rings[rings.size() - 1], 1.0)


func _cap_ring(ring: Array, dir_sign: float) -> void :
	var centre: = Vector3.ZERO
	for p in ring:
		centre += p
	centre /= float(ring.size())

	var n: Vector3 = (ring[1] - ring[0]).cross(ring[ring.size() - 1] - ring[0]).normalized()
	if n.length() < 0.001:
		n = Vector3.UP
	n *= dir_sign
	for i in range(ring.size()):
		var j: = (i + 1) % ring.size()
		tri(centre, ring[i], ring[j], n, n, n)


func box(centre: Vector3, size: Vector3, basis: = Basis.IDENTITY) -> void :
	var h: = size * 0.5
	var corners: = [
		centre + basis * Vector3( - h.x, - h.y, - h.z), 
		centre + basis * Vector3(h.x, - h.y, - h.z), 
		centre + basis * Vector3(h.x, h.y, - h.z), 
		centre + basis * Vector3( - h.x, h.y, - h.z), 
		centre + basis * Vector3( - h.x, - h.y, h.z), 
		centre + basis * Vector3(h.x, - h.y, h.z), 
		centre + basis * Vector3(h.x, h.y, h.z), 
		centre + basis * Vector3( - h.x, h.y, h.z), 
	]
	var nx: = basis * Vector3.RIGHT
	var ny: = basis * Vector3.UP
	var nz: = basis * Vector3.BACK
	# Godot draws clockwise-wound triangles as front faces. These six quads used to be passed
	# anticlockwise, so every box in the game was drawn inside-out: what you saw was the far inner
	# wall with an inward normal. A box still looked like a box, but it was lit from the wrong side
	# and thin or overlapping boxes leaked light - the light panel on the traffic car's cabin came
	# from that. quad_out reverses the vertex order so the faces point outwards.
	quad_out(corners[4], corners[5], corners[6], corners[7], nz)
	quad_out(corners[1], corners[0], corners[3], corners[2], - nz)
	quad_out(corners[5], corners[1], corners[2], corners[6], nx)
	quad_out(corners[0], corners[4], corners[7], corners[3], - nx)
	quad_out(corners[3], corners[7], corners[6], corners[2], ny)
	quad_out(corners[0], corners[1], corners[5], corners[4], - ny)


func quad_out(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void :
	# IBS_OLDWIND=1 restores the old inward winding, so an A/B frame can be taken of the same view
	if OS.get_environment("IBS_OLDWIND") == "1":
		quad(a, b, c, d, n)
	else:
		quad(a, d, c, b, n)


func sphere(centre: Vector3, radius: float, segs: = 12, rings: = 8, scale: = Vector3.ONE) -> void :
	for r in range(rings):
		var v0: = float(r) / float(rings)
		var v1: = float(r + 1) / float(rings)
		var phi0: = PI * v0
		var phi1: = PI * v1
		for s in range(segs):
			var u0: = TAU * float(s) / float(segs)
			var u1: = TAU * float(s + 1) / float(segs)
			var p00: = centre + Vector3(sin(phi0) * cos(u0), cos(phi0), sin(phi0) * sin(u0)) * radius * scale
			var p01: = centre + Vector3(sin(phi0) * cos(u1), cos(phi0), sin(phi0) * sin(u1)) * radius * scale
			var p10: = centre + Vector3(sin(phi1) * cos(u0), cos(phi1), sin(phi1) * sin(u0)) * radius * scale
			var p11: = centre + Vector3(sin(phi1) * cos(u1), cos(phi1), sin(phi1) * sin(u1)) * radius * scale
			var n00: = (p00 - centre).normalized()
			var n01: = (p01 - centre).normalized()
			var n10: = (p10 - centre).normalized()
			var n11: = (p11 - centre).normalized()
			quad_n(p00, p01, p11, p10, n00, n01, n11, n10)




func torus(centre: Vector3, axis: Vector3, big_r: float, small_r: float, segs: = 20, rings: = 8) -> void :
	var ax: = axis.normalized()
	var up: = Vector3.UP if absf(ax.dot(Vector3.UP)) < 0.95 else Vector3.BACK
	var t1: = ax.cross(up).normalized()
	var t2: = ax.cross(t1).normalized()
	for i in range(segs):
		var a0: = TAU * float(i) / float(segs)
		var a1: = TAU * float(i + 1) / float(segs)
		var c0: = centre + (t1 * cos(a0) + t2 * sin(a0)) * big_r
		var c1: = centre + (t1 * cos(a1) + t2 * sin(a1)) * big_r
		for j in range(rings):
			var b0: = TAU * float(j) / float(rings)
			var b1: = TAU * float(j + 1) / float(rings)
			var n00: = (t1 * cos(a0) + t2 * sin(a0)) * cos(b0) + ax * sin(b0)
			var n01: = (t1 * cos(a0) + t2 * sin(a0)) * cos(b1) + ax * sin(b1)
			var n10: = (t1 * cos(a1) + t2 * sin(a1)) * cos(b0) + ax * sin(b0)
			var n11: = (t1 * cos(a1) + t2 * sin(a1)) * cos(b1) + ax * sin(b1)
			quad_n(c0 + n00 * small_r, c0 + n01 * small_r, c1 + n11 * small_r, c1 + n10 * small_r, n00, n01, n11, n10)



func disc(centre: Vector3, axis: Vector3, radius: float, segs: = 16) -> void :
	var ax: = axis.normalized()
	var up: = Vector3.UP if absf(ax.dot(Vector3.UP)) < 0.95 else Vector3.BACK
	var t1: = ax.cross(up).normalized()
	var t2: = ax.cross(t1).normalized()
	for i in range(segs):
		var a0: = TAU * float(i) / float(segs)
		var a1: = TAU * float(i + 1) / float(segs)
		var p0: = centre + (t1 * cos(a0) + t2 * sin(a0)) * radius
		var p1: = centre + (t1 * cos(a1) + t2 * sin(a1)) * radius
		tri(centre, p0, p1, ax, ax, ax)



func arc_tube(centre: Vector3, axis: Vector3, big_r: float, small_r: float, from_deg: float, to_deg: float, segs: = 12, rings: = 6) -> void :
	var ax: = axis.normalized()
	var up: = Vector3.UP if absf(ax.dot(Vector3.UP)) < 0.95 else Vector3.BACK
	var t1: = ax.cross(up).normalized()
	var t2: = ax.cross(t1).normalized()
	for i in range(segs):
		var a0: = deg_to_rad(lerpf(from_deg, to_deg, float(i) / float(segs)))
		var a1: = deg_to_rad(lerpf(from_deg, to_deg, float(i + 1) / float(segs)))
		var d0: = t1 * cos(a0) + t2 * sin(a0)
		var d1: = t1 * cos(a1) + t2 * sin(a1)
		var c0: = centre + d0 * big_r
		var c1: = centre + d1 * big_r
		for j in range(rings):
			var b0: = TAU * float(j) / float(rings)
			var b1: = TAU * float(j + 1) / float(rings)
			var n00: = d0 * cos(b0) + ax * sin(b0)
			var n01: = d0 * cos(b1) + ax * sin(b1)
			var n10: = d1 * cos(b0) + ax * sin(b0)
			var n11: = d1 * cos(b1) + ax * sin(b1)
			quad_n(c0 + n00 * small_r, c0 + n01 * small_r, c1 + n11 * small_r, c1 + n10 * small_r, n00, n01, n11, n10)



static func ellipse_ring(centre: Vector3, rx: float, ry: float, count: = 12, squareness: = 0.0) -> Array:
	var pts: Array = []
	for i in range(count):
		var a: = TAU * float(i) / float(count)
		var x: = cos(a)
		var y: = sin(a)
		if squareness > 0.0:
			x = lerpf(x, signf(x) * pow(absf(x), 0.55), squareness)
			y = lerpf(y, signf(y) * pow(absf(y), 0.55), squareness)
		pts.append(centre + Vector3(x * rx, y * ry, 0.0))
	return pts


func tri_out(a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void :
	if OS.get_environment("IBS_OLDWIND") == "1":
		quad(a, b, c, c, n)
	else:
		quad(a, c, b, b, n)


func box_chamfer(centre: Vector3, size: Vector3, cut: float) -> void :
	# A box with its four vertical corners cut at 45 degrees, so a car body does not end in four
	# razor edges. Same face order and winding convention as box().
	var hx: = size.x * 0.5
	var hy: = size.y * 0.5
	var hz: = size.z * 0.5
	var c: = minf(cut, minf(hx, hz) * 0.45)
	var ring: Array[Vector2] = [
		Vector2( - hx + c, - hz), Vector2(hx - c, - hz), Vector2(hx, - hz + c), Vector2(hx, hz - c), 
		Vector2(hx - c, hz), Vector2( - hx + c, hz), Vector2( - hx, hz - c), Vector2( - hx, - hz + c), 
	]
	var bot: Array = []
	var top: Array = []
	for p2: Vector2 in ring:
		bot.append(centre + Vector3(p2.x, - hy, p2.y))
		top.append(centre + Vector3(p2.x, hy, p2.y))
	var n: = ring.size()
	for i in range(n):
		var j: = (i + 1) % n
		var mid: Vector2 = (ring[i] + ring[j]) * 0.5
		var dir: Vector2 = (ring[j] - ring[i]).normalized()
		var out: = Vector3(dir.y, 0.0, - dir.x)
		if out.dot(Vector3(mid.x, 0.0, mid.y)) < 0.0:
			out = - out
		quad_out(bot[j], bot[i], top[i], top[j], out)
	for i in range(n):
		var j: = (i + 1) % n
		tri_out(centre + Vector3(0, hy, 0), top[j], top[i], Vector3.UP)
		tri_out(centre + Vector3(0, - hy, 0), bot[i], bot[j], Vector3.DOWN)


func _v_col(p: Vector3, n: Vector3, col: Color) -> void :
	_st.set_normal(n)
	_st.set_uv(Vector2.ZERO)
	_st.set_color(col)
	_st.add_vertex(p)


func tri_col(a: Vector3, b: Vector3, c: Vector3, n: Vector3, ca: Color, cb: Color, cc: Color) -> void :
	_v_col(a, n, ca)
	_v_col(b, n, cb)
	_v_col(c, n, cc)


func _edge_col(u: float, v: float, dark: float) -> Color :
	# 0 at the face's edge, 1 in the middle: the outer band is tinted toward `dark`
	var t: = minf(minf(u, 1.0 - u), minf(v, 1.0 - v)) * 2.0
	var k: = clampf(t / 0.45, 0.0, 1.0)
	var sh: = lerpf(dark, 1.0, k)
	return Color(sh, sh, sh)


func quad_grid(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, segs: int, dark: float) -> void :
	# A quad split into segs x segs cells, with a vertex-colour gradient that darkens toward the
	# edges. Flat-shaded boxes have no interior vertices, so a plain quad can only be one flat tone;
	# this is what gives a face a soft falloff into its corners without any texture.
	for j in range(segs):
		var v0: = float(j) / float(segs)
		var v1: = float(j + 1) / float(segs)
		for i in range(segs):
			var u0: = float(i) / float(segs)
			var u1: = float(i + 1) / float(segs)
			var p00: = a.lerp(b, u0).lerp(d.lerp(c, u0), v0)
			var p10: = a.lerp(b, u1).lerp(d.lerp(c, u1), v0)
			var p11: = a.lerp(b, u1).lerp(d.lerp(c, u1), v1)
			var p01: = a.lerp(b, u0).lerp(d.lerp(c, u0), v1)
			var c00: = _edge_col(u0, v0, dark)
			var c10: = _edge_col(u1, v0, dark)
			var c11: = _edge_col(u1, v1, dark)
			var c01: = _edge_col(u0, v1, dark)
			tri_col(p00, p01, p11, n, c00, c01, c11)
			tri_col(p00, p11, p10, n, c00, c11, c10)


func box_chamfer_shaded(centre: Vector3, size: Vector3, cut: float, dark: float, segs: = 3) -> void :
	# box_chamfer() plus the edge gradient: the body's faces fall off into the corners and into the
	# chamfer strips, so the silhouette reads as a rounded car and not a crate.
	var hx: = size.x * 0.5
	var hy: = size.y * 0.5
	var hz: = size.z * 0.5
	var c: = minf(cut, minf(hx, hz) * 0.45)
	var ring: Array[Vector2] = [
		Vector2( - hx + c, - hz), Vector2(hx - c, - hz), Vector2(hx, - hz + c), Vector2(hx, hz - c), 
		Vector2(hx - c, hz), Vector2( - hx + c, hz), Vector2( - hx, hz - c), Vector2( - hx, - hz + c), 
	]
	var bot: Array = []
	var top: Array = []
	for p2: Vector2 in ring:
		bot.append(centre + Vector3(p2.x, - hy, p2.y))
		top.append(centre + Vector3(p2.x, hy, p2.y))
	var n: = ring.size()
	for i in range(n):
		var j: = (i + 1) % n
		var mid: Vector2 = (ring[i] + ring[j]) * 0.5
		var dir: Vector2 = (ring[j] - ring[i]).normalized()
		var out: Vector3 = Vector3(dir.y, 0.0, - dir.x)
		if out.dot(Vector3(mid.x, 0.0, mid.y)) < 0.0:
			out = - out
		quad_grid(bot[j], bot[i], top[i], top[j], out, segs, dark)
	var light: = Color(1, 1, 1)
	var rim: = Color(dark, dark, dark)
	for i in range(n):
		var j: = (i + 1) % n
		tri_col(centre + Vector3(0, hy, 0), top[i], top[j], Vector3.UP, light, rim, rim)
		tri_col(centre + Vector3(0, - hy, 0), bot[j], bot[i], Vector3.DOWN, light, rim, rim)


func _ring(hx: float, hz: float, c: float) -> Array[Vector2] :
	return [Vector2( - hx + c, - hz), Vector2(hx - c, - hz), Vector2(hx, - hz + c), Vector2(hx, hz - c), 
		Vector2(hx - c, hz), Vector2( - hx + c, hz), Vector2( - hx, hz - c), Vector2( - hx, - hz + c)]


func box_taper_shaded(centre: Vector3, size_bot: Vector3, size_top: Vector3, cut: float, dark: float, segs: = 4, top_offset: = Vector3.ZERO) -> void :
	# A box whose top face is smaller than its bottom face: the cabin tapers inward, which is what
	# stops a car reading as a stack of rectangles. Same winding and colour scheme as
	# box_chamfer_shaded.
	var hb: = size_bot * 0.5
	var ht: = size_top * 0.5
	var cb: = minf(cut, minf(hb.x, hb.z) * 0.45)
	var ct: = minf(cut, minf(ht.x, ht.z) * 0.45)
	var rb: = _ring(hb.x, hb.z, cb)
	var rt: = _ring(ht.x, ht.z, ct)
	var bot: Array = []
	var top: Array = []
	for i in range(8):
		bot.append(centre + Vector3(rb[i].x, - hb.y, rb[i].y))
		top.append(centre + top_offset + Vector3(rt[i].x, ht.y, rt[i].y))
	var n: = 8
	for i in range(n):
		var j: = (i + 1) % n
		var mid: Vector2 = (rb[i] + rb[j]) * 0.5
		var dir: Vector2 = (rb[j] - rb[i]).normalized()
		var out: Vector3 = Vector3(dir.y, 0.0, - dir.x)
		if out.dot(Vector3(mid.x, 0.0, mid.y)) < 0.0:
			out = - out
		quad_grid(bot[j], bot[i], top[i], top[j], out, segs, dark)
	var light: = Color(1, 1, 1)
	var rim: = Color(dark, dark, dark)
	for i in range(n):
		var j: = (i + 1) % n
		tri_col(centre + top_offset + Vector3(0, ht.y, 0), top[i], top[j], Vector3.UP, light, rim, rim)
		tri_col(centre + Vector3(0, - hb.y, 0), bot[j], bot[i], Vector3.DOWN, light, rim, rim)


func arch_lip(centre: Vector3, r_in: float, r_out: float, half_w: float, segs: int, dark: float) -> void :
	# A semicircular wheel-arch lip in the y-z plane, sitting proud of the body's flank on both
	# sides. The rectangular opening in the lower body is still there; this is the round edge the
	# eye reads as an arch instead of a hole.
	for side in [ - 1.0, 1.0]:
		var x: float = centre.x + half_w * side
		var n: = Vector3(side, 0.0, 0.0)
		for i in range(segs):
			var a0: = PI * float(i) / float(segs)
			var a1: = PI * float(i + 1) / float(segs)
			var i0: = Vector3(x, centre.y + r_in * sin(a0), centre.z + r_in * cos(a0))
			var i1: = Vector3(x, centre.y + r_in * sin(a1), centre.z + r_in * cos(a1))
			var o0: = Vector3(x, centre.y + r_out * sin(a0), centre.z + r_out * cos(a0))
			var o1: = Vector3(x, centre.y + r_out * sin(a1), centre.z + r_out * cos(a1))
			var shade: = Color(dark, dark, dark)
			var light: = Color(1, 1, 1)
			if side > 0.0:
				tri_col(i0, o1, i1, n, shade, light, light)
				tri_col(i0, o0, o1, n, shade, light, light)
			else:
				tri_col(i0, i1, o1, n, shade, light, light)
				tri_col(i0, o1, o0, n, shade, light, light)


func slab_shaded(centre: Vector3, size: Vector3, drop_neg_z: float, drop_pos_z: float, dark: float, segs: = 6) -> void :
	# A box whose top face slopes: it is `drop_neg_z` lower at the -z end and `drop_pos_z` lower at
	# the +z end. That is what turns a flat bonnet or boot lid into a profile.
	var hx: = size.x * 0.5
	var hy: = size.y * 0.5
	var hz: = size.z * 0.5
	var yb: = centre.y - hy
	var ytn: = centre.y + hy - drop_neg_z
	var ytp: = centre.y + hy - drop_pos_z
	var b0: = Vector3(centre.x - hx, yb, centre.z - hz)
	var b1: = Vector3(centre.x + hx, yb, centre.z - hz)
	var b2: = Vector3(centre.x + hx, yb, centre.z + hz)
	var b3: = Vector3(centre.x - hx, yb, centre.z + hz)
	var t0: = Vector3(centre.x - hx, ytn, centre.z - hz)
	var t1: = Vector3(centre.x + hx, ytn, centre.z - hz)
	var t2: = Vector3(centre.x + hx, ytp, centre.z + hz)
	var t3: = Vector3(centre.x - hx, ytp, centre.z + hz)
	quad_grid(t0, t3, t2, t1, Vector3.UP, segs, dark)
	quad_grid(b0, b1, b2, b3, Vector3.DOWN, segs, dark)
	quad_grid(b3, b2, t2, t3, Vector3.BACK, segs, dark)
	quad_grid(b1, b0, t0, t1, Vector3.FORWARD, segs, dark)
	quad_grid(b2, b1, t1, t2, Vector3.RIGHT, segs, dark)
	quad_grid(b0, b3, t3, t0, Vector3.LEFT, segs, dark)
