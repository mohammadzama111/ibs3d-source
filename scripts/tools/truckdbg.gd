extends Node

func _ready() -> void:
	var env: = WorldEnvironment.new()
	var e: = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.55, 0.68, 0.85)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.7, 0.75, 0.8)
	e.ambient_light_energy = 0.6
	env.environment = e
	add_child(env)
	var sun: = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 40, 0)
	add_child(sun)
	var ground: = MeshInstance3D.new()
	var pm: = PlaneMesh.new()
	pm.size = Vector2(60, 60)
	ground.mesh = pm
	var gm: = StandardMaterial3D.new()
	gm.albedo_color = Color(0.3, 0.31, 0.33)
	ground.material_override = gm
	add_child(ground)
	var v: = TrafficVehicle.new()
	v.setup("truck", PackedVector3Array([Vector3(0, 0, -20), Vector3(0, 0, 20)]), 0.0, 0.0)
	add_child(v)
	v.position = Vector3.ZERO
	v.rotation.y = 0.0
	var shots: = [
		["truckside", Vector3(11, 3.2, 1.0), Vector3(0, 1.6, 0)], 
		["truckrear", Vector3(0.5, 3.0, 12), Vector3(0, 1.4, 0)], 
		["truckfront", Vector3(0.5, 2.4, -12), Vector3(0, 1.4, 0)], 
	]
	for s in shots:
		var cam: = Camera3D.new()
		cam.fov = 55.0
		cam.far = 300.0
		add_child(cam)
		cam.global_position = s[1]
		cam.look_at(s[2], Vector3.UP)
		cam.make_current()
		for i in range(8):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img: = get_viewport().get_texture().get_image()
		print("shot ", s[0], " -> ", img.save_png("res://build/q_%s.png" % s[0]))
	get_tree().quit()
