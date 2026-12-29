extends Node
## Close-up of the player bike and rider, framed like the user's screen recording (behind, above).
## godot --path . scenes/bikeshot.tscn -- <tag> <quality> [dist] [height]
## IBS_RIDER=glb keeps the baked rider for an A/B. Prints every rider part with its size.

const OUT: = "res://build/"
var _sil_count: = 0


func _ready() -> void :
	var a: = OS.get_cmdline_user_args()
	var tag: = String(a[0]) if a.size() > 0 else "bike"
	var q: = int(a[1]) if a.size() > 1 else 2
	var dist: = float(a[2]) if a.size() > 2 else 4.4
	var high: = float(a[3]) if a.size() > 3 else 2.05
	GameState.set_setting("quality", q)
	var world: Node = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	var guard: = 0
	while world.get("bike") == null and guard < 900:
		guard += 1
		await get_tree().process_frame
	var bike: Node3D = world.bike
	var mdl: Node3D = bike.model if bike.get("model") else null
	for i in range(6):
		await get_tree().process_frame
	var cam: Camera3D = Camera3D.new()
	add_child(cam)
	var bp: = bike.global_position
	cam.global_position = bp + Vector3(0.0, high, dist)
	cam.look_at(bp + Vector3(0, 0.95, 0), Vector3.UP)
	cam.fov = 55.0
	cam.current = true
	# Step B A/B: IBS_PAINT_ROUGH / IBS_PAINT_SPEC rewrite only the paint materials (the ones built
	# with metallic 0.12) so a roughness or specular change can be measured on one build.
	var _pr: = OS.get_environment("IBS_PAINT_ROUGH")
	var _ps: = OS.get_environment("IBS_PAINT_SPEC")
	if mdl and (_pr != "" or _ps != ""):
		var _seen: = {}
		var _np: = 0
		for _n in mdl.find_children("*", "MeshInstance3D", true, false):
			var _mi: MeshInstance3D = _n
			var _mats: Array = []
			if _mi.material_override:
				_mats.append(_mi.material_override)
			if _mi.mesh:
				for _si in range(_mi.mesh.get_surface_count()):
					var _sm = _mi.mesh.surface_get_material(_si)
					if _sm:
						_mats.append(_sm)
			for _m in _mats:
				if _m is StandardMaterial3D and not _seen.has(_m.get_instance_id()):
					_seen[_m.get_instance_id()] = true
					var _st: StandardMaterial3D = _m
					if absf(_st.metallic - 0.12) < 0.001:
						if _pr != "":
							_st.roughness = float(_pr)
						if _ps != "":
							_st.metallic_specular = float(_ps)
						_np += 1
		print("PAINTAB rough=", _pr, " spec=", _ps, " mats=", _np)
	if mdl:
		print("BIKESHOT model=", mdl.name, " pos=", bp, " rider_var=", mdl.get("rider"))
		for n in mdl.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = n
			if mi.mesh == null:
				continue
			var ab: = mi.get_aabb()
			print("  PART ", mi.name, " vis=", mi.visible, " size=(", snappedf(ab.size.x, 0.001), ",", snappedf(ab.size.y, 0.001), ",", snappedf(ab.size.z, 0.001), 
				") pos=", mi.global_position, " mat=", (mi.material_override.resource_name if mi.material_override else "-"))
	if OS.get_environment("IBS_UNDER") == "1":
		# what geometry is lying on the road under the bike?
		var box: = AABB(bp + Vector3( - 3.0, -0.6, -3.0), Vector3(6.0, 1.2, 6.0))
		for n in world.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = n
			if mi.mesh == null:
				continue
			var ab: = mi.global_transform * mi.get_aabb()
			if not ab.intersects(box):
				continue
			var alb: = "-"
			if mi.material_override is StandardMaterial3D:
				alb = str((mi.material_override as StandardMaterial3D).albedo_color)
			elif mi.mesh.get_surface_count() > 0:
				var m: = mi.mesh.surface_get_material(0)
				if m is StandardMaterial3D:
					alb = str((m as StandardMaterial3D).albedo_color)
			print("UNDER ", mi.get_path(), " size=(", snappedf(ab.size.x, 0.01), ",", snappedf(ab.size.y, 0.01), ",", snappedf(ab.size.z, 0.01), 
				") pos=", ab.position, " albedo=", alb)
	if OS.get_environment("IBS_WIDTHS") == "1":
		# width profile of the bike body along its length, so a claim like "the tail is wider than
		# the tyre" can be checked in numbers instead of argued from a render
		var bm2: = world.find_child("Body_mesh", true, false) as MeshInstance3D
		if bm2 and bm2.mesh and bm2.mesh.get_surface_count() > 0:
			var xf: = bm2.global_transform
			var bands: = {}
			var tris: = 0
			for si in range(bm2.mesh.get_surface_count()):
				var arr: = bm2.mesh.surface_get_arrays(si)
				var vv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				tris += vv.size()
				for v in vv:
					var p: = xf * v
					var key: = int(floor((p.z - bp.z) / 0.15))
					var w: = absf(p.x - bp.x)
					bands[key] = maxf(float(bands.get(key, 0.0)), w)
			print("WIDTH surfaces=", bm2.mesh.get_surface_count(), " verts=", tris)
			var keys: = bands.keys()
			keys.sort()
			for k in keys:
				print("WIDTH z=", snappedf(float(k) * 0.15, 0.01), " full_w=", snappedf(float(bands[k]) * 2.0, 0.001))
	for i in range(6):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if OS.get_environment("IBS_SILHOUETTE") != "":
		# Silhouette pass: everything in the frame flat white, the rider flat black, no shading and
		# no sky. If the black shape alone does not read as "a person sitting on a bike", the shape
		# is wrong - colour and lighting cannot save it.
		var black: = StandardMaterial3D.new()
		black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		black.albedo_color = Color(0, 0, 0)
		var white: = StandardMaterial3D.new()
		white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		white.albedo_color = Color(1, 1, 1)
		var grey: = StandardMaterial3D.new()
		grey.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		grey.albedo_color = Color(0.35, 0.35, 0.35)
		var rnode: Node = mdl.get("rider")
		print("SIL start rider=", rnode)
		var env: = Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(1, 1, 1)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(1, 1, 1)
		env.ambient_light_energy = 1.0
		env.fog_enabled = false
		if world.get("hud"):
			world.hud.visible = false
		var we: = WorldEnvironment.new()
		we.environment = env
		add_child(we)
		for n in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
			var gi: = n as GeometryInstance3D
			var is_rider: = false
			if rnode != null:
				is_rider = (gi == rnode) or rnode.is_ancestor_of(gi)
			var is_bike: = (gi == bike) or bike.is_ancestor_of(gi)
			gi.material_override = black if is_rider else (grey if is_bike else white)
			_sil_count += 1

		print("SIL applied=", _sil_count)
		for i2 in range(3):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
	var img: = get_viewport().get_texture().get_image()
	print("BIKESHOT ", tag, " image=", img.get_width(), "x", img.get_height(), " saved=", img.save_png(OUT + "q_%s.png" % tag))
	get_tree().quit()
