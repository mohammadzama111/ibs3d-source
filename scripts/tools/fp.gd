extends Node

var _dumped: = false
## Renders the real in-game camera (not a free camera): godot --path . scenes/fp.tscn -- <quality> <tag> <mode> [hour]
## env IBS_HUD=1 keeps the HUD in the shot.

func _ready() -> void:
	var a: = OS.get_cmdline_user_args()
	var q: = int(a[0]) if a.size() > 0 else 1
	var tag: = String(a[1]) if a.size() > 1 else "fp"
	var m: = int(a[2]) if a.size() > 2 else 3
	GameState.set_setting("quality", q)
	GameState.set_setting("camera_mode", m)
	var world: Node = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	var guard: = 0
	while world.get("bike") == null and guard < 900:
		guard += 1
		await get_tree().process_frame
	if world.get("hud") and OS.get_environment("IBS_HUD") != "1":
		world.hud.visible = false
	if a.size() > 3:
		world.clock.hours = float(a[3])
	for i in range(11):
		await get_tree().process_frame
	if OS.get_environment("IBS_HUD") == "1" and world.get("hud"):
		var h: Node = world.get("hud")
		var prev_end: = -1.0
		for nm in ["MiniMap", "InfoPanel", "BarsPanel"]:
			var hc: Control = h.find_child(nm, true, false)
			if hc == null:
				print("HUDRECT ", nm, " MISSING")
				continue
			var p0: = hc.global_position
			var p1: = p0 + hc.size
			var ov: = "none" if (prev_end < 0.0 or p0.y >= prev_end - 0.5) else "OVERLAP"
			print("HUDRECT ", nm, " y=", snappedf(p0.y, 0.1), "..", snappedf(p1.y, 0.1), " x=", snappedf(p0.x, 0.1), "..", snappedf(p1.x, 0.1), " gap_vs_prev=", ov)
			prev_end = p1.y
	var c: Node = world.get("cam")
	print("CAMMODE ", c.mode if c else -1, " name=", c.mode_name() if c else "none")
	var bike: Node = world.get("bike")
	if bike and bike.get("model"):
		var mdl: Node = bike.model
		print("RIDERVAR ", mdl.get("rider").name if mdl.get("rider") else "null", " vis=", mdl.get("rider").visible if mdl.get("rider") else "?")
		for n in mdl.find_children("Rider*", "MeshInstance3D", true, false):
			var mi: = n as MeshInstance3D
			print("  PART ", mi.name, " vis=", mi.visible, " gpos=", mi.global_position)
		print("BIKEPOS ", bike.global_position)
		if not _dumped:
			_dumped = true
			for dm_n in mdl.find_children("*", "MeshInstance3D", true, false):
				var dm_g: = dm_n as MeshInstance3D
				var dm_a: = dm_g.global_transform * dm_g.get_aabb()
				var dm_c: = dm_a.get_center()
				if absf(dm_c.x) < 0.55 and dm_c.y > 0.7 and dm_c.y < 1.6 and dm_c.z > 38.6 and dm_c.z < 40.6:
					print("DOMECAND ", dm_g.name, " vis=", dm_g.is_visible_in_tree(), " c=", dm_c)
		var fh: Node = mdl.get("fp_hands")
		print("FPHANDS ", "null" if fh == null else ("vis=" + str(fh.visible) + " pos=" + str((fh as Node3D).global_position)))
		if fh:
			for n in fh.find_children("*", "MeshInstance3D", true, false):
				var g: = n as MeshInstance3D
				print("  HAND ", g.name, " vis=", g.visible, " gpos=", g.global_position, " aabb=", g.get_aabb())
	var tr: Node = world.get("traffic")
	if tr:
		var arr: Array = tr.get("vehicles")
		var rows: Array = []
		for v in arr:
			var vn: Node3D = v
			rows.append([vn.global_position.distance_to(bike.global_position), vn.global_position])
		rows.sort_custom(func(x, y): return x[0] < y[0])
		print("VEHICLES ", arr.size())
		for i in range(min(6, rows.size())):
			print("  VEH ", rows[i][0], " ", rows[i][1])
	# NEARDUMP: what exactly is standing next to the bike?
	var tr2: Node = world.get("traffic")
	if tr2:
		for v in tr2.get("vehicles"):
			var vv: Node3D = v
			var dd: float = vv.global_position.distance_to(bike.global_position)
			if dd < 16.0:
				print("NEARVEH ", vv.name, " kind=", vv.get("kind"), " d=", snappedf(dd, 0.1), " pos=", vv.global_position, " fwd=", - vv.global_transform.basis.z)
	var bp: Vector3 = bike.global_position
	for n2 in world.find_children("*", "MeshInstance3D", true, false):
		var m2: MeshInstance3D = n2
		var gp: Vector3 = m2.global_position
		if Vector2(gp.x - bp.x, gp.z - bp.z).length() > 14.0:
			continue
		var chain: = String(m2.get_path())
		if chain.contains("Traffic") or chain.contains("Bike") or chain.contains("HUD"):
			continue
		print("NEARPROP ", chain, " pos=", gp, " aabb=", m2.get_aabb())
	# IBS_CARSHOT=1: park the camera beside the nearest traffic vehicle so its shape can be judged
	if OS.get_environment("IBS_CARSHOT") == "1" and tr2:
		var near_v: Node3D = null
		var best_d: = 1.0e9
		for v in tr2.get("vehicles"):
			var vv: Node3D = v
			var dd: float = vv.global_position.distance_to(bike.global_position)
			if dd < best_d:
				best_d = dd
				near_v = vv
		if near_v and OS.get_environment("IBS_CARONLY") == "1":
			for v in tr2.get("vehicles"):
				if v != near_v:
					var o: Node3D = v
					o.visible = false
		if near_v:
			var cam2: Camera3D = Camera3D.new()
			world.add_child(cam2)
			cam2.fov = 50.0
			var off: Vector3 = near_v.global_transform.basis.x * 4.6 + Vector3(0, 2.6, 0)
			if OS.get_environment("IBS_CARSHOT") == "2":
				off = near_v.global_transform.basis.z * 6.0 + Vector3(0, 1.7, 0)
			cam2.global_position = near_v.global_position + off
			cam2.look_at(near_v.global_position + Vector3(0, 0.8, 0), Vector3.UP)
			cam2.current = true
			print("CARSHOT ", near_v.name, " kind=", near_v.get("kind"))
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img: = get_viewport().get_texture().get_image()
	print("shot ", tag, " -> ", img.save_png("res://build/q_%s.png" % tag))
	get_tree().quit()
