extends Node3D
## Minimal shot scene for the ghat rock cut face: builds ONLY the cut face (plus a road strip and
## ground for context), not the whole world. The full world build costs six minutes on this box,
## which made every verification shot of the wall impossible.
## godot --path . scenes/shot_cut.tscn  (env: IBS_TAG, IBS_VIEW=front|graze, IBS_CUTPLAIN=1)

var _wb: RefCounted = null
var _road_pts: PackedVector3Array = PackedVector3Array()

func _ready() -> void :
	var we: = WorldEnvironment.new()
	var env: = Environment.new()
	var sky: = Sky.new()
	var sky_mat: = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.26, 0.44, 0.72)
	sky_mat.sky_horizon_color = Color(0.63, 0.72, 0.80)
	sky_mat.ground_bottom_color = Color(0.22, 0.20, 0.18)
	sky_mat.ground_horizon_color = Color(0.55, 0.56, 0.54)
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.0
	we.environment = env
	add_child(we)
	var sun: = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3( - 52.0, 38.0, 0.0)
	sun.light_energy = 1.15
	# the wall is 168k verts over the whole mountain; with the camera square on the face the shadow
	# pass made a single frame take over a minute, so it can be turned off for a look-only check.
	sun.shadow_enabled = OS.get_environment("IBS_NOSHADOW") != "1"
	sun.shadow_bias = 0.12
	sun.shadow_normal_bias = 1.5
	sun.directional_shadow_max_distance = 120.0
	add_child(sun)

	# WorldBuilder extends RefCounted: give it the root, never add it to the tree.
	_wb = load("res://scripts/world/world_builder.gd").new()
	_wb.root = self

	# the mountain road the wall runs along - the same polyline the wall was built from
	var road: = {}
	for r in WorldLayout.roads():
		if String(r["kind"]) == "mountain":
			road = r
	_road_pts = _wb._sample_polyline(road["points"], 6.0) if not road.is_empty() else PackedVector3Array()

	# ground under everything so the wall is not floating in the sky
	var ground: = MeshInstance3D.new()
	var pm: = PlaneMesh.new()
	pm.size = Vector2(600, 600)
	ground.mesh = pm
	var gm: = StandardMaterial3D.new()
	gm.albedo_color = Color(0.34, 0.31, 0.24)
	gm.roughness = 0.95
	ground.material_override = gm
	ground.position = Vector3(190.0, 17.30, -1124.0)
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)

	if OS.get_environment("IBS_NOROAD") != "1":
		_add_road_strip()

	# the wall itself: the real code path, real shader, real tile v3.6
	# IBS_NOWALL=1 leaves the wall out entirely: the only way to tell whether the wall itself is what
	# makes a square-on frame take over a minute.
	if OS.get_environment("IBS_NOWALL") != "1":
		_wb._ghat_rock_cut()

	# what the wall code actually added: the cut face adds more than one node, and one thin piece of
	# it was visible in the sky, so print each node and its bounds instead of guessing which one it is
	if OS.get_environment("IBS_CUTKIDS") == "1":
		for ch in get_children():
			if ch is MeshInstance3D:
				var mi2: MeshInstance3D = ch
				var bb: = mi2.mesh.get_aabb() if mi2.mesh != null else AABB()
				var nv: int = 0
				if mi2.mesh is ArrayMesh and mi2.mesh.get_surface_count() > 0:
					nv = mi2.mesh.surface_get_array_len(0)
				print("CUTKID ", ch.name, " ", ch.get_class(), " aabb=", bb.position, " size=", bb.size, " verts=", nv)

	# where is the wall, really? count the wall's own vertices within 30 m of the planned eye and
	# print the nearest one. A shot can look like a distant ridge when the near face is missing, and
	# that is a different bug from a bad texture.
	if OS.get_environment("IBS_CUTNEAR") == "1":
		for ch in get_children():
			if ch is MeshInstance3D and ch.mesh is ArrayMesh and ch.mesh.get_surface_count() > 0:
				var arr: Array = ch.mesh.surface_get_arrays(0)
				var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				if vs.size() > 50000:
					var eye: = Vector3(190.0, 19.15, -1120.0)
					var near_d: float = 1e9
					var near_p: = Vector3.ZERO
					var cnt: int = 0
					for i in range(0, vs.size(), 6):
						var d: float = vs[i].distance_to(eye)
						if d < near_d:
							near_d = d
							near_p = vs[i]
						if d < 30.0:
							cnt += 1
					print("CUTNEAR verts=", vs.size(), " within30m=", cnt, " nearest=", near_p, " d=%.2f" % near_d)

	# Does the cut face stand above the terrain anywhere? A wall that pokes out over the hillside is
	# visible against the sky in the real game too, not only in this scene without terrain, so this
	# is a number to measure, not to assume.
	if OS.get_environment("IBS_WALLVS") == "1":
		for ch in get_children():
			if ch is MeshInstance3D and ch.mesh is ArrayMesh and ch.mesh.get_surface_count() > 0:
				var arr2: Array = ch.mesh.surface_get_arrays(0)
				var vs2: PackedVector3Array = arr2[Mesh.ARRAY_VERTEX]
				if vs2.size() < 50000:
					continue
				var worst: float = -1e9
				var worst_p: = Vector3.ZERO
				var worst_terr: float = 0.0
				var maxy: float = -1e9
				var maxy_p: = Vector3.ZERO
				for i in range(0, vs2.size(), 3):
					var v: Vector3 = vs2[i]
					if v.y > maxy:
						maxy = v.y
						maxy_p = v
					var th: float = WorldLayout.mountain_height(v.x, v.z)
					var over: float = v.y - th
					if over > worst:
						worst = over
						worst_p = v
						worst_terr = th
				print("WALLVS max_wall_y=%.2f at %s | terrain_there=%.2f" % [maxy, str(maxy_p), WorldLayout.mountain_height(maxy_p.x, maxy_p.z)])
				print("WALLVS worst_over_terrain=%.2f m at %s | wall_y=%.2f terrain=%.2f" % [worst, str(worst_p), worst_p.y, worst_terr])

	# What is actually inside the imported texture? Printing four pixels settles whether the ctex the
	# shader samples is the tile on disk or a stale import.
	if OS.get_environment("IBS_TEXPIX") == "1":
		var tx: Texture2D = load("res://assets/tex/rock_tile_512.png")
		if tx != null:
			var im: Image = tx.get_image()
			print("TEXPIX size=", im.get_width(), "x", im.get_height(), " mips=", im.has_mipmaps())
			for pt in [Vector2i(5, 5), Vector2i(150, 5), Vector2i(5, 150), Vector2i(300, 300)]:
				print("TEXPIX ", pt, " = ", im.get_pixel(pt.x, pt.y))
		# which material is actually on the wall's surface, and does it hold the tile?
		for ch2 in get_children():
			if ch2 is MeshInstance3D and ch2.mesh is ArrayMesh and ch2.mesh.get_surface_count() > 0:
				var m2: Material = ch2.mesh.surface_get_material(0)
				if m2 == null:
					continue
				var cls: String = m2.get_class()
				var extra: String = ""
				if m2 is ShaderMaterial:
					var sm2: ShaderMaterial = m2
					extra = " has_rock=" + str(sm2.get_shader_parameter("rock") != null) + " code_len=" + str(sm2.shader.code.length() if sm2.shader != null else 0)
				print("MATDBG ", ch2.name, " surface0=", cls, extra)

	var cam: = Camera3D.new()
	cam.fov = 68.0
	add_child(cam)
	var view: = OS.get_environment("IBS_VIEW")
	if view == "":
		view = "front"
	# stand on the road centre and face the wall square on. The wall face sits 5.4 m to one side of
	# the road centreline, so a perpendicular look from the centreline is the only view that shows
	# the whole face at once. The old full-world camera was reused first and it looked along the
	# road instead, which put the wall off frame.
	var probe: = Vector2(190.0, -1120.0)
	var bi: int = 0
	var bd: float = 1e9
	for i in range(_road_pts.size() - 1):
		var dd: = Vector2(_road_pts[i].x, _road_pts[i].z).distance_to(probe)
		if dd < bd:
			bd = dd
			bi = i
	var wi: int = mini(bi, _road_pts.size() - 2)
	var wp0: Vector3 = _road_pts[wi]
	var wp1: Vector3 = _road_pts[wi + 1]
	var wdir: = wp1 - wp0
	wdir.y = 0.0
	if wdir.length() < 0.01:
		wdir = Vector3(0, 0, 1)
	wdir = wdir.normalized()
	var wleft: = Vector3( - wdir.z, 0.0, wdir.x)
	var up_h: float = WorldLayout.mountain_height(wp0.x + wleft.x * 12.0, wp0.z + wleft.z * 12.0)
	var dn_h: float = WorldLayout.mountain_height(wp0.x - wleft.x * 12.0, wp0.z - wleft.z * 12.0)
	var wsgn: float = 1.0 if up_h >= dn_h else - 1.0
	var wbase: Vector3 = wp0 + wleft * (5.4 * wsgn)
	print("SHOTCUT wall seg i=", wi, " road=", wp0, " dir=", wdir, " left=", wleft, " sgn=", wsgn, " base=", wbase)
	# Scale reference: a pole line and a cable span on the road, built here rather than called from
	# the world builder because the world's wires run along the city road, not this one. Same sizes
	# and colours as the shipped poles and wires (0.34 m square, 8 m tall, #7a736a / #14141a) so this
	# shot doubles as the before/after for the wire work.
	_add_poles_and_cables(wi, wleft, wsgn)

	if view == "scale":
		# the rider's eye, aimed a little along the road so the pole line and the wall are both in
		# frame: the scale reference is useless if it sits outside the picture
		cam.global_position = wp0 + Vector3(0.0, 1.70, 0.0)
		cam.look_at(wbase + wdir * 4.0 + Vector3(0.0, 1.30, 0.0))
	elif view == "far":
		# whole mountain: if the dark line in the sky is a far stretch of this same wall, it shows up
		# here as a band running up the hillside instead of a line floating in the sky
		cam.global_position = Vector3(120.0, 150.0, -1000.0)
		cam.look_at(Vector3(200.0, 60.0, -1300.0))
	elif view == "wide":
		# 22 m back and 9 m up: the whole face at once, with enough of the road to judge its scale
		cam.global_position = wbase - wleft * (wsgn * 22.0) + Vector3(0.0, 9.0, 0.0)
		cam.look_at(wbase + Vector3(0.0, 1.6, 0.0))
	elif view == "graze":
		# grazing: sit on the road and look along it, so the wall is seen edge-on. A flat wall is
		# caught at this angle first, which is why the full-world checks used it too.
		cam.global_position = Vector3(193.5, 19.10, -1128.5)
		cam.look_at(Vector3(184.0, 19.6, -1118.0))
	else:
		# square on, eye 1.70 m above the road, 5.4 m from the face - the rider's own view of the wall
		# IBS_CAMDIST moves the eye straight back from the face along its own normal, so the same
		# camera can be tried at 5.4 m and at 20 m. If 20 m renders and 5.4 m does not, the cost is
		# the UV derivative of a near triangle, not the material.
		var cdist: float = 5.4
		var ce: String = OS.get_environment("IBS_CAMDIST")
		if ce != "":
			cdist = float(ce)
		cam.global_position = wbase - wleft * (wsgn * cdist) + Vector3(0.0, 1.70, 0.0)
		cam.look_at(wbase + Vector3(0.0, 1.20, 0.0))
	cam.current = true
	var road_y: float = _road_y_at(cam.global_position)
	print("SHOTCUT view=", view, " cam=", cam.global_position, " road_y=%.3f" % road_y, " cam_above_road=%.2f" % (cam.global_position.y - road_y))

	for i in range(3):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: = get_viewport().get_texture().get_image()
	var tag: = OS.get_environment("IBS_TAG")
	if tag == "":
		tag = "cut"
	print("SHOT ", tag, " saved=", img.save_png("res://build/ab_%s.png" % tag))
	get_tree().quit()

