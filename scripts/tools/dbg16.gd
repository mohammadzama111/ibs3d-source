extends Node
## Prints scene meshes near a point: godot --path . scenes/dbg16.tscn -- <x> <y> <z> <r>

func _ready() -> void:
	var a: = OS.get_cmdline_user_args()
	var c: = Vector3(float(a[0]), float(a[1]), float(a[2]))
	var r: = float(a[3])
	var world: Node = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	var guard: = 0
	while world.get("bike") == null and guard < 600:
		guard += 1
		await get_tree().process_frame
	var rows: Array = []
	_walk(world, c, r, rows)
	rows.sort_custom(func(x, y): return x[0] < y[0])
	print("NEAR ", c, " r=", r, " rows=", rows.size())
	for f in rows.slice(0, 80):
		print("  %.1f  %s  pos=%s  mat=%s  meshpath=%s  n=%d" % [f[0], f[1], f[2], f[3], f[4], f[5]])
	get_tree().quit()

func _matdesc(m: Material) -> String:
	if m is StandardMaterial3D:
		var sm: = m as StandardMaterial3D
		return "alb=%s vtxcol=%s tex=%s" % [str(sm.albedo_color), str(sm.vertex_color_use_as_albedo), str(sm.albedo_texture != null)]
	return str(m)

func _walk(n: Node, c: Vector3, r: float, out: Array) -> void:
	if n is MultiMeshInstance3D:
		var mmi: = n as MultiMeshInstance3D
		if mmi.multimesh:
			var mp: = ""
			if mmi.multimesh.mesh:
				mp = mmi.multimesh.mesh.resource_path
			var cnt: = 0
			for i in range(mmi.multimesh.instance_count):
				var p: = mmi.global_transform * mmi.multimesh.get_instance_transform(i).origin
				var d: = p.distance_to(c)
				if d <= r and cnt < 12:
					cnt += 1
					out.append([d, "MMI", p, _matdesc(mmi.material_override), mp, mmi.multimesh.instance_count])
	elif n is MeshInstance3D:
		var p: = (n as MeshInstance3D).global_position
		var d: = p.distance_to(c)
		if d <= r:
			var mat = null
			var mi: = n as MeshInstance3D
			if mi.material_override:
				mat = mi.material_override
			elif mi.mesh and mi.mesh.get_surface_count() > 0:
				mat = mi.mesh.surface_get_material(0)
			var mp: = mi.mesh.resource_path if mi.mesh else ""
			out.append([d, n.name, p, _matdesc(mat), mp, 1])
	for ch in n.get_children():
		_walk(ch, c, r, out)
