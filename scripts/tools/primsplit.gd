extends Node
# read-only diagnostic: where the triangles and draw calls actually are, per mesh, plus a frame time.
# godot --path . scenes/primsplit.tscn   (needs a real renderer: --headless reports 0)

func _ready() -> void :
	GameState.set_setting("quality", 1)
	var world: Node = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	var guard: = 0
	while not bool(world.get("_world_ready")) and guard < 4000:
		guard += 1
		await get_tree().process_frame
	for i in range(20):
		await get_tree().process_frame
	var bld: = 0
	if world.get("builder") and world.builder.get("_bld_boxes"):
		bld = world.builder._bld_boxes.size()
	print("SANITY ready=%s frames_waited=%d buildings=%d" % [bool(world.get("_world_ready")), guard, bld])
	# per-mesh triangle accounting over the whole tree (no culling), keyed by mesh resource path
	var by_path: = {}
	var by_class: = {}
	for n in _walk(get_tree().root):
		if n is MeshInstance3D:
			var mi: MeshInstance3D = n
			var key: String = mi.mesh.resource_path if mi.mesh and mi.mesh.resource_path != "" else "<builtin>"
			var tris: int = _tris(mi.mesh)
			var e: Array = by_path.get(key, [0, 0, 0])
			e[0] += tris
			e[1] += 1
			e[2] = maxi(e[2], tris)
			by_path[key] = e
			by_class["MeshInstance3D"] = by_class.get("MeshInstance3D", 0) + tris
		elif n is MultiMeshInstance3D:
			var mm: MultiMeshInstance3D = n
			var key2: String = mm.multimesh.mesh.resource_path if mm.multimesh and mm.multimesh.mesh and mm.multimesh.mesh.resource_path != "" else "<builtin>"
			var t2: int = _tris(mm.multimesh.mesh) * mm.multimesh.instance_count if mm.multimesh else 0
			var e2: Array = by_path.get(key2, [0, 0, 0])
			e2[0] += t2
			e2[1] += 1
			e2[2] = maxi(e2[2], t2)
			by_path[key2] = e2
			by_class["MultiMeshInstance3D"] = by_class.get("MultiMeshInstance3D", 0) + t2
	var rows: = []
	for k in by_path:
		rows.append([k, by_path[k][0], by_path[k][1], by_path[k][2]])
	rows.sort_custom(func(a, b): return a[1] > b[1])
	var total: int = 0
	for r in rows:
		total += r[1]
	print("PRIMTREE total_tris=%d meshes=%d" % [total, rows.size()])
	for i in range(mini(14, rows.size())):
		print("PRIMROW %-58s tris=%8d inst=%4d worst=%7d" % [rows[i][0].substr(0, 58), rows[i][1], rows[i][2], rows[i][3]])
	for k in by_class:
		print("PRIMCLS %s tris=%d" % [k, by_class[k]])
	# draw-call accounting: which top-level group under the world owns the draws
	var groups: = {}
	for n in _walk(get_tree().root):
		var mi: Node = null
		var draws: int = 0
		var tris2: int = 0
		if n is MeshInstance3D:
			mi = n
			draws = maxi(1, n.mesh.get_surface_count()) if n.mesh else 0
			tris2 = _tris(n.mesh)
		elif n is MultiMeshInstance3D:
			mi = n
			draws = 1 if n.multimesh else 0
			tris2 = _tris(n.multimesh.mesh) * n.multimesh.instance_count if n.multimesh else 0
		else:
			continue
		var mp: String = ""
		if n is MeshInstance3D and n.mesh:
			mp = n.mesh.resource_path.get_file() if n.mesh.resource_path != "" else "<builtin>"
		elif n is MultiMeshInstance3D and n.multimesh and n.multimesh.mesh:
			mp = n.multimesh.mesh.resource_path.get_file() if n.multimesh.mesh.resource_path != "" else "<builtin>"
		var col: String = ""
		var mo: Material = n.material_override
		if mo == null and n is MeshInstance3D and n.get_surface_override_material_count() > 0:
			mo = n.get_surface_override_material(0)
		if mo == null and n is MeshInstance3D and n.mesh and n.mesh.get_surface_count() > 0:
			mo = n.mesh.surface_get_material(0)
		if mo is StandardMaterial3D:
			col = (mo as StandardMaterial3D).albedo_color.to_html(false)
		var top: String = ("MM " if n is MultiMeshInstance3D else "MI ") + mp + ((" #" + col) if mp == "<builtin>" else "")
		var g: Array = groups.get(top, [0, 0, 0])
		g[0] += draws
		g[1] += 1
		g[2] += tris2
		groups[top] = g
	var grows: = []
	for k in groups:
		grows.append([k, groups[k][0], groups[k][1], groups[k][2]])
	grows.sort_custom(func(a, b): return a[1] > b[1])
	for r in grows:
		print("DRAWGROUP %-26s draws=%4d nodes=%4d tris=%8d" % [r[0], r[1], r[2], r[3]])
	# how much a per-material merge would actually save: one draw per material group instead of one
	# per node. Counted, not guessed.
	var bi_draws: = 0
	var bi_groups: = 0
	var small_draws: = 0
	for r in grows:
		if String(r[0]).contains("<builtin>"):
			bi_draws += r[1]
			bi_groups += 1
			if r[3] < 2000:
				small_draws += r[1]
	print("BUILTIN groups=%d draws=%d tiny_group_draws=%d" % [bi_groups, bi_draws, small_draws])
	# what a merge would actually be able to touch: material class and mesh kind of every builtin node
	var mcls: = {}
	var pathless: = 0
	var quadm: = 0
	var opaque: = 0
	for n in _walk(get_tree().root):
		var mm2: Mesh = null
		var mt: Material = null
		if n is MeshInstance3D:
			mm2 = n.mesh
			mt = n.material_override
			if mt == null and n.get_surface_override_material_count() > 0:
				mt = n.get_surface_override_material(0)
			if mt == null and mm2 and mm2.get_surface_count() > 0:
				mt = mm2.surface_get_material(0)
		elif n is MultiMeshInstance3D:
			mm2 = n.multimesh.mesh if n.multimesh else null
			mt = n.material_override
		else:
			continue
		if mm2 == null or mm2.resource_path != "":
			continue
		if mm2 is QuadMesh:
			quadm += 1
		pathless += 1
		var cname: = "null" if mt == null else mt.get_class()
		mcls[cname] = mcls.get(cname, 0) + 1
		if mt is StandardMaterial3D:
			var sm4: StandardMaterial3D = mt
			if sm4.albedo_color.a >= 0.999 and sm4.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
				opaque += 1
	# big-span meshes: candidates for a vertex-level split, and the ones a split would seam
	var big: Array = []
	var distinct_builtin_meshes: Dictionary = {}
	for n in _walk(get_tree().root):
		var mm3: Mesh = null
		var nm: String = ""
		if n is MeshInstance3D:
			mm3 = n.mesh
			nm = "MI " + String(n.name) + " <" + String(n.get_parent().name if n.get_parent() else "-") + ">"
		elif n is MultiMeshInstance3D:
			mm3 = n.multimesh.mesh if n.multimesh else null
			nm = "MM " + String(n.name) + " <" + String(n.get_parent().name if n.get_parent() else "-") + ">"
		else:
			continue
		if mm3 == null:
			continue
		if mm3.resource_path == "" and n is MeshInstance3D:
			distinct_builtin_meshes[mm3.get_instance_id()] = true
		var ab: AABB = mm3.get_aabb()
		if ab.size.x > 200.0 or ab.size.z > 200.0:
			big.append([nm, ab.size.x, ab.size.z, _tris(mm3)])
	big.sort_custom(func(a, b): return a[3] > b[3])
	print("BIGAABB count=%d distinct_builtin_meshes=%d" % [big.size(), distinct_builtin_meshes.size()])
	# how far a material merge of the city-wide builtin meshes could go: these already have
	# city-sized AABBs, so merging them loses no culling at all
	var mats_seen: Dictionary = {}
	var mi_nodes: = 0
	for n in _walk(get_tree().root):
		if not (n is MeshInstance3D):
			continue
		var m4: Mesh = n.mesh
		if m4 == null or m4.resource_path != "":
			continue
		mi_nodes += 1
		var mt4: Material = n.material_override
		if mt4 == null and n.get_surface_override_material_count() > 0:
			mt4 = n.get_surface_override_material(0)
		if mt4 == null and m4.get_surface_count() > 0:
			mt4 = m4.surface_get_material(0)
		if mt4 != null:
			mats_seen[mt4.get_instance_id()] = true
	print("MATMERGE builtin_mi_nodes=%d distinct_materials=%d" % [mi_nodes, mats_seen.size()])
	for i in range(mini(12, big.size())):
		print("BIGROW %-42s sx=%.0f sz=%.0f tris=%d" % [String(big[i][0]).substr(0, 42), big[i][1], big[i][2], big[i][3]])
	print("MERGECHECK builtin_nodes=%d pathless=%d quad=%d opaque_std=%d" % [pathless, pathless, quadm, opaque])
	for k in mcls:
		print("MERGECHECK mat %-22s nodes=%d" % [k, mcls[k]])
	# frame time over 120 frames at this window size (software GL in CI: the delta is what transfers)
	await RenderingServer.frame_post_draw
	# average over frames: a single frame moved by +-24 draws between runs of the same build, which is
	# exactly the size of the effect being measured.
	var dsum: = 0.0
	var osum: = 0.0
	var psum: = 0.0
	for i in range(10):
		await get_tree().process_frame
		dsum += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		osum += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
		psum += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	print("FRAMENOW draws=%.0f objects=%.0f prims=%.0f (avg of 10)" % [dsum / 10.0, osum / 10.0, psum / 10.0])
	if OS.has_environment("IBS_NOPROBE"):
		get_tree().quit()
		return
	var t0: = Time.get_ticks_usec()
	for i in range(40):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var dt: = float(Time.get_ticks_usec() - t0) / 40000.0
	print("FRAMETIME avg_ms=%.2f draws=%d objects=%d prims=%d" % [dt,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	get_tree().quit()


func _top_group(n: Node, world: Node) -> String:
	var cur: Node = n
	while cur != null and cur.get_parent() != null and cur.get_parent() != world:
		cur = cur.get_parent()
	if cur == null or cur == world or cur.get_parent() == null:
		return "<outside world>"
	return cur.name


func _tris(m: Mesh) -> int:
	if m == null:
		return 0
	var s: = 0
	for i in range(m.get_surface_count()):
		var arr: = m.surface_get_arrays(i)
		if arr.size() > Mesh.ARRAY_INDEX and arr[Mesh.ARRAY_INDEX] != null:
			s += int(arr[Mesh.ARRAY_INDEX].size()) / 3
		elif arr.size() > Mesh.ARRAY_VERTEX and arr[Mesh.ARRAY_VERTEX] != null:
			s += int(arr[Mesh.ARRAY_VERTEX].size()) / 3
	return s


func _walk(n: Node) -> Array:
	var out: = [n]
	for c in n.get_children():
		out.append_array(_walk(c))
	return out
