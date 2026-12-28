extends Node3D

func _ready() -> void:
	var bike = BikeModel.create(BikeDB.get_bike("gully_100"), Color("#1f6feb"), "alloy")
	add_child(bike)
	for mi in bike.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		if m.mesh == null:
			continue
		for i in range(m.mesh.get_surface_count()):
			var mat = m.mesh.surface_get_material(i)
			var nm = String(mat.resource_name) if mat else ""
			if nm.begins_with("Paint"):
				var act = m.get_active_material(i)
				var ac: Color = (act as StandardMaterial3D).albedo_color if act is StandardMaterial3D else Color.BLACK
				print("PAINT surf ", m.name, " #", i, " ", nm, " active_albedo=", ac)
			if nm == "Tail_Light":
				var g: = StandardMaterial3D.new()
				g.albedo_color = Color(0.1, 1.0, 0.1)
				m.set_surface_override_material(i, g)
				print("painted Tail_Light green on ", m.name, " surf ", i)
			elif nm == "Skin":
				var p: = StandardMaterial3D.new()
				p.albedo_color = Color(1.0, 0.1, 1.0)
				m.set_surface_override_material(i, p)
				print("painted Skin magenta on ", m.name, " surf ", i)
	var sun: = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 40, 0)
	sun.light_energy = 1.1
	add_child(sun)
	var we: = WorldEnvironment.new()
	var env: = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#6a7a8a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#8899aa")
	env.ambient_light_energy = 0.6
	we.environment = env
	add_child(we)
	var cam: = Camera3D.new()
	cam.position = Vector3(3.2, 1.35, 0.15)
	add_child(cam)
	cam.look_at(Vector3(0.0, 0.72, 0.0))
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: = get_viewport().get_texture().get_image()
	print("shot ", img.save_png("res://build/bike_iso_marked.png"))
	get_tree().quit()
