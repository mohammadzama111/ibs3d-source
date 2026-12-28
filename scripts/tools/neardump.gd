extends Node
# Read-only diagnostic: what meshes are actually standing near a point on the ground.
# A green strip on the road edge can be a hedge, a lane band, a tree canopy or a ground patch, and
# the only honest way to know which is to ask the scene tree instead of guessing from a still.
#   IBS_NEAR="x,z" IBS_NEARR=25
func _ready() -> void:
	GameState.set_setting("quality", 1)
	var world: Node = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	var guard: = 0
	while not bool(world.get("_world_ready")) and guard < 4000:
		guard += 1
		await get_tree().process_frame
	for i in range(5):
		await get_tree().process_frame
	var spec: String = OS.get_environment("IBS_NEAR")
	if spec == "":
		print("NEARDUMP no IBS_NEAR")
		return
	var parts: PackedStringArray = spec.split(",")
	var tx: float = float(parts[0])
	var tz: float = float(parts[1])
	var rad: float = float(OS.get_environment("IBS_NEARR")) if OS.get_environment("IBS_NEARR") != "" else 25.0
	print("NEARDUMP target ", Vector3(tx, 0, tz), " radius ", rad)
	_walk(world, tx, tz, rad)


func _walk(n: Node, tx: float, tz: float, rad: float) -> void:
	for ch in n.get_children():
		if ch is GeometryInstance3D:
			var gi: GeometryInstance3D = ch
			# Merged meshes have their origin far from the geometry they draw (the ground and the
			# lane bands are one mesh each), so distance has to be measured to the transformed AABB,
			# not to the node's origin. That is why the first dump missed the strip entirely.
			var gp: Vector3 = gi.global_transform.origin
			var d: float = Vector2(gp.x - tx, gp.z - tz).length()
			var m: Mesh = null
			if ch is MeshInstance3D:
				m = (ch as MeshInstance3D).mesh
			elif ch is MultiMeshInstance3D:
				m = (ch as MultiMeshInstance3D).multimesh.mesh if (ch as MultiMeshInstance3D).multimesh else null
			if m:
				var ab: AABB = gi.global_transform * m.get_aabb()
				var cx: float = clampf(tx, ab.position.x, ab.position.x + ab.size.x)
				var cz: float = clampf(tz, ab.position.z, ab.position.z + ab.size.z)
				d = Vector2(cx - tx, cz - tz).length()
				if d <= rad:
					print("NEAR %5.1f m  %-28s aabb y %.2f..%.2f  x %.0f..%.0f z %.0f..%.0f" % [d, String(ch.name), 
						ab.position.y, ab.position.y + ab.size.y, ab.position.x, ab.position.x + ab.size.x, 
						ab.position.z, ab.position.z + ab.size.z])
			if d <= rad:
				var kind: = "?"
				var mat_txt: = ""
				if ch is MeshInstance3D:
					var mi: MeshInstance3D = ch
					if mi.mesh:
						kind = mi.mesh.get_class()
						var mat: Material = mi.mesh.surface_get_material(0) if mi.mesh.get_surface_count() > 0 else null
						mat_txt = _mat_desc(mat)
				elif ch is MultiMeshInstance3D:
					var mm: MultiMeshInstance3D = ch
					kind = "MultiMesh"
					if mm.multimesh and mm.multimesh.mesh and mm.multimesh.mesh.get_surface_count() > 0:
						mat_txt = _mat_desc(mm.multimesh.mesh.surface_get_material(0))
				print("NEAR %5.1f m  %-28s %-18s %s" % [d, String(ch.name), kind, mat_txt])
		_walk(ch, tx, tz, rad)


func _mat_desc(m: Material) -> String:
	if m == null:
		return "mat=-"
	var s: = m.get_class()
	if m is StandardMaterial3D:
		var sm: StandardMaterial3D = m
		return "%s albedo=%s tex=%s" % [s, sm.albedo_color.to_html(false), "yes" if sm.albedo_texture else "no"]
	return s
