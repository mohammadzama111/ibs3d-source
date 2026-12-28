extends Node
# read-only diagnostic: how many MeshInstance3D nodes the live traffic carries at t=0 and after
# a long simulated ride, and whether recycled cars change paint colour.
func _count(n: Node) -> int:
	var c: = 1 if n is MeshInstance3D else 0
	for ch in n.get_children():
		c += _count(ch)
	return c


func _ready() -> void:
	GameState.set_setting("quality", 1)
	var world: Node = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	var guard: = 0
	while world.get("bike") == null and guard < 900:
		guard += 1
		await get_tree().process_frame
	var tm: Node = world.get("traffic")
	var bike: Node3D = world.get("bike")
	await get_tree().process_frame
	var start: = _count(world)
	var paints: = {}
	var n_cars: = 0
	for v in tm.get("vehicles"):
		n_cars += 1
		paints[String(v.get("kind"))] = int(paints.get(String(v.get("kind")), 0)) + 1
	print("LEAK t0 meshes=", start, " vehicles=", n_cars, " kinds=", paints)
	var step: = 0.05
	for i in range(3600):
		# ride forward so the world behaves like a real run
		bike.global_position += Vector3(0, 0, 10.0 * step)
		tm._process(step)
	# signal phase: sample the lamp visibility over time and count the distinct states seen
	var sig_states: = {}
	var sig_err: = 0
	for i in range(1800):
		bike.global_position += Vector3(0, 0, 10.0 * step)
		tm._process(step)
		if i % 20 == 0 and tm.get("signal_nodes") != null:
			for sg in tm.get("signal_nodes"):
				var r = sg.get("red")
				var g2 = sg.get("green")
				if is_instance_valid(r) and is_instance_valid(g2):
					sig_states["%s/%s" % [r.visible, g2.visible]] = true
				else:
					sig_err += 1
	# pedestrian paint variety
	var ped_cols: = {}
	for pd in tm.get("peds"):
		for ch in pd.get_children():
			if ch is MeshInstance3D and ch.mesh and ch.mesh.get_surface_count() > 0:
				var pm: Material = ch.mesh.surface_get_material(0)
				if pm is StandardMaterial3D:
					ped_cols[(pm as StandardMaterial3D).albedo_color.to_html(false)] = true
				break
	print("SIGNAL states=", sig_states.keys(), " invalid_refs=", sig_err)
	print("PEDS distinct_paints=", ped_cols.size(), " peds=", tm.get("peds").size())
	var after: = _count(world)
	print("LEAK t180 meshes=", after, " growth=", after - start, " per_vehicle=", float(after - start) / maxf(1.0, float(n_cars)))
	get_tree().quit()
