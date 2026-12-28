extends Node
# Shadow probe: is the directional shadow pipeline working at all in this renderer? One plane, one
# box 2 m above it, one sun. If the plane shows a dark rectangle, shadows work and the world's sun
# config is the problem; if not, it is the renderer or the project settings.

func _ready() -> void:
	var cam: = Camera3D.new()
	cam.position = Vector3(0, 3.2, 7.0)
	cam.look_at(Vector3(0, 0.6, 0))
	cam.fov = 55.0
	add_child(cam)
	var sun: = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3( - 48, - 40, 0)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)
	var env: = WorldEnvironment.new()
	var e: = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.55, 0.7, 0.9)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.4, 0.45, 0.5)
	e.ambient_light_energy = 0.5
	env.environment = e
	add_child(env)
	var plane: = MeshInstance3D.new()
	var pm: = PlaneMesh.new()
	pm.size = Vector2(14, 14)
	plane.mesh = pm
	plane.material_override = StandardMaterial3D.new()
	plane.material_override.albedo_color = Color(0.72, 0.72, 0.7)
	add_child(plane)
	var box: = MeshInstance3D.new()
	var bm: = BoxMesh.new()
	bm.size = Vector3(2.2, 0.5, 1.4)
	box.mesh = bm
	box.position = Vector3(0, 2.0, 0)
	box.material_override = StandardMaterial3D.new()
	box.material_override.albedo_color = Color(0.8, 0.3, 0.2)
	add_child(box)
	print("PROBE shadow_enabled=", sun.shadow_enabled, " renderer=", RenderingServer.get_video_adapter_name())
	for i in range(6):
		await get_tree().process_frame
	var img: = get_viewport().get_texture().get_image()
	img.save_png("res://build/q_probe_shadow.png")
	print("PROBE saved")
	get_tree().quit()
