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
	# IBS_RAYPIX="x,y;x,y;...": what surface is under those screen pixels. A pale slab in a frame can
	# be the model's own tray inside a merged building mesh, where no node name and no vertex colour
	# helps. The ray gives the world position, the normal and the node, so the fix (a dark plate at that
	# Y, a fascia on its edge) is built from a measured height instead of a guess.
	var rp: String = OS.get_environment("IBS_RAYPIX")
	if rp != "" and cam != null:
		for pair in rp.split(";"):
			var xy: PackedStringArray = pair.split(",")
			if xy.size() < 2:
				continue
			var spx: float = float(xy[0])
			var spy: float = float(xy[1])
			var o: Vector3 = cam.project_ray_origin(Vector2(spx, spy))
			var d: Vector3 = cam.project_ray_normal(Vector2(spx, spy))
			var best_t: float = 1e12
			var best_p: Vector3 = Vector3.ZERO
			var best_n: Vector3 = Vector3.ZERO
			var best_node: String = "none"
			var best_mat: String = "none"
			var best_surf: int = -1
			var best_uv: Vector2 = Vector2(-1, -1)
			var best_u: float = 0.0
			var best_v: float = 0.0
			var n_tris: int = 0
			var n_nodes: int = 0
			for n3 in world.find_children("*", "GeometryInstance3D", true, false):
				var gi4: GeometryInstance3D = n3
				if not gi4.is_visible_in_tree():
					continue
				# SHADOWS_ONLY nodes (the building shadow proxies) draw nothing on screen. The first
				# version of this tool reported them as hits, which pointed at invisible geometry.
				if gi4.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
					continue
				var m5: Mesh = null
				var xfs: Array = []
				if gi4 is MeshInstance3D:
					m5 = (gi4 as MeshInstance3D).mesh
					xfs.append(gi4.global_transform)
				elif gi4 is MultiMeshInstance3D and (gi4 as MultiMeshInstance3D).multimesh:
					var mm2: MultiMesh = (gi4 as MultiMeshInstance3D).multimesh
					m5 = mm2.mesh
					var xf3: Transform3D = gi4.global_transform
					for ii in range(mm2.instance_count):
						xfs.append(xf3 * mm2.get_instance_transform(ii))
				if m5 == null:
					continue
				n_nodes += 1
				for xfi in xfs:
					var inv: Transform3D = (xfi as Transform3D).affine_inverse()
					var lo: Vector3 = inv * o
					var ld: Vector3 = (inv.basis * d)
					for si2 in range(m5.get_surface_count()):
						var arr2: Array = m5.surface_get_arrays(si2)
						var vs: PackedVector3Array = arr2[Mesh.ARRAY_VERTEX]
						var uvs: PackedVector2Array = arr2[Mesh.ARRAY_TEX_UV] if arr2.size() > Mesh.ARRAY_TEX_UV and arr2[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
						var idx: PackedInt32Array = arr2[Mesh.ARRAY_INDEX] if arr2[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
						var tri: int = idx.size() / 3 if idx.size() > 0 else vs.size() / 3
						n_tris += tri
						for ti in range(tri):
							var i0: int = idx[ti * 3] if idx.size() > 0 else ti * 3
							var i1: int = idx[ti * 3 + 1] if idx.size() > 0 else ti * 3 + 1
							var i2: int = idx[ti * 3 + 2] if idx.size() > 0 else ti * 3 + 2
							var v0: Vector3 = vs[i0]
							var e1: Vector3 = vs[i1] - v0
							var e2: Vector3 = vs[i2] - v0
							var pv: Vector3 = ld.cross(e2)
							var det: float = e1.dot(pv)
							if absf(det) < 1e-8:
								continue
							var inv_det: float = 1.0 / det
							var tv: Vector3 = lo - v0
							var uu: float = tv.dot(pv) * inv_det
							if uu < 0.0 or uu > 1.0:
								continue
							var qv: Vector3 = tv.cross(e1)
							var vv: float = ld.dot(qv) * inv_det
							if vv < 0.0 or uu + vv > 1.0:
								continue
							var tt: float = e2.dot(qv) * inv_det
							if tt > 1e-4 and tt < best_t:
								best_t = tt
								best_u = uu
								best_v = vv
								if uvs.size() > 0:
									best_uv = uvs[i0] * (1.0 - uu - vv) + uvs[i1] * uu + uvs[i2] * vv
								var lp: Vector3 = lo + ld * tt
								best_p = xfi * lp
								var ln: Vector3 = e1.cross(e2).normalized()
								best_n = ((xfi as Transform3D).basis * ln).normalized()
								best_node = String(world.get_path_to(gi4))
								best_surf = si2
								var mt2: Material = m5.surface_get_material(si2)
								if gi4.material_override != null:
									mt2 = gi4.material_override
								if mt2 == null:
									best_mat = "null"
								elif mt2 is ShaderMaterial:
									var sh2: Shader = (mt2 as ShaderMaterial).shader
									best_mat = "Shader:" + (String(sh2.resource_path).get_file() if sh2 != null else "?")
								elif mt2 is StandardMaterial3D:
									var s3: StandardMaterial3D = mt2
									best_mat = "Std:%s shade=%d vcol=%s albedo=%s tex=%s transp=%d" % [String(s3.resource_path).get_file(), s3.shading_mode, str(s3.vertex_color_use_as_albedo), str(s3.albedo_color), (String(s3.albedo_texture.resource_path) if s3.albedo_texture != null else "none"), s3.transparency]
								else:
									best_mat = mt2.get_class() + ":" + String(mt2.resource_path).get_file()
			if best_node != "none":
				# the atlas texel under the hit UV: a pale pixel on screen is only the texture's fault
				# if the texel itself is pale, otherwise it is lighting or tonemapping
				if best_uv.x >= 0.0:
					var tm: Material = null
					for n4 in world.find_children("*", "GeometryInstance3D", true, false):
						var g4: GeometryInstance3D = n4
						if String(world.get_path_to(g4)) != best_node:
							continue
						var m6: Mesh = null
						if g4 is MeshInstance3D:
							m6 = (g4 as MeshInstance3D).mesh
						elif g4 is MultiMeshInstance3D and (g4 as MultiMeshInstance3D).multimesh:
							m6 = (g4 as MultiMeshInstance3D).multimesh.mesh
						if m6 != null and best_surf >= 0 and best_surf < m6.get_surface_count():
							tm = m6.surface_get_material(best_surf)
						break
					if tm is StandardMaterial3D and (tm as StandardMaterial3D).albedo_texture != null:
						var ti: Image = (tm as StandardMaterial3D).albedo_texture.get_image()
						if ti != null:
							if ti.is_compressed():
								ti.decompress()
							var tx: int = int(floor(best_uv.x * float(ti.get_width()))) % ti.get_width()
							var ty: int = int(floor(best_uv.y * float(ti.get_height()))) % ti.get_height()
							if tx < 0:
								tx += ti.get_width()
							if ty < 0:
								ty += ti.get_height()
							var tc: Color = ti.get_pixel(tx, ty)
							print("RAYUV (%d,%d) uv=(%.3f,%.3f) texel=(%d,%d) rgb=(%.2f,%.2f,%.2f) lum=%.1f" % [int(spx), int(spy), best_uv.x, best_uv.y, tx, ty, tc.r, tc.g, tc.b, 255.0 * (0.2126 * tc.r + 0.7152 * tc.g + 0.0722 * tc.b)])
				print("RAYPIX (%d,%d) hit=%s normal=(%.2f,%.2f,%.2f) dist=%.2f surf=%d node=%s mat=%s" % [int(spx), int(spy), str(best_p), best_n.x, best_n.y, best_n.z, best_t, best_surf, best_node, best_mat])
			else:
				print("RAYPIX (%d,%d) hit=none nodes=%d tris=%d" % [int(spx), int(spy), n_nodes, n_tris])
	var prim: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var dcs: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var objs: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
	print("DRAW q=%d cam=%s prim=%d dc=%d objs=%d" % [q, (str(cam.global_position) if cam else "none"), prim, dcs, objs])
	get_tree().quit()
