extends Node
## Read-only: what the renderer ACTUALLY submits for one frame, after culling and visibility.
## A scene walk counts what exists; this counts what is drawn, which is the number the phone sees.
## godot --path . scenes/drawaudit.tscn      env: IBS_AUDIT_Q=0..3, IBS_CAM="px,py,pz,tx,ty,tz"

func _ready() -> void:
	var q: = int(OS.get_environment("IBS_AUDIT_Q")) if OS.get_environment("IBS_AUDIT_Q") != "" else 2
	GameState.set_setting("quality", q)
	var world: Node = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	var guard: = 0
	while world.get("bike") == null and guard < 900:
		guard += 1
		await get_tree().process_frame
	for i in range(8):
		await get_tree().process_frame
	var cam: Camera3D = null
	var spec: = OS.get_environment("IBS_CAM")
	if spec != "":
		var p: = spec.split(",")
		if p.size() >= 6:
			cam = Camera3D.new()
			add_child(cam)
			cam.global_position = Vector3(float(p[0]), float(p[1]), float(p[2]))
			cam.look_at(Vector3(float(p[3]), float(p[4]), float(p[5])), Vector3.UP)
			cam.fov = 70.0
			cam.far = 600.0
			cam.current = true
	else:
		var bike: Node = world.get("bike")
		if bike:
			cam = Camera3D.new()
			add_child(cam)
			var bp: Vector3 = (bike as Node3D).global_position
			cam.global_position = bp + Vector3(0.0, 2.05, 4.4)
			cam.look_at(bp + Vector3(0, 0.95, 0), Vector3.UP)
			cam.fov = 55.0
			cam.current = true
	for i in range(6):
		await get_tree().process_frame
	# IBS_HIDE=<keyword>: hide every node whose path or mesh file contains the keyword, then read the
	# drawn total again. The difference is what that category really costs per frame - which a static
	# scene count cannot say, because culling already drops most of it.
	var hide: = OS.get_environment("IBS_HIDE")
	if hide != "":
		var n_hid: = 0
		for n in world.find_children("*", "GeometryInstance3D", true, false):
			var gi: GeometryInstance3D = n
			var hay: = String(world.get_path_to(gi)).to_lower()
			var m: Mesh = null
			if gi is MeshInstance3D:
				m = (gi as MeshInstance3D).mesh
			elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh:
				m = (gi as MultiMeshInstance3D).multimesh.mesh
			if m:
				hay += " " + String(m.resource_path).to_lower()
			if hay.contains(hide.to_lower()):
				gi.visible = false
				n_hid += 1
		for i in range(4):
			await get_tree().process_frame
		print("HIDE %s nodes=%d" % [hide, n_hid])
	var prim: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var dcs: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var objs: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
	print("DRAW q=%d cam=%s prim=%d dc=%d objs=%d" % [q, (str(cam.global_position) if cam else "none"), prim, dcs, objs])
	get_tree().quit()
