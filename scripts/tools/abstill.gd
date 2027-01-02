extends Node
## Deterministic A/B still: the world frozen before the first physics tick, so the camera is at the
## exact spawn pose and nothing has moved. godot --path . scenes/abstill.tscn -- <tag> <quality> <hour>
## Saves res://build/ab_<tag>.png

func _find_env(n: Node) -> WorldEnvironment:
	if n is WorldEnvironment:
		return n as WorldEnvironment
	for c in n.get_children():
		var r: = _find_env(c)
		if r != null:
			return r
	return null


func _ready() -> void :
	var a: = OS.get_cmdline_user_args()
	var tag: = String(a[0]) if a.size() > 0 else "ab"
	var q: = int(a[1]) if a.size() > 1 else 2
	var hour: = float(a[2]) if a.size() > 2 else 10.0
	# freeze BEFORE the world exists: no physics tick ever runs, so the bike, traffic, pedestrians
	# and clouds are all at their build-time pose and the camera is at its spawn transform.
	Engine.time_scale = 0.0
	# particles need time to advance: a frozen world cannot show a dust wake. Only the still-proof hook
	# unfreezes, and it is opt-in through the same env var the emitter uses.
	if OS.has_environment("IBS_FXSHOW"):
		Engine.time_scale = 1.0
	GameState.set_setting("quality", q)
	var world: Node = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	var guard: = 0
	while world.get("bike") == null and guard < 2000:
		guard += 1
		await get_tree().process_frame
	if OS.get_environment("IBS_CLEARMAG") != "":
		# Is a bad pixel a surface or a hole? Nothing drawn means the clear colour shows through.
		# Paint it magenta: a hole turns magenta, a surface keeps its own colour.
		var we: = _find_env(world)
		if we != null and we.environment != null:
			we.environment.background_mode = Environment.BG_COLOR
			we.environment.background_color = Color(1.0, 0.0, 1.0)
	if world.get("hud"):
		world.hud.visible = false
	if world.get("clock"):
		world.clock.hours = hour
	# The settle loop dominates wall-clock time: llvmpipe draws this world at a few seconds per frame,
	# so twenty of them is minutes. IBS_SETTLE lets a quick verification shot use four frames; the
	# default stays at 20 so a full-quality proof shot is unchanged.
	var settle_env: = OS.get_environment("IBS_SETTLE")
	var settle: int = int(settle_env) if settle_env != "" else 20
	for i in range(settle):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	# IBS_HIDE=<keyword>: hide every geometry node whose path contains the keyword before the shot.
	# A pale band in a frame belongs to exactly one node; hiding candidates one at a time and measuring
	# the frame is how that node gets named instead of guessed.
	var hide_kw: String = OS.get_environment("IBS_HIDE")
	if hide_kw != "":
		var hid: int = 0
		for n in world.find_children("*", "GeometryInstance3D", true, false):
			var gi: GeometryInstance3D = n
			if String(world.get_path_to(gi)).to_lower().contains(hide_kw.to_lower()):
				gi.visible = false
				hid += 1
		print("HIDE ", hide_kw, " nodes=", hid)
	# IBS_HLMAT=<keyword> (2 Jan): paint every geometry node whose path contains the keyword in flat
	# magenta, so its share of the frame is a pixel count. The plain materials were ranked by
	# triangles, which said nothing about what covers the screen - 10,476 tris of kerb face turned out
	# to be under 100 px. This turns "which surface actually shows" into a number at the camera the
	# frames are judged from.
	var hl_kw: String = OS.get_environment("IBS_HLMAT")
	if hl_kw != "":
		var hlm: = StandardMaterial3D.new()
		hlm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hlm.albedo_color = Color(1, 0, 1, 1)
		var hn: int = 0
		for n in world.find_children("*", "GeometryInstance3D", true, false):
			var gi_hl: GeometryInstance3D = n
			if String(world.get_path_to(gi_hl)).to_lower().contains(hl_kw.to_lower()):
				gi_hl.material_override = hlm
				hn += 1
		print("HLMAT ", hl_kw, " nodes=", hn)
	# IBS_IDPASS=1: paint every top-level geometry node in its own flat colour, no lighting and no
	# texture, and print the legend. One render then names the node that owns a pale band: the pixels
	# that are pale in the normal frame are looked up in this frame, and the colour that fills them is
	# the owner. Six hide-renders become one.
	if OS.get_environment("IBS_IDPASS") != "":
		var idx_id: int = 0
		for n in world.get_children():
			if not (n is GeometryInstance3D):
				continue
			var gi: GeometryInstance3D = n
			var m: StandardMaterial3D = StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_color = Color8((idx_id * 37) % 251, (idx_id * 91) % 241, (idx_id * 53) % 239)
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			gi.material_override = m
			print("ID %d %s %d,%d,%d" % [idx_id, String(n.name), int(m.albedo_color.r8), int(m.albedo_color.g8), int(m.albedo_color.b8)])
			idx_id += 1
	# IBS_SHADOWDBG=1: print the actual sun/shadow state at shot time. An A/B with IBS_NOSHADOW came
	# back with ZERO changed pixels across the whole frame, which can mean "shadows are off" just as
	# easily as "nothing casts", and guessing between those two wastes a round.
	if OS.get_environment("IBS_SHADOWDBG") != "":
		var sn: Node = world.get("sun")
		if sn != null:
			var sl: DirectionalLight3D = sn
			print("SHADOWDBG sun visible=", sl.visible, " shadow_enabled=", sl.shadow_enabled,
				" energy=", sl.light_energy, " rot=", sl.rotation_degrees,
				" max_dist=", sl.directional_shadow_max_distance, " mode=", sl.directional_shadow_mode)
		else:
			print("SHADOWDBG sun is null on world")
		for _px in world.find_children("CityBuildingShadowProxies", "MultiMeshInstance3D", true, false):
			var _pmi: MultiMeshInstance3D = _px
			print("SHADOWDBG proxies count=", _pmi.multimesh.instance_count if _pmi.multimesh else -1,
				" cast=", _pmi.cast_shadow, " visible=", _pmi.visible)
	var cam: Node = world.get("cam")
	# IBS_CAMOFF="x,y,z" nudges the still camera (used to frame a shop board from a known distance);
	# the world itself does not move, so two shots with the same offset are still comparable
	var off_s: = OS.get_environment("IBS_CAMOFF")
	if cam and off_s != "":
		var v: = off_s.split(",")
		if v.size() == 3:
			# the BikeCamera drives itself from _process every frame, so freeze it before nudging
			cam.set_process(false)
			cam.set_physics_process(false)
			var d: = Vector3(float(v[0]), float(v[1]), float(v[2]))
			var rot_s: = OS.get_environment("IBS_CAMROT")
			if rot_s != "":
				var rr: = rot_s.split(",")
				if rr.size() == 2:
					cam.rotation_degrees = Vector3(float(rr[0]), float(rr[1]), 0.0)
			# move the CAMERA, not both: shifting the rig and its child camera moved the view twice
			# and every framed shot landed somewhere else than the coordinates said.
			if cam.get("cam"):
				cam.cam.global_position += d
			else:
				cam.global_position += d
			for i in range(3):
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
	# IBS_CAMAT="x,y,z,nx,ny,nz[,dist]": put the still camera at a world point, looking at it from
	# dist metres along its outward normal. Absolute, so a probe can print a coordinate and the next
	# run frames exactly that spot instead of nudging an offset until something lands in view.
	if cam and OS.get_environment("IBS_CAMAT") != "":
		var v: = OS.get_environment("IBS_CAMAT").split(",")
		if v.size() >= 6:
			cam.set_process(false)
			cam.set_physics_process(false)
			var tgt: = Vector3(float(v[0]), float(v[1]), float(v[2]))
			var nrm: = Vector3(float(v[3]), float(v[4]), float(v[5])).normalized()
			var dist: = float(v[6]) if v.size() > 6 else 3.4
			var c3: Camera3D = cam.get("cam") if cam.get("cam") else cam
			# optional 8th value drops the camera below the target, which is how the brackets under a
			# wall unit get into frame instead of hiding behind a railing at the same height
			var drop: = float(v[7]) if v.size() > 7 else 0.0
			c3.global_position = tgt + nrm * dist - Vector3(0.0, drop, 0.0)
			c3.look_at(tgt, Vector3.UP)
			print("CAMAT tgt=", tgt, " pos=", c3.global_position)
			for i in range(3):
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
	# IBS_PIXELPROBE="x,y;x,y": raycast through those screen pixels with the still camera and print
	# what the ray hits (node name, surface meta, world point). The ID-colour pass cannot name a
	# batched building - every cell is an anonymous @MeshInstance3D@ - so a wall that has no obvious
	# owner gets identified by the physics body standing on it instead of by colour matching.
	if OS.get_environment("IBS_PIXELPROBE") != "":
		var _c3: Camera3D = null
		if cam != null:
			var _cv: Variant = cam.get("cam") if cam.get("cam") else cam
			_c3 = _cv as Camera3D
		if _c3 != null:
			var _vp: Vector2 = get_viewport().get_visible_rect().size
			for _one in OS.get_environment("IBS_PIXELPROBE").split(";"):
				var _xy: = _one.split(",")
				if _xy.size() < 2:
					continue
				var _pt: = Vector2(float(_xy[0]) * _vp.x / 900.0, float(_xy[1]) * _vp.y / 560.0)
				var _o: Vector3 = _c3.project_ray_origin(_pt)
				var _d: Vector3 = _c3.project_ray_normal(_pt)
				var _q: = PhysicsRayQueryParameters3D.create(_o, _o + _d * 500.0)
				var _hit: Dictionary = get_viewport().world_3d.direct_space_state.intersect_ray(_q)
				if _hit.is_empty():
					print("PIXELPROBE ", _one, " no hit")
				else:
					var _col: Object = _hit.get("collider")
					print("PIXELPROBE ", _one, " pos=", _hit.get("position"),
						" collider=", (String(_col.name) if _col != null else "?"),
						" surface=", (String(_col.get_meta("surface", "")) if _col != null and _col.has_meta("surface") else "-"),
						" path=", (_col.get_path() if _col != null else "?"))
	# IBS_ACCAM=1: aim the still camera at the first AC unit the world builder placed, from 3.4 m
	# out on its own wall normal, so the unit fills enough pixels to judge its shape.
	if cam and OS.get_environment("IBS_ACCAM") != "":
		var pts: Array = []
		for n in _walk(get_tree().root):
			var ap = n.get("ac_points")
			if ap != null and ap.size() > 0:
				pts = ap
				break
		if pts.size() > 0:
			cam.set_process(false)
			cam.set_physics_process(false)
			var tgt: Vector3 = pts[0][0]
			var nrm: Vector3 = pts[0][1]
			var c3: Camera3D = cam.get("cam") if cam.get("cam") else cam
			c3.global_position = tgt + nrm * 3.4 + Vector3(0.0, 0.35, 0.0)
			c3.look_at(tgt + Vector3(0.0, -0.15, 0.0), Vector3.UP)
			print("ACCAM target=", tgt, " n=", nrm, " units=", pts.size())
			for i in range(3):
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
	if cam:
		print("ABCAM pos=", cam.global_position, " rot=", cam.global_rotation_degrees, " fov=", cam.get("fov"), " mode=", cam.get("mode"), " vp=", get_viewport().get_visible_rect().size, " win=", DisplayServer.window_get_size(), " quality=", GameState.get_setting("quality") if GameState.has_method("get_setting") else "?", " campos_setting=", GameState.get_setting("camera_mode") if GameState.has_method("get_setting") else "?")
	# --- text legibility probe: project every Devanagari label and the English junction boards
	# into screen space from THIS camera, so the pixel height of the lettering is measured, not guessed.
	if cam and OS.get_environment("IBS_TEXTPROBE") != "":
		var cam3: Camera3D = cam.get("cam") if cam.get("cam") else cam
		var vp: = get_viewport().get_visible_rect().size
		var rows: = []
		for n in _walk(get_tree().root):
			if n is Label3D:
				var l: Label3D = n
				var g: = l.text.strip_edges()
				if g == "":
					continue
				var deva: = false
				for ch in g:
					if ch.unicode_at(0) >= 0x0900 and ch.unicode_at(0) <= 0x097F:
						deva = true
						break
				if not deva and not g.contains("STEEL"):
					continue
				var c: Vector3 = l.global_position
				var up: Vector3 = c + l.global_transform.basis.y.normalized() * (l.font_size * l.pixel_size)
				if cam3.is_position_behind(c):
					continue
				var p0: = cam3.unproject_position(c)
				var p1: = cam3.unproject_position(up)
				var hpx: = absf(p1.y - p0.y)
				var d: = cam3.global_position.distance_to(c)
				rows.append([g.split("\n")[0], snappedf(d, 0.1), snappedf(hpx, 0.1), Vector2i(p0), deva, c])
		rows.sort_custom(func(a, b): return a[1] < b[1])
		print("TEXTPROBE vp=", vp, " cam=", cam3.global_position, " fov=", cam3.fov)
		for r in rows.slice(0, 14):
			print("TEXTPROBE  d=", r[1], "m  linebox=", r[2], "px  at=", r[3], " deva=", r[4], " world=", r[5], " '", r[0], "'")
	if cam and OS.get_environment("IBS_NEARDBG") != "":
		var c3: Camera3D = cam.get("cam") if cam.get("cam") else cam
		var rows2: = []
		for n in _walk(get_tree().root):
			if not (n is GeometryInstance3D):
				continue
			var gi: = n as GeometryInstance3D
			var mm: Mesh = null
			if gi is MeshInstance3D:
				mm = (gi as MeshInstance3D).mesh
			elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh:
				mm = (gi as MultiMeshInstance3D).multimesh.mesh
			if mm == null:
				continue
			var d2: = c3.global_position.distance_to(gi.global_position)
			if gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh:
				var mmx: = (gi as MultiMeshInstance3D).multimesh
				var best: = 1e9
				for ii in range(mmx.instance_count):
					best = minf(best, c3.global_position.distance_to(mmx.get_instance_transform(ii).origin))
				d2 = best
			if d2 > 45.0:
				continue
			var sz: = mm.get_aabb().size
			if sz.x * sz.y * sz.z < 0.5:
				continue
			if String(mm.resource_path).contains("tree") or String(mm.resource_path).contains("palm") or String(mm.resource_path).contains("plant") or String(mm.resource_path).contains("grass") or String(mm.resource_path).contains("rock"):
				continue
			var mat: = gi.material_override
			if mat == null and mm.get_surface_count() > 0:
				mat = mm.surface_get_material(0)
			var ts: = "?"
			if mat is StandardMaterial3D:
				var sm: = mat as StandardMaterial3D
				ts = (("%dx%d" % [sm.albedo_texture.get_width(), sm.albedo_texture.get_height()]) if sm.albedo_texture else "notex") + " col=" + sm.albedo_color.to_html(false)
			if d2 > 70.0:
				continue
			rows2.append([snappedf(d2, 0.1), String(mm.resource_path).get_file(), str(snappedf(sz.x, 0.1)) + "x" + str(snappedf(sz.y, 0.1)) + "x" + str(snappedf(sz.z, 0.1)), ts, str(gi.name)])
		rows2.sort_custom(func(a, b): return a[0] < b[0])
		print("NEARDBG cam=", c3.global_position)
		for r in rows2.slice(0, 30):
			print("NEARDBG d=", r[0], " mesh=", r[1], " size=", r[2], " tex=", r[3], " node=", r[4])
	var img: = get_viewport().get_texture().get_image()
	print("ABSHOT ", tag, " saved=", img.save_png("res://build/ab_%s.png" % tag))
	# What the GPU actually drew for this frame, from the renderer itself: the number that matters
	# on a 3 GB phone, not the whole-world total from the build.
	print("PERF ", tag,
		" primitives=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		" draw_calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		" objects=", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		" video_mem_mb=", int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0))
	get_tree().quit()


func _walk(n: Node) -> Array:
	var out: = [n]
	for c in n.get_children():
		out.append_array(_walk(c))
	return out
