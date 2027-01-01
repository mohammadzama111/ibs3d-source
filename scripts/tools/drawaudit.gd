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
	# IBS_HIDELIST="a,b,c": one run, one number per category. Each keyword hides every matching node,
	# the drawn total is read again, and the difference is what that category really costs this frame.
	# Six separate runs of this scene cost six times as long for the same six numbers.
	var hidlist: = OS.get_environment("IBS_HIDELIST")
	if hidlist != "":
		var base: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		var dcbase: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		print("HIDEBASE prim=%d dc=%d" % [base, dcbase])
		# the node list and each node's searchable text are built ONCE: rebuilding them per keyword
		# walked the whole world fifteen times and the run never finished
		var gis: Array = []
		var keys: Array = []
		for n in world.find_children("*", "GeometryInstance3D", true, false):
			var gi0: GeometryInstance3D = n
			var hay0: = String(world.get_path_to(gi0)).to_lower()
			var m0: Mesh = null
			if gi0 is MeshInstance3D:
				m0 = (gi0 as MeshInstance3D).mesh
			elif gi0 is MultiMeshInstance3D and (gi0 as MultiMeshInstance3D).multimesh:
				m0 = (gi0 as MultiMeshInstance3D).multimesh.mesh
			if m0:
				hay0 += " " + String(m0.resource_path).to_lower()
			gis.append(gi0)
			keys.append(hay0)
		for kw in hidlist.split(","):
			var hit: Array = []
			for k in range(gis.size()):
				var gi: GeometryInstance3D = gis[k]
				if String(keys[k]).contains(kw.to_lower()) and gi.visible:
					gi.visible = false
					hit.append(gi)
			for i in range(2):
				await get_tree().process_frame
			var now: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
			var dcnow: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
			print("HIDECAT %s nodes=%d prim=%d cost=%d dc_cost=%d" % [kw, hit.size(), now, base - now, dcbase - dcnow])
			for gi in hit:
				gi.visible = true
			await get_tree().process_frame
	# IBS_TOPTRIS=1: the heaviest geometry nodes, by triangles x instances. The category numbers say
	# "road costs 201,920" - this says which mesh inside it that is, which is what a trim needs.
	if OS.get_environment("IBS_TOPTRIS") != "":
		var rows: Array = []
		for n in world.find_children("*", "GeometryInstance3D", true, false):
			var gi2: GeometryInstance3D = n
			if not gi2.visible:
				continue
			var m3: Mesh = null
			var mult: int = 1
			if gi2 is MeshInstance3D:
				m3 = (gi2 as MeshInstance3D).mesh
			elif gi2 is MultiMeshInstance3D and (gi2 as MultiMeshInstance3D).multimesh:
				m3 = (gi2 as MultiMeshInstance3D).multimesh.mesh
				mult = (gi2 as MultiMeshInstance3D).multimesh.instance_count
			if m3 == null:
				continue
			var t3: int = 0
			for si in range(m3.get_surface_count()):
				var arr: Array = m3.surface_get_arrays(si)
				if arr.size() > Mesh.ARRAY_INDEX and arr[Mesh.ARRAY_INDEX] != null:
					t3 += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
				elif arr.size() > Mesh.ARRAY_VERTEX and arr[Mesh.ARRAY_VERTEX] != null:
					t3 += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
			var ab: AABB = m3.get_aabb()
			var mat_name: String = ""
			if m3.get_surface_count() > 0:
				var sm: Material = m3.surface_get_material(0)
				if sm is StandardMaterial3D:
					var st3: StandardMaterial3D = sm
					mat_name = ("tex:" + String(st3.albedo_texture.resource_path).get_file()) if st3.albedo_texture != null else ("col:" + str(st3.albedo_color))
			rows.append([t3 * mult, t3, mult, String(world.get_path_to(gi2)) + "  aabb=" + str(ab.size) + " " + mat_name])
		rows.sort_custom(func(r1, r2): return int(r1[0]) > int(r2[0]))
		for k2 in range(mini(15, rows.size())):
			var r: Array = rows[k2]
			print("TOPTRIS total=%d mesh=%d x%d  %s" % [r[0], r[1], r[2], r[3]])
	# IBS_SCREENBOX="x0,y0,x1,y1": WHICH drawn nodes cover that screen rectangle. A pale slab in a
	# frame can be a roof cap, a parapet coping, a jamb strip or an awning; guessing which one cost a
	# whole run, and three env flags failed to move it. Every geometry node's world AABB is projected
	# to the screen box here and scored by how much of the target rectangle it covers, biggest first.
	var sb: String = OS.get_environment("IBS_SCREENBOX")
	if sb != "" and cam != null:
		var q4: PackedStringArray = sb.split(",")
		var r0: Vector2 = Vector2(float(q4[0]), float(q4[1]))
		var r1: Vector2 = Vector2(float(q4[2]), float(q4[3]))
		var area: float = maxf(1.0, (r1.x - r0.x) * (r1.y - r0.y))
		var rows2: Array = []
		for n2 in world.find_children("*", "GeometryInstance3D", true, false):
			var gi3: GeometryInstance3D = n2
			if not gi3.is_visible_in_tree():
				continue
			var m4: Mesh = null
			if gi3 is MeshInstance3D:
				m4 = (gi3 as MeshInstance3D).mesh
			elif gi3 is MultiMeshInstance3D and (gi3 as MultiMeshInstance3D).multimesh:
				m4 = (gi3 as MultiMeshInstance3D).multimesh.mesh
			if m4 == null:
				continue
			var ab2: AABB = m4.get_aabb()
			var xf2: Transform3D = gi3.global_transform
			var mn: Vector2 = Vector2(1e9, 1e9)
			var mx: Vector2 = Vector2( - 1e9, - 1e9)
			var behind: bool = false
			for c2 in range(8):
				var wp: Vector3 = xf2 * ab2.get_endpoint(c2)
				if cam.is_position_behind(wp):
					behind = true
					break
				var sp2: Vector2 = cam.unproject_position(wp)
				mn = Vector2(minf(mn.x, sp2.x), minf(mn.y, sp2.y))
				mx = Vector2(maxf(mx.x, sp2.x), maxf(mx.y, sp2.y))
			if behind:
				continue
			var ox: float = minf(mx.x, r1.x) - maxf(mn.x, r0.x)
			var oy: float = minf(mx.y, r1.y) - maxf(mn.y, r0.y)
			if ox <= 0.0 or oy <= 0.0:
				continue
			var ov: float = (ox * oy) / area * 100.0
			var mname: String = ""
			if m4.get_surface_count() > 0:
				var sm2: Material = m4.surface_get_material(0)
				if sm2 is StandardMaterial3D:
					mname = "col:" + str((sm2 as StandardMaterial3D).albedo_color)
				elif sm2 != null:
					mname = String(sm2.resource_name)
			rows2.append([ov, String(world.get_path_to(gi3)), ab2.size, mn, mx, mname])
		rows2.sort_custom(func(a2, b2): return float(a2[0]) > float(b2[0]))
		print("SCREENBOX rect=(%d,%d)-(%d,%d) nodes=%d" % [int(r0.x), int(r0.y), int(r1.x), int(r1.y), rows2.size()])
		for k3 in range(mini(15, rows2.size())):
			var r3: Array = rows2[k3]
			print("SB %5.1f%% %s size=(%.2f,%.2f,%.2f) box=(%d,%d)-(%d,%d) %s" % [r3[0], r3[1], r3[2].x, r3[2].y, r3[2].z, int(r3[3].x), int(r3[3].y), int(r3[4].x), int(r3[4].y), r3[5]])
	var prim: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var dcs: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var objs: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
	print("DRAW q=%d cam=%s prim=%d dc=%d objs=%d" % [q, (str(cam.global_position) if cam else "none"), prim, dcs, objs])
	get_tree().quit()
