extends Node
# read-only diagnostic: draw calls per frame in the real world, and the traffic's share of them
func _ready() -> void:
	GameState.set_setting("quality", 1)
	var world: Node = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	# Wait for the WORLD to be complete, not for the bike: the bike spawns at the 0.92 step, so
	# waiting for it measured a world without street lights, traffic, coins and the static batcher.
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
	var dc: = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	var objs: = Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
	var prim: = Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	var tm: Node = world.get("traffic")
	var tv_meshes: = 0
	for v in tm.get("vehicles"):
		for ch in v.get_children():
			if ch is MeshInstance3D:
				tv_meshes += 1
	print("DRAW calls=%d objects=%d primitives=%d traffic_meshes=%d vehicles=%d" % [dc, objs, prim, tv_meshes, tm.get("vehicles").size()])
	get_tree().quit()
