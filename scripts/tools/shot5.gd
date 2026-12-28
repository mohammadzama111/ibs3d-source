extends Node
## Free camera still: godot --path . scenes/shot5.tscn -- <quality> <tag> <px> <py> <pz> <tx> <ty> <tz>

const OUT: = "res://build/"

func _ready() -> void:
	var t_start: = Time.get_ticks_msec()
	var a: = OS.get_cmdline_user_args()
	var q: = int(a[0]) if a.size() > 0 else 1
	var tag: = String(a[1]) if a.size() > 1 else "free"
	var p: = Vector3(float(a[2]), float(a[3]), float(a[4]))
	var t: = Vector3(float(a[5]), float(a[6]), float(a[7]))
	GameState.set_setting("quality", q)
	var want_bike: = OS.get_environment("IBS_BIKE")
	if want_bike != "":
		GameState.profile["selected"] = want_bike
	var world: Node = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	var guard: = 0
	while world.get("bike") == null and guard < 600:
		guard += 1
		await get_tree().process_frame
	if OS.get_environment("IBS_WIND") == "1":
		for n in world.find_children("*", "MeshInstance3D", true, false):
			var mi5: MeshInstance3D = n
			if mi5.mesh == null:
				continue
			var ab5: = mi5.get_aabb()
			if ab5.size.y > 6.0:
				continue
			var tris: = 0
			var down: = 0
			for si in range(mi5.mesh.get_surface_count()):
				var arr5: = mi5.mesh.surface_get_arrays(si)
				var vv: PackedVector3Array = arr5[Mesh.ARRAY_VERTEX]
				var i5: = 0
				while i5 + 2 < vv.size():
					var nrm: = (vv[i5 + 1] - vv[i5]).cross(vv[i5 + 2] - vv[i5])
					if nrm.length() > 0.000001:
						tris += 1
						if nrm.normalized().y > 0.3:
							down += 1
					i5 += 3
			if tris > 0 and down * 100 / tris >= 40:
				print("WIND ", mi5.name, " down=", down, "/", tris, " xz=", "%.0f x %.0f" % [ab5.size.x, ab5.size.z], " y=", "%.2f" % ab5.size.y)
		for n in world.find_children("*", "MultiMeshInstance3D", true, false):
			var mm5: MultiMeshInstance3D = n
			if mm5.multimesh == null or mm5.multimesh.mesh == null:
				continue
			var ab6: = mm5.get_aabb()
			if ab6.size.y > 6.0:
				continue
			var tris2: = 0
			var down2: = 0
			for si in range(mm5.multimesh.mesh.get_surface_count()):
				var arr6: = mm5.multimesh.mesh.surface_get_arrays(si)
				var vv2: PackedVector3Array = arr6[Mesh.ARRAY_VERTEX]
				var i6: = 0
				while i6 + 2 < vv2.size():
					var nrm2: = (vv2[i6 + 1] - vv2[i6]).cross(vv2[i6 + 2] - vv2[i6])
					if nrm2.length() > 0.000001:
						tris2 += 1
						if nrm2.normalized().y > 0.3:
							down2 += 1
					i6 += 3
			if tris2 > 0 and down2 * 100 / tris2 >= 40:
				print("WIND ", mm5.name, " (MM) down=", down2, "/", tris2, " xz=", "%.0f x %.0f" % [ab6.size.x, ab6.size.z], " y=", "%.2f" % ab6.size.y)
	if OS.get_environment("IBS_MESHDUMP") == "1":
		var rows: Array = []
		for n in world.find_children("*", "MeshInstance3D", true, false):
			var mi4: MeshInstance3D = n
			if mi4.mesh == null:
				continue
			var ab: = mi4.get_aabb()
			var sz: = ab.size
			var mats: Array = []
			for si in range(mi4.mesh.get_surface_count()):
				var m4: Material = mi4.mesh.surface_get_material(si)
				var txt: = "-"
				if m4 is StandardMaterial3D and (m4 as StandardMaterial3D).albedo_texture:
					var im: = (m4 as StandardMaterial3D).albedo_texture.get_image()
					txt = "%dx%d" % [im.get_width(), im.get_height()] if im else "?"
				mats.append("%s[%s]" % [m4.resource_name if m4 else "null", txt])
			rows.append([sz.x * sz.z, mi4.name, sz.x, sz.y, sz.z, mi4.position.y, mats])
		for n in world.find_children("*", "MultiMeshInstance3D", true, false):
			var mm4: MultiMeshInstance3D = n
			if mm4.multimesh == null or mm4.multimesh.mesh == null:
				continue
			var ab2: = mm4.get_aabb()
			var sz2: = ab2.size
			var mats2: Array = []
			for si in range(mm4.multimesh.mesh.get_surface_count()):
				var m5: Material = mm4.multimesh.mesh.surface_get_material(si)
				var txt2: = "-"
				if m5 is StandardMaterial3D and (m5 as StandardMaterial3D).albedo_texture:
					var im2: = (m5 as StandardMaterial3D).albedo_texture.get_image()
					txt2 = "%dx%d" % [im2.get_width(), im2.get_height()] if im2 else "?"
				mats2.append("%s[%s]" % [m5.resource_name if m5 else "null", txt2])
			rows.append([sz2.x * sz2.z, mm4.name + " (MM)", sz2.x, sz2.y, sz2.z, mm4.position.y, mats2])
		rows.sort_custom(func(x, y): return x[0] > y[0])
		var shown: = 0
		for i in range(rows.size()):
			var r4: Array = rows[i]
			if r4[3] > 6.0:
				continue
			print("FLAT ", shown, " ", r4[1], " xz=", "%.0f x %.0f" % [r4[2], r4[4]], " y=", "%.2f" % r4[3], " posy=", "%.2f" % r4[5], " mats=", r4[6])
			shown += 1
			if shown >= 40:
				break
	if OS.get_environment("IBS_LOADTIME") == "1":
		var t_bike: = Time.get_ticks_msec()
		var mesh_count: = 0
		var tri_count: = 0
		for n in world.find_children("*", "MeshInstance3D", true, false):
			mesh_count += 1
			var mi2: MeshInstance3D = n
			if mi2.mesh:
				for si in range(mi2.mesh.get_surface_count()):
					var arr2: = mi2.mesh.surface_get_arrays(si)
					var v2: PackedVector3Array = arr2[Mesh.ARRAY_VERTEX]
					tri_count += int(v2.size() / 3)
		var lab_n: int = world.find_children("*", "Label3D", true, false).size()
		var light_n: int = world.find_children("*", "Light3D", true, false).size()
		var heavy: Array = []
		for n in world.find_children("*", "MeshInstance3D", true, false):
			var mi3: MeshInstance3D = n
			var t3: int = 0
			var inst: int = 1
			if mi3.mesh:
				for si in range(mi3.mesh.get_surface_count()):
					var arr3: = mi3.mesh.surface_get_arrays(si)
					t3 += int((arr3[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3)
			heavy.append([t3 * inst, mi3.name, t3, inst])
		for n in world.find_children("*", "MultiMeshInstance3D", true, false):
			var mm: MultiMeshInstance3D = n
			if mm.multimesh and mm.multimesh.mesh:
				var t4: int = 0
				for si in range(mm.multimesh.mesh.get_surface_count()):
					var arr4: = mm.multimesh.mesh.surface_get_arrays(si)
					t4 += int((arr4[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3)
				heavy.append([t4 * mm.multimesh.instance_count, mm.name, t4, mm.multimesh.instance_count])
		heavy.sort_custom(func(x, y): return x[0] > y[0])
		for i in range(mini(12, heavy.size())):
			print("HEAVY ", i, " ", heavy[i][1], " tris=", heavy[i][2], " inst=", heavy[i][3], " total=", heavy[i][0])
		for n in world.find_children("*", "MultiMeshInstance3D", true, false):
			var mm2: MultiMeshInstance3D = n
			if mm2.multimesh and mm2.multimesh.instance_count > 200:
				var pn: String = mm2.get_parent().name if mm2.get_parent() != null else "?"
				var rp2: String = mm2.multimesh.mesh.resource_path if mm2.multimesh.mesh else "?"
				print("MMINFO ", mm2.name, " parent=", pn, " count=", mm2.multimesh.instance_count, " mesh=", rp2)
		var mats: Dictionary = {}
		var texs: Dictionary = {}
		for n in world.find_children("*", "MeshInstance3D", true, false):
			var mi5: MeshInstance3D = n
			if mi5.mesh == null:
				continue
			for si in range(mi5.mesh.get_surface_count()):
				var m5: Material = mi5.mesh.surface_get_material(si)
				if m5 != null:
					mats[m5.get_instance_id()] = true
					if m5 is StandardMaterial3D:
						var sm5: StandardMaterial3D = m5
						for tx in [sm5.albedo_texture, sm5.emission_texture, sm5.normal_texture]:
							if tx != null:
								texs[tx.get_instance_id()] = true
		for tx in texs.keys():
			var t5: Texture2D = instance_from_id(tx)
			if t5 != null:
				var im5: Image = t5.get_image()
				print("TEXINFO ", t5.resource_path if t5.resource_path != "" else "(generated)", " size=", (im5.get_size() if im5 else "?"), " fmt=", (im5.get_format() if im5 else "?"), " compressed=", (im5.is_compressed() if im5 else "?"))
		var shown: int = 0
		for n in world.find_children("*", "MeshInstance3D", true, false):
			var mi7: MeshInstance3D = n
			if String(mi7.name).begins_with("@") and shown < 6:
				shown += 1
				print("SAMPLE name=", mi7.name, " parent=", (mi7.get_parent().name if mi7.get_parent() else "?"), " mesh=", (mi7.mesh.resource_path if mi7.mesh else "?"), " surf=", (mi7.mesh.get_surface_count() if mi7.mesh else -1), " vis=", mi7.visible)
		var groups: Dictionary = {}
		for n in world.find_children("*", "MeshInstance3D", true, false):
			var mi6: MeshInstance3D = n
			var key: String = String(mi6.name)
			if key.begins_with("@"):
				key = "@" + String(mi6.mesh.resource_path).get_file() if mi6.mesh else key
			if not groups.has(key):
				groups[key] = [0, 0]
			groups[key][0] += 1
			if mi6.mesh:
				var t6: int = 0
				for si in range(mi6.mesh.get_surface_count()):
					var a6: = mi6.mesh.surface_get_arrays(si)
					t6 += int((a6[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3)
				groups[key][1] += t6
		var gl: Array = []
		for k in groups.keys():
			gl.append([groups[k][0], k, groups[k][1]])
		gl.sort_custom(func(x, y): return x[0] > y[0])
		for i in range(mini(14, gl.size())):
			print("GROUP ", gl[i][1], " nodes=", gl[i][0], " tris=", gl[i][2])
		var probe_pt: = Vector3(150.0, 120.0, -1080.0)
		for n in world.find_children("*", "MeshInstance3D", true, false):
			var mi8: MeshInstance3D = n
			if mi8.mesh == null:
				continue
			var ab: AABB = mi8.mesh.get_aabb()
			var gx: Transform3D = mi8.global_transform
			var wab: AABB = gx * ab
			if wab.has_point(probe_pt):
				var m8: Material = mi8.material_override
				if m8 == null and mi8.mesh.get_surface_count() > 0:
					m8 = mi8.mesh.surface_get_material(0)
				var c8: String = "?"
				if m8 is StandardMaterial3D:
					c8 = str((m8 as StandardMaterial3D).albedo_color)
				print("COVERS ", mi8.name, " aabb=", wab, " mat=", c8, " tris=", mi8.mesh.get_faces().size() / 3)
		print("COUNTS multimesh=", world.find_children("*", "MultiMeshInstance3D", true, false).size(), " label3d=", world.find_children("*", "Label3D", true, false).size(), " meshinst=", world.find_children("*", "MeshInstance3D", true, false).size())
		print("MATS unique_materials=", mats.size(), " unique_textures=", texs.size())
		print("LOADTIME bike_ms=", t_bike - t_start, " nodes=", Performance.get_monitor(Performance.OBJECT_NODE_COUNT), " res=", Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT), " mem_static_mb=", snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1), " meshes=", mesh_count, " tris=", tri_count, " labels=", lab_n, " lights=", light_n)
	if world.get("hud"):
		world.hud.visible = false
	if a.size() > 8:
		world.clock.hours = float(a[8])
		for i in range(20):
			await get_tree().process_frame
		print("CLOCK ", world.clock.time_string())
		var gnode: Node = world.builder.root.get_node_or_null("CityShopBoardGlow")
		print("NIGHTDBG glow=", gnode, " vis=", (gnode.visible if gnode else "none"), " lit=", world._facade_lit)
		if gnode != null and gnode is MeshInstance3D:
			var mi: MeshInstance3D = gnode
			print("GLOWMESH surf=", mi.mesh.get_surface_count() if mi.mesh else -1, " aabb=", (mi.mesh.get_aabb() if mi.mesh else "none"), " mat=", mi.material_override)
	var sunn: Variant = world.get("sun")
	if sunn != null:
		var s3: DirectionalLight3D = sunn
		var sm: = OS.get_environment("IBS_SHADOWMODE")
		if sm != "":
			s3.directional_shadow_mode = int(sm)
		var sd: = OS.get_environment("IBS_SHADOWDIST")
		if sd != "":
			s3.directional_shadow_max_distance = float(sd)
		var sb: = OS.get_environment("IBS_BIAS")
		if sb != "":
			s3.shadow_bias = float(sb)
		var sop: = OS.get_environment("IBS_SHADOWOP")
		if sop != "":
			s3.shadow_opacity = float(sop)
		var snb: = OS.get_environment("IBS_NBIAS")
		if snb != "":
			s3.shadow_normal_bias = float(snb)
		print("SUNCFG mode=", s3.directional_shadow_mode, " dist=", s3.directional_shadow_max_distance, " bias=", s3.shadow_bias, " nbias=", s3.shadow_normal_bias, " op=", s3.shadow_opacity, " enabled=", s3.shadow_enabled, " vis=", s3.visible)
	if a.size() > 9 and world.get("bike"):
		# put the bike where the camera is, so night shots include its headlight and the lamps that
		# actually get lit (the light pool follows the bike, not the camera)
		world.bike.teleport(Vector3(p.x, WorldLayout.mountain_height(p.x, p.z) + 0.7, p.z), 0.0)
		for i in range(30):
			await get_tree().process_frame
	var hide_nm: = OS.get_environment("IBS_HIDE")
	if hide_nm != "":
		for part in hide_nm.split("|"):
			var hn: Node = world.get_node_or_null(part)
			if hn == null:
				for c in world.find_children(part, "", true, false):
					hn = c
					break
			if hn != null:
				hn.visible = false
				print("HIDDEN ", part)
			else:
				print("HIDE_MISS ", part)
	if OS.get_environment("IBS_NAMES") == "1":
		for m in world.find_children("*", "Node3D", true, false):
			var nm: String = m.name
			var low: String = nm.to_lower()
			if low.contains("bus") or low.contains("truck") or low.contains("traffic") or low.contains("car") or low.contains("park") or low.contains("vehicle"):
				print("NODE ", world.get_path_to(m), " pos=", (m as Node3D).global_position)
	var vk: = OS.get_environment("IBS_VEH")
	if vk != "":
		var tn: Node = world.get_node_or_null("Traffic")
		if tn != null:
			tn.visible = false
		var vv: = TrafficVehicle.new()
		vv.setup(vk, PackedVector3Array([Vector3(0, 0.02, 40), Vector3(0, 0.02, 20)]), 0.0, 0.0)
		vv.set_physics_process(false)
		world.add_child(vv)
		vv.global_position = Vector3(0, 0.02, 40)
		vv.rotation.y = deg_to_rad(90)
		print("VEH ", vk, " at ", vv.global_position)
	var probe_pt: = Vector3(180, 60, -1110)
	var pa: = OS.get_environment("IBS_PROBEAT")
	if pa != "":
		var pb: = pa.split(",")
		probe_pt = Vector3(float(pb[0]), float(pb[1]), float(pb[2]))
	for m in world.find_children("*", "MeshInstance3D", true, false):
		var gi: = m as MeshInstance3D
		if gi.mesh == null:
			continue
		var bb: AABB = gi.global_transform * gi.mesh.get_aabb()
		if not bb.has_point(probe_pt):
			continue
		var matn: = "none"
		var sm: = gi.mesh.get_surface_count()
		if sm > 0:
			var mm: = gi.mesh.surface_get_material(0)
			if mm != null:
				matn = mm.resource_name
				if mm is StandardMaterial3D:
					var smm: = mm as StandardMaterial3D
					matn += " alb=" + str(smm.albedo_color) + " vc=" + str(smm.vertex_color_use_as_albedo) + " tex=" + str(smm.albedo_texture != null) + " em=" + str(smm.emission_enabled) + str(smm.emission)
		if gi.name == "MountainTerrain":
			var fmt: int = gi.mesh.surface_get_format(0)
			print("FMT hascolor=", (fmt & Mesh.ARRAY_FORMAT_COLOR) != 0, " hasuv=", (fmt & Mesh.ARRAY_FORMAT_TEX_UV) != 0)
			var arr: = gi.mesh.surface_get_arrays(0)
			var cc: PackedColorArray = arr[Mesh.ARRAY_COLOR]
			print("COLN=", cc.size(), " first=", cc[0], " mid=", cc[cc.size() / 2])
			var vv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			print("OVR=", gi.material_override, " OVLY=", gi.material_overlay, " CASTSH=", gi.cast_shadow, " LAYERS=", gi.layers)
			print("VN=", vv.size(), " ymax=", vv[0].y)
		print("PROBE ", gi.name, " parent=", gi.get_parent().name, " surf=", sm, " mat=", matn, " bb=", bb)
	var fd: = OS.get_environment("IBS_FOGDENS")
	if fd != "":
		var e2: = world.get_viewport().world_3d.environment
		if e2 != null:
			e2.fog_density = float(fd)
			print("FOGDENS ", e2.fog_density, " mode=", e2.fog_mode)
	if OS.get_environment("IBS_HIDEAWNING") == "1":
		for nm in ["CityAwnings", "CityAwningShade"]:
			var an: Node = world.builder.root.get_node_or_null(nm)
			if an != null:
				an.visible = false
		print("AWNINGS HIDDEN")
	if OS.get_environment("IBS_HIDEBIKE") == "1" and world.get("bike"):
		world.bike.visible = false
		for i in range(4):
			await get_tree().process_frame
		print("BIKE HIDDEN")
	var bpos: = OS.get_environment("IBS_BIKEPOS")
	if bpos != "" and world.get("bike"):
		var bpv: PackedStringArray = bpos.split(",")
		var bx: float = float(bpv[0])
		var bz: float = float(bpv[2])
		world.bike.teleport(Vector3(bx, WorldLayout.mountain_height(bx, bz) + 0.7, bz), 0.0)
		for i in range(30):
			await get_tree().process_frame
		print("BIKEPOS ", world.bike.global_position)
	if a.size() > 10:
		var spots: Array = world.builder.lamp_spots
		print("LAMPSPOTS ", spots.size())
		var sl: Array = world._street_lights
		print("LIGHTDBG count=", sl.size())
		if OS.get_environment("IBS_LAMPTEST") == "1" and sl.size() > 0:
			var lt: OmniLight3D = sl[0]
			lt.global_position = Vector3(3.0, 5.0, 58.0)
			lt.light_energy = 8.0
			lt.omni_range = 30.0
			lt.visible = true
			print("LAMPTEST moved light0 to ", lt.global_position)
		for i in range(mini(3, sl.size())):
			var l3: OmniLight3D = sl[i]
			print("LIGHTDBG ", i, " pos=", l3.global_position, " e=", l3.light_energy, " vis=", l3.visible, " range=", l3.omni_range)
		var bp0: Vector3 = world.bike.global_position
		var near: Array = []
		for sp0 in spots:
			var spv: Vector3 = sp0
			near.append([spv.distance_to(bp0), spv])
		near.sort_custom(func(x, y): return x[0] < y[0])
		for i in range(mini(3, near.size())):
			print("LAMPNEAR ", near[i][0], " ", near[i][1])
		var bpp: Vector3 = world.bike.global_position
		print("BIKE ", bpp)
		var n: = 0
		for sp in spots:
			if absf(sp.z - bpp.z) <= 220.0:
				print("NEARSPOT ", sp, " d=", sp.distance_to(bpp))
				n += 1
				if n >= 4:
					break
		var nv: = 0
		for c in world.find_children("*", "TrafficVehicle", true, false):
			if c is TrafficVehicle:
				var tv: TrafficVehicle = c
				var d: = tv.global_position.distance_to(p)
				nv += 1
				print("VEH ", tv.name, " kind=", tv.kind, " pos=", tv.global_position, " d=", d)
				for ch in tv.get_children():
					if ch is MeshInstance3D:
						print("   MESH ", ch.name, " vis=", ch.visible, " aabb=", ch.get_aabb(), " layers=", ch.layers)
		print("VEHICLES_NEAR ", nv)
		for l in world._street_lights:
			print("LIGHT ", l.global_position, " e=", l.light_energy, " vis=", l.visible)
	if OS.get_environment("IBS_TESTBOX") != "":
		var tb: = MeshInstance3D.new()
		var tbm: = BoxMesh.new()
		tbm.size = Vector3(6.0, 6.0, 3.0)
		tb.mesh = tbm
		tb.position = Vector3( - 54.0, 4.0, - 6.0)
		var tmat: = StandardMaterial3D.new()
		tmat.albedo_color = Color(0.85, 0.25, 0.2)
		tb.material_override = tmat
		add_child(tb)
		print("TESTBOX added at ", tb.position)
	if OS.get_environment("IBS_INSPECT") == "1":
		print("FVS=", ProjectSettings.get_setting("rendering/shading/overrides/force_vertex_shading"))
		var am: StandardMaterial3D = world.builder.mat_asphalt
		print("ASPHALT mode=", am.shading_mode, " vc=", am.vertex_color_use_as_albedo, " rough=", am.roughness, " albedo=", am.albedo_color)
		var cnt: = 0
		for ch in world.builder.root.get_children():
			if ch is MeshInstance3D:
				var m2: Mesh = ch.mesh
				var vn: = 0
				var tri: = 0
				for si in range(m2.get_surface_count()):
					var arr: = m2.surface_get_arrays(si)
					var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
					vn += vs.size()
					var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
					tri += (idx.size() / 3) if idx.size() > 0 else (vs.size() / 3)
				print("MESH ", ch.name, " surf=", m2.get_surface_count(), " verts=", vn, " tris=", tri, " aabb=", m2.get_aabb())
				cnt += 1
				if cnt > 45:
					break
		get_tree().quit()
		return
	if OS.get_environment("IBS_LOWLIGHT") != "":
		var lp: PackedStringArray = OS.get_environment("IBS_LOWLIGHT").split(",")
		var lt2: OmniLight3D = world._street_lights[0]
		lt2.global_position = Vector3(float(lp[0]), float(lp[1]), float(lp[2]))
		lt2.light_energy = 8.0
		lt2.omni_range = 20.0
		lt2.visible = true
		print("LOWLIGHT at ", lt2.global_position)
		for i in range(20):
			await get_tree().process_frame
	if OS.get_environment("IBS_ROADTEST") == "1":
		var ra: StandardMaterial3D = world.builder.mat_asphalt
		ra.albedo_color = Color(0.85, 0.85, 0.85)
		ra.roughness = 0.5
		print("ROADTEST asphalt -> white, rough 0.5")
	var cam: = Camera3D.new()
	cam.fov = 60.0
	cam.near = 0.1
	cam.far = 800.0
	add_child(cam)
	cam.global_position = p
	cam.look_at(t, Vector3.UP)
	cam.make_current()
	for i in range(6):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if OS.get_environment("IBS_LOADTIME") == "1":
		print("LOADTIME firstframe_ms=", Time.get_ticks_msec() - t_start, " draw_objs=", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), " prims=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " tex_mb=", snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, 0.1))
	var img: = get_viewport().get_texture().get_image()
	var rp: = OS.get_environment("IBS_ROADPROBE")
	if rp != "":
		var pts: Array = []
		var names: Array = []
		if rp == "auto":
			var spots: Array = world.builder.lamp_spots
			var best: Array = []
			for s0 in spots:
				var sv: Vector3 = s0
				best.append([sv.distance_to(p), sv])
			best.sort_custom(func(x, y): return x[0] < y[0])
			var la: Vector3 = best[0][1]
			var lb: Vector3 = la
			for e in best:
				var ev: Vector3 = e[1]
				if absf(ev.x - la.x) < 1.0 and absf(ev.z - la.z) > 12.0:
					lb = ev
					break
			var inward: float = -3.0 if la.x > 0.0 else 3.0
			pts.append(Vector3(la.x + inward, 0.02, la.z))
			names.append("A_under_lamp")
			pts.append(Vector3(la.x + inward, 0.02, (la.z + lb.z) * 0.5))
			names.append("B_between_lamps")
			pts.append(Vector3(la.x + inward, 0.02, (la.z + lb.z) * 0.5 + 1.5))
			names.append("C_offset")
			print("PROBE lamps la=", la, " lb=", lb)
		else:
			for pair in rp.split(";"):
				var xy: PackedStringArray = pair.split(",")
				if xy.size() >= 3:
					pts.append(Vector3(float(xy[0]), float(xy[1]), float(xy[2])))
				else:
					pts.append(Vector3(float(xy[0]), 0.02, float(xy[1])))
				names.append("P%d" % (pts.size() - 1))
		for li in range(world._street_lights.size()):
			var l4: OmniLight3D = world._street_lights[li]
			print("LIGHT ", li, " pos=", l4.global_position, " e=", l4.light_energy, " vis=", l4.visible, " range=", l4.omni_range, " att=", l4.omni_attenuation, " cull=", l4.light_cull_mask, " layers=", l4.layers)
		var sums: Array = []
		for i in range(pts.size()):
			sums.append(_sample_px(cam, img, pts[i], names[i]))
		if sums.size() >= 2 and sums[1] > 0.0:
			print("PROBE ratioA_over_B=", snappedf(sums[0] / sums[1], 0.001))
	if OS.get_environment("IBS_HEADPROBE") == "1":
		var bestv: TrafficVehicle = null
		var bd: = 9999.0
		for c in world.find_children("*", "TrafficVehicle", true, false):
			if c is TrafficVehicle:
				var tv2: TrafficVehicle = c
				var d2: = tv2.global_position.distance_to(p)
				if d2 < bd:
					bd = d2
					bestv = tv2
		if bestv != null:
			var fwd: Vector3 = - bestv.global_transform.basis.z
			fwd.y = 0.0
			fwd = fwd.normalized()
			print("HEADPROBE veh=", bestv.name, " kind=", bestv.kind, " pos=", bestv.global_position, " d=", bd)
			_sample_px(cam, img, bestv.global_position + fwd * 5.0 + Vector3(0, 0.02 - bestv.global_position.y, 0), "H5")
			_sample_px(cam, img, bestv.global_position + fwd * 10.0 + Vector3(0, 0.02 - bestv.global_position.y, 0), "H10")
			for ch in bestv.get_children():
				if ch is SpotLight3D:
					var sl3: SpotLight3D = ch
					print("HEADLIGHT ", ch.name, " e=", sl3.light_energy, " range=", sl3.spot_range, " vis=", sl3.visible, " ang=", sl3.spot_angle)
	print("shot ", tag, " -> ", img.save_png(OUT + "q_%s.png" % tag))
	get_tree().quit()

func _sample_px(cam: Camera3D, img: Image, wp: Vector3, label: String) -> float:
	if cam.is_position_behind(wp):
		print("PROBE ", label, " BEHIND camera ", wp)
		return 0.0
	var sp: Vector2 = cam.unproject_position(wp)
	var vr: Vector2 = get_viewport().get_visible_rect().size
	if vr.x > 0.0 and vr.y > 0.0:
		sp = Vector2(sp.x * (float(img.get_width()) / vr.x), sp.y * (float(img.get_height()) / vr.y))
	var r: = 4
	var acc: = Vector3.ZERO
	var n: = 0
	for dy in range( - r, r + 1):
		for dx in range( - r, r + 1):
			var x: int = int(sp.x) + dx
			var y: int = int(sp.y) + dy
			if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
				continue
			var c: = img.get_pixel(x, y)
			acc += Vector3(c.r, c.g, c.b)
			n += 1
	if n == 0:
		print("PROBE ", label, " OFFScreen ", sp)
		return 0.0
	acc /= float(n)
	print("PROBE ", label, " world=", wp, " screen=", sp, " rgb=", snappedf(acc.x, 0.001), ",", snappedf(acc.y, 0.001), ",", snappedf(acc.z, 0.001), " sum=", snappedf(acc.x + acc.y + acc.z, 0.001))
	return acc.x + acc.y + acc.z
