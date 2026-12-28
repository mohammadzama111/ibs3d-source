extends Node
# read-only diagnostic: where the triangles are. Walks the live world and reports triangles and
# draw-call estimates per node, so the biggest cost can be named instead of guessed.
func _tris(m: Mesh) -> int:
	var n: = 0
	for s in range(m.get_surface_count()):
		var arr: Array = m.surface_get_arrays(s)
		var idx = arr[Mesh.ARRAY_INDEX]
		var vtx = arr[Mesh.ARRAY_VERTEX]
		if idx != null:
			n += idx.size() / 3
		elif vtx != null:
			n += vtx.size() / 3
	return n


func _ready() -> void:
	GameState.set_setting("quality", 1)
	var world: Node = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	var guard: = 0
	while world.get("bike") == null and guard < 900:
		guard += 1
		await get_tree().process_frame
	for i in range(5):
		await get_tree().process_frame
	var rows: Array = []
	_walk(world, world, rows)
	rows.sort_custom(func(a, b): return int(a["tris"]) > int(b["tris"]))
	var total: = 0
	var total_dc: = 0
	var total_objs: = 0
	for r in rows:
		total += int(r["tris"])
		total_dc += int(r["dc"])
		total_objs += int(r["objs"])
	print("PERF total_tris=%d total_dc=%d objects=%d groups=%d" % [total, total_dc, total_objs, rows.size()])
	for i in range(min(45, rows.size())):
		var r: Dictionary = rows[i]
		print("PERF %6.2f%% tris=%8d dc=%4d objs=%4d  %s" % [100.0 * float(r["tris"]) / maxf(1.0, float(total)), int(r["tris"]), int(r["dc"]), int(r["objs"]), r["name"]])
	get_tree().quit()


func _walk(root: Node, n: Node, rows: Array) -> void:
	var tri: = 0
	var dc: = 0
	var objs: = 0
	if n is MultiMeshInstance3D and n.multimesh and n.multimesh.mesh:
		tri = _tris(n.multimesh.mesh) * n.multimesh.instance_count
		dc = n.multimesh.mesh.get_surface_count()
		objs = n.multimesh.instance_count
	elif n is MeshInstance3D and n.mesh:
		tri = _tris(n.mesh)
		dc = n.mesh.get_surface_count()
		objs = 1
	if tri > 0:
		var path: = String(root.get_path_to(n))
		var mm2: Mesh = null
		if n is MultiMeshInstance3D and n.multimesh:
			mm2 = n.multimesh.mesh
		elif n is MeshInstance3D:
			mm2 = n.mesh
		var info: = ""
		if mm2:
			info = " rp=" + mm2.resource_path.get_file()
			if mm2.get_surface_count() > 0:
				var mt: Material = mm2.surface_get_material(0)
				if mt is StandardMaterial3D:
					info += " alb=" + (mt as StandardMaterial3D).albedo_color.to_html(false)
				if mt and mt.resource_name != "":
					info += " mn=" + mt.resource_name
			info += " per=" + str(_tris(mm2))
		rows.append({"name": path + info, "tris": tri, "dc": dc, "objs": objs})
	# recurse only into plain containers: a MeshInstance has no mesh children
	for c in n.get_children():
		_walk(root, c, rows)
