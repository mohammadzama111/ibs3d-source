extends SceneTree
# Reads the building mesh: which palette colour each triangle uses, and where those triangles sit in
# local space. The atlas is a colour palette, not a painted facade, so the windows are geometry and
# their exact rectangles can be read straight out of the mesh instead of guessed from a render.

func _initialize() -> void :
	var img: Image = Image.load_from_file("res://assets/kenney/city-commercial/Textures/colormap.png")
	var names: = ["a", "b", "c", "d", "e", "f", "g", "h"]
	for n in names:
		var ps: PackedScene = load("res://assets/kenney/city-commercial/building-%s.glb" % n)
		var inst: Node = ps.instantiate()
		var mi: MeshInstance3D = _first(inst)
		var mesh: Mesh = mi.mesh
		var arr: = mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var groups: = {}
		var i: int = 0
		while i + 2 < verts.size():
			var c: Color = img.get_pixel(int(uvs[i].x * float(img.get_width() - 1)), int((1.0 - uvs[i].y) * float(img.get_height() - 1)))
			var key: String = "DARK" if c.get_luminance() < 0.22 else "lite"
			if not groups.has(key):
				groups[key] = [0, verts[i], verts[i], verts[i]]
			var g: Array = groups[key]
			g[0] = int(g[0]) + 1
			for k in [1, 2, 3]:
				var p: Vector3 = verts[i + k - 1]
				g[k] = Vector3(minf(g[k].x, p.x), minf(g[k].y, p.y), minf(g[k].z, p.z)) if k == 1 else g[k]
			g[1] = Vector3(minf(g[1].x, verts[i].x), minf(g[1].y, verts[i].y), minf(g[1].z, verts[i].z))
			var mx: Vector3 = g[4] if g.size() > 4 else verts[i]
			mx = Vector3(maxf(mx.x, verts[i].x), maxf(mx.y, verts[i].y), maxf(mx.z, verts[i].z))
			for k in [1, 2]:
				var q: Vector3 = verts[i + k]
				mx = Vector3(maxf(mx.x, q.x), maxf(mx.y, q.y), maxf(mx.z, q.z))
			if g.size() > 4:
				g[4] = mx
			else:
				g.append(mx)
			groups[key] = g
			i += 3
		print("UVD2 ", n, " tris=", verts.size() / 3, " aabb=", mesh.get_aabb())
		var keys: = groups.keys()
		keys.sort()
		for k in keys:
			var g: Array = groups[k]
			if int(g[0]) < 4:
				continue
			print("UVD2 ", n, " col=", k, " tris=", g[0], " min=", g[1], " max=", g[4])
		inst.free()
	quit()


func _first(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n
	for c in n.get_children():
		var r: = _first(c)
		if r != null:
			return r
	return null
