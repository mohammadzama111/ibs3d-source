extends Node3D
# Debug harness: renders one traffic vehicle alone on a plain background so its
# shape can be judged without the city behind it.
#   godot --path . scenes/vshot.tscn -- <kind> <tag> <angle_deg> <dist>
# prints VEH / AABB lines, writes build/q_<tag>.png

func _ready() -> void:
	var a: = OS.get_cmdline_user_args()
	var kind: String = a[0] if a.size() > 0 else "car"
	var tag: String = a[1] if a.size() > 1 else "veh"
	var ang: float = float(a[2]) if a.size() > 2 else 35.0
	var dist: float = float(a[3]) if a.size() > 3 else 7.0

	var env: = WorldEnvironment.new()
	var e: = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.42, 0.48, 0.55)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.78, 0.82)
	e.ambient_light_energy = 1.0
	env.environment = e
	add_child(env)

	var sun: = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 40, 0)
	sun.light_energy = 1.1
	add_child(sun)

	var floor_mesh: = PlaneMesh.new()
	floor_mesh.size = Vector2(40, 40)
	var fl: = MeshInstance3D.new()
	fl.mesh = floor_mesh
	var fm: = StandardMaterial3D.new()
	fm.albedo_color = Color(0.30, 0.31, 0.33)
	fl.material_override = fm
	add_child(fl)

	var v: = TrafficVehicle.new()
	add_child(v)
	var path: = PackedVector3Array([Vector3(0, 0, -40), Vector3(0, 0, 40)])
	v.setup(kind, path, 40.0, 0.0)
	v.position = Vector3(0, 0, 0)
	v.rotation = Vector3.ZERO

	var cam: = Camera3D.new()
	cam.fov = 45.0
	add_child(cam)
	var r: = deg_to_rad(ang)
	cam.position = Vector3(sin(r) * dist, dist * 0.38, cos(r) * dist)
	cam.look_at(Vector3(0, 0.75, 0), Vector3.UP)
	cam.current = true

	if OS.get_environment("IBS_NOGLASS") == "1":
		var g: = v.get_node_or_null("Glass")
		if g:
			g.queue_free()
	await get_tree().process_frame
	for c in v.get_children():
		var mi: = c as MeshInstance3D
		if mi and mi.mesh:
			print("VEH ", kind, " part=", mi.name, " aabb=", mi.mesh.get_aabb(), " pos=", mi.position)
	print("VEH ", kind, " parts=", v.get_child_count())
	for i in range(6):
		await RenderingServer.frame_post_draw
	var img: = get_viewport().get_texture().get_image()
	img.save_png("build/q_%s.png" % tag)
	print("shot ", tag, " -> 0")
	get_tree().quit()
