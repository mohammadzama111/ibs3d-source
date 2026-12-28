extends SceneTree
# read-only diagnostic: which part of a traffic car carries the vertices
func _init() -> void :
	var path: = PackedVector3Array([Vector3(0, 0, 0), Vector3(0, 0, 100), Vector3(0, 0, 200), Vector3(0, 0, 300)])
	for kd in ["car", "truck", "bus", "auto", "bike"]:
		var v = load("res://scripts/traffic/traffic_vehicle.gd").new()
		v.setup(kd, path, 0.0, 10.0, Color("#e6e6e6"))
		var tot: = 0
		for ch in v.get_children():
			if ch is MeshInstance3D and ch.mesh:
				var mm2: Mesh = ch.mesh
				for s2 in range(mm2.get_surface_count()):
					var a2: Array = mm2.surface_get_arrays(s2)
					if a2[Mesh.ARRAY_VERTEX] != null:
						tot += a2[Mesh.ARRAY_VERTEX].size()
		print("KIND ", kd, " verts=", tot)
	var v = load("res://scripts/traffic/traffic_vehicle.gd").new()
	v.setup("car", path, 0.0, 10.0, Color("#e6e6e6"))
	var total: = 0
	for ch in v.get_children():
		if ch is MeshInstance3D and ch.mesh:
			var mm: Mesh = ch.mesh
			var n: = 0
			for s in range(mm.get_surface_count()):
				var arr: Array = mm.surface_get_arrays(s)
				var varr = arr[Mesh.ARRAY_VERTEX]
				if varr != null:
					n += varr.size()
			total += n
			print("PART ", ch.name, " verts=", n, " surfaces=", mm.get_surface_count())
	print("PART TOTAL verts=", total)
	quit()
