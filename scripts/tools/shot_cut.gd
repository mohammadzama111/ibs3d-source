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
	if view == "far":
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
