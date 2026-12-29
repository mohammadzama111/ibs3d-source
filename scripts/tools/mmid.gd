extends Node
## Read-only: name the biggest MultiMesh nodes by instance count, mesh and material, so a tri hot
## spot can be tied to the builder that made it instead of guessed from a node index.
func _ready() -> void:
	GameState.set_setting("quality", 2)
	var world: Node = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	var guard: = 0
	while world.get("bike") == null and guard < 900:
		guard += 1
		await get_tree().process_frame
	for i in range(6):
		await get_tree().process_frame
	var rows: Array = []
	for n in world.find_children("*", "MultiMeshInstance3D", true, false):
		var mm: MultiMeshInstance3D = n
		if mm.multimesh == null or mm.multimesh.mesh == null:
			continue
		var m: = mm.multimesh.mesh
		var tris: = 0
		for s in range(m.get_surface_count()):
			var arr: Array = m.surface_get_arrays(s)
			var idx = arr[Mesh.ARRAY_INDEX]
			var vtx = arr[Mesh.ARRAY_VERTEX]
			if idx != null:
				tris += int(idx.size() / 3)
			elif vtx != null:
				tris += int(vtx.size() / 3)
		var matn: = "-"
		var mo = mm.material_override
		if mo == null and m.get_surface_count() > 0:
			mo = m.surface_get_material(0)
		if mo is StandardMaterial3D:
			matn = (mo as StandardMaterial3D).albedo_color.to_html(false)
		elif mo != null:
			matn = mo.get_class()
		rows.append({"n": mm.multimesh.instance_count, "tris": tris * mm.multimesh.instance_count, "per": tris, "mesh": String(m.resource_path).get_file(), "mat": matn, "path": String(world.get_path_to(mm))})
	rows.sort_custom(func(a, b): return int(a["tris"]) > int(b["tris"]))
	var tot: = 0
	for r in rows:
		tot += int(r["tris"])
	print("MMID nodes=%d tris=%d" % [rows.size(), tot])
	for i in range(mini(12, rows.size())):
		var r: Dictionary = rows[i]
		print("MMID tris=%8d inst=%6d per=%4d mesh=%s mat=%s path=%s" % [int(r["tris"]), int(r["n"]), int(r["per"]), r["mesh"], r["mat"], r["path"]])
	get_tree().quit()