func _add_road_strip() -> void :
	if _road_pts.size() < 2:
		return
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(_road_pts.size() - 1):
		var a: Vector3 = _road_pts[i]
		var b: Vector3 = _road_pts[i + 1]
		var dd: = b - a
		dd.y = 0.0
		if dd.length() < 0.01:
			continue
		dd = dd.normalized()
		var ll: = Vector3( - dd.z, 0, dd.x)
		var la: = a + ll * 4.5 + Vector3(0, 0.06, 0)
		var ra: = a - ll * 4.5 + Vector3(0, 0.06, 0)
		var lb: = b + ll * 4.5 + Vector3(0, 0.06, 0)
		var rb: = b - ll * 4.5 + Vector3(0, 0.06, 0)
		for v in [la, ra, rb, la, rb, lb]:
			st.add_vertex(v)
	st.generate_normals()
	var mi: = MeshInstance3D.new()
	var mat: = StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.12, 0.13)
	mat.roughness = 0.95
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)

func _add_poles_and_cables(i0: int, wleft: Vector3, wsgn: float) -> void :
	if _road_pts.size() < 2:
		return
	var pole_mat: = StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.478, 0.451, 0.416)
	pole_mat.roughness = 0.92
	var wire_mat: = StandardMaterial3D.new()
	wire_mat.albedo_color = Color(0.078, 0.078, 0.102)
	wire_mat.roughness = 0.85
	var step: int = 5
	var tops: Array = []
	for k in range(3):
		var i: int = clampi(i0 + 1 + k * step, 0, _road_pts.size() - 1)
		# wall side, not valley side: on the valley side the pole line sits behind the camera and
		# never enters the frame, which is why the first scale shot had no pole in it
		var pp: Vector3 = _road_pts[i] + wleft * (wsgn * 5.0)
		var pm: = MeshInstance3D.new()
		var bx: = BoxMesh.new()
		bx.size = Vector3(0.34, 8.0, 0.34)
		pm.mesh = bx
		pm.material_override = pole_mat
		pm.position = pp + Vector3(0.0, 4.0, 0.0)
		add_child(pm)
		tops.append(pp + Vector3(0.0, 8.0, 0.0))
		# a cross arm, so the pole reads as a power pole and not a stick
		var arm: = MeshInstance3D.new()
		var ab: = BoxMesh.new()
		ab.size = Vector3(1.6, 0.12, 0.12)
		arm.mesh = ab
		arm.material_override = pole_mat
		arm.position = pp + Vector3(0.0, 7.4, 0.0)
		add_child(arm)
	# two cables per span, sagging: a straight line between poles reads as a rod, not a wire
	# IBS_NOCABLE leaves the poles (they are the scale reference) and drops the cables: a cable
	# shadow falls right across the wall and then the wall cannot be judged at all.
	if OS.get_environment("IBS_NOCABLE") != "":
		return
	for k in range(tops.size() - 1):
		var a: Vector3 = tops[k]
		var b: Vector3 = tops[k + 1]
		for drop in [0.0, 0.45]:
			var prev: Vector3 = a - Vector3(0.0, drop, 0.0)
			var segs: int = 10
			for s in range(1, segs + 1):
				var tt: float = float(s) / float(segs)
				var q: Vector3 = (a - Vector3(0.0, drop, 0.0)).lerp(b - Vector3(0.0, drop, 0.0), tt)
				q.y -= 0.9 * 4.0 * tt * (1.0 - tt)
				var seg: Vector3 = q - prev
				var cm: = MeshInstance3D.new()
				var cb: = BoxMesh.new()
				cb.size = Vector3(0.07, 0.07, seg.length())
				cm.mesh = cb
				cm.material_override = wire_mat
				cm.position = (prev + q) * 0.5
				var up: = Vector3.UP
				var dirn: = seg.normalized()
				if absf(dirn.dot(up)) > 0.99:
					up = Vector3.RIGHT
				cm.look_at_from_position(cm.position, q, up)
				add_child(cm)
				prev = q

func _road_y_at(p: Vector3) -> float:
	var best: float = 1e9
	var y: float = 0.0
	for i in range(_road_pts.size() - 1):
		var a: Vector3 = _road_pts[i]
		var b: Vector3 = _road_pts[i + 1]
		var ab: = Vector2(b.x - a.x, b.z - a.z)
		var ap: = Vector2(p.x - a.x, p.z - a.z)
		var l2: = ab.length_squared()
		if l2 < 0.0001:
			continue
		var t: float = clampf(ap.dot(ab) / l2, 0.0, 1.0)
		var q: = Vector2(a.x, a.z) + ab * t
		var d: = q.distance_to(Vector2(p.x, p.z))
		if d < best:
			best = d
			y = lerpf(a.y, b.y, t)
	return y
