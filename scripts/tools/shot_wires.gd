extends Node3D
## Minimal shot scene for the city wires: builds ONLY the poles and wires, not the whole world.
## The full world build had grown to over six minutes on this box, which made every verification
## shot impossible; this scene exists so a picture costs seconds, not minutes.
## godot --path . scenes/shot_wires.tscn  (env: IBS_TAG, IBS_NOWIRES=1 for the without-wires A/B)

func _ready() -> void :
	var we: = WorldEnvironment.new()
	var env: = Environment.new()
	# A real sky, not a flat fill: the flat blue read as a wireframe background and the shot proved
	# geometry but not looks. Same idea as the game's own sky.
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
	sun.shadow_enabled = true
	# Without a bias the big ground plane showed shadow acne as concentric rings across the road.
	sun.shadow_bias = 0.12
	sun.shadow_normal_bias = 1.5
	sun.directional_shadow_max_distance = 120.0
	add_child(sun)

	# WorldBuilder extends RefCounted, not Node: it is a builder that writes into a root node, so it
	# must not be added to the tree - only given the root to build into.
	var wb: RefCounted = load("res://scripts/world/world_builder.gd").new()
	wb.root = self
	if OS.get_environment("IBS_NOWIRES") != "1":
		wb._city_wires()

	# ground: a plain slab under the poles so they are not floating in space
	var ground: = MeshInstance3D.new()
	var pm: = PlaneMesh.new()
	pm.size = Vector2(400, 400)
	ground.mesh = pm
	var gm: = StandardMaterial3D.new()
	gm.albedo_color = Color(0.40, 0.36, 0.30)
	gm.roughness = 0.95
	ground.material_override = gm
	ground.position = Vector3(0, -0.6, 0)
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)

	# Shot-scene only: a road strip and plain boxes for context. These are NOT the game's buildings
	# (the shared building kit belongs to another track); they exist so the wires can be judged over
	# a street instead of over an empty plane.
	var road: = {}
	for r in WorldLayout.roads():
		if String(r["kind"]) == "city":
			road = r
			break
	if not road.is_empty():
		var rp: PackedVector3Array = wb._sample_polyline(road["points"], 6.0)
		var st: = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(rp.size() - 1):
			var a: Vector3 = rp[i]
			var b: Vector3 = rp[i + 1]
			var dd: = (b - a)
			dd.y = 0.0
			if dd.length() < 0.01:
				continue
			dd = dd.normalized()
			var ll: = Vector3( - dd.z, 0, dd.x)
			var up: = Vector3(0, 0.12, 0)
			var la: = a + ll * 4.5 + up
			var ra: = a - ll * 4.5 + up
			var lb: = b + ll * 4.5 + up
			var rb: = b - ll * 4.5 + up
			for v in [la, ra, rb, la, rb, lb]:
				st.add_vertex(v)
		# without generated normals every triangle shaded on its own and the road showed a moire of
		# rings across its whole length
		st.generate_normals()
		var rm: = st.commit()
		var rmi: = MeshInstance3D.new()
		var rmat: = StandardMaterial3D.new()
		rmat.albedo_color = Color(0.12, 0.12, 0.13)
		rmat.roughness = 0.95
		rmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		rmi.mesh = rm
		rmi.material_override = rmat
		add_child(rmi)
		# boxes either side, varied, as a stand-in skyline
		var rng: = RandomNumberGenerator.new()
		rng.seed = 7
		for i in range(0, rp.size() - 3, 2):
			var a: Vector3 = rp[i]
			var b: Vector3 = rp[i + 1]
			var dd: = (b - a)
			dd.y = 0.0
			if dd.length() < 0.01:
				continue
			dd = dd.normalized()
			var ll: = Vector3( - dd.z, 0, dd.x)
			for sgn: float in [-1.0, 1.0]:
				var h: float = rng.randf_range(7.0, 19.0)
				var w: float = rng.randf_range(7.0, 12.0)
				var bp: Vector3 = a + ll * (sgn * (12.0 + rng.randf_range(0.0, 5.0)))
				var bm: = MeshInstance3D.new()
				var bx: = BoxMesh.new()
				bx.size = Vector3(w, h, w)
				bm.mesh = bx
				var bmat: = StandardMaterial3D.new()
				var tint: = rng.randf_range(0.35, 0.62)
				bmat.albedo_color = Color(tint * 1.05, tint * 0.92, tint * 0.82)
				bmat.roughness = 0.9
				bm.material_override = bmat
				bm.position = bp + Vector3(0.0, h * 0.5, 0.0)
				add_child(bm)
	var cam: = Camera3D.new()
	cam.fov = 68.0
	add_child(cam)
	if not road.is_empty():
		var pts: PackedVector3Array = wb._sample_polyline(road["points"], 6.0)
		var i: int = int(float(pts.size()) * 0.35)
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[mini(i + 4, pts.size() - 1)]
		var d: = (p1 - p0)
		d.y = 0.0
		d = d.normalized()
		cam.global_position = p0 + Vector3(0.0, 2.2, 0.0)
		# aim along the road but tipped down a little: the first shot pointed above the horizon and
		# the ground slab never entered the frame, which is why it looked like a wireframe.
		cam.look_at(p0 + d * 26.0 + Vector3(0.0, 0.6, 0.0))
	cam.current = true
	print("SHOTWIRES road=", road.get("kind", "none"), " cam=", cam.global_position)

	for i in range(3):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: = get_viewport().get_texture().get_image()
	var tag: = OS.get_environment("IBS_TAG")
	if tag == "":
		tag = "wires"
	print("SHOT ", tag, " saved=", img.save_png("res://build/ab_%s.png" % tag))
	get_tree().quit()
