extends Node
## Close-up of the traffic vehicles: godot --path . scenes/vehicleshot.tscn -- <tag> [kind|all] [hex]
## "all" (default) lines every kind up in one frame; a single kind renders three angles (front
## quarter, side, rear quarter) of just that kind. The optional hex tints a car body, so the light
## grey car the owner saw in the phone recording can be looked at on its own.

const OUT: = "/tmp/"


func _ready() -> void :
	var a: = OS.get_cmdline_user_args()
	var tag: = String(a[0]) if a.size() > 0 else "veh"
	var which: = String(a[1]) if a.size() > 1 else "all"
	var hex: = String(a[2]) if a.size() > 2 else ""
	var path: = PackedVector3Array([Vector3(0, 0, -60), Vector3(0, 0, 60)])
	var cam: = Camera3D.new()
	add_child(cam)
	cam.fov = 34.0
	cam.current = true
	var sun: = DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees = Vector3( - 52.0, - 38.0, 0.0)
	sun.light_energy = 1.2
	var env: = WorldEnvironment.new()
	var e: = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.55, 0.65, 0.78)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.6, 0.65, 0.7)
	e.ambient_light_energy = 0.9
	env.environment = e
	add_child(env)

	if which == "all":
		var kinds: = ["car", "truck", "bus", "auto", "bike"]
		for i in range(kinds.size()):
			var v: = TrafficVehicle.new()
			add_child(v)
			v.setup(kinds[i], path, 60.0, 0.0)
			v.position = Vector3( - 12.0 + float(i) * 6.0, 0.0, 0.0)
			v.rotation.y = deg_to_rad( - 18.0)
			print("VEH ", i, " ", kinds[i], " pos=", v.position, " children=", v.get_child_count())
		cam.position = Vector3(0.0, 5.2, 22.0)
		cam.look_at(Vector3(0.0, 1.1, 0.0), Vector3.UP)
		await _shoot(OUT + "q_%s.png" % tag)
	else:
		var v: = TrafficVehicle.new()
		add_child(v)
		v.setup(which, path, 60.0, 0.0)
		v.rotation.y = 0.0
		if hex != "":
			var mi: MeshInstance3D = v.get_node_or_null("Body")
			if mi and mi.mesh:
				for s in range(mi.mesh.get_surface_count()):
					var m: Material = mi.mesh.surface_get_material(s)
					if m is StandardMaterial3D:
						var c: = (m as StandardMaterial3D).duplicate() as StandardMaterial3D
						c.albedo_color = Color(hex)
						mi.mesh.surface_set_material(s, c)
			# the arch lips carry the same body colour, so tint them too or the shot lies
			for nm in ["ArchLips"]:
				var li: MeshInstance3D = v.get_node_or_null(nm)
				if li and li.mesh:
					for s2 in range(li.mesh.get_surface_count()):
						var m2: Material = li.mesh.surface_get_material(s2)
						if m2 is StandardMaterial3D:
							var c2: = (m2 as StandardMaterial3D).duplicate() as StandardMaterial3D
							c2.albedo_color = Color(hex)
							li.mesh.surface_set_material(s2, c2)
			print("VEH tint ", hex, " body=", mi != null)
		var views: = [["a", Vector3(5.0, 2.6, 7.4)], ["b", Vector3(8.2, 2.2, 0.0)], ["c", Vector3( - 5.6, 2.6, - 6.8)], ["d", Vector3(0.4, 1.55, 8.0)], ["e", Vector3( - 0.4, 1.55, 8.0)]]
		for view in views:
			cam.position = view[1]
			print("VIEW ", view[0], " cam=", cam.position)
			cam.look_at(Vector3(0.0, 0.85, 0.0), Vector3.UP)
			await _shoot(OUT + "q_%s_%s.png" % [tag, view[0]])
	print("VEHICLESHOT done ", tag)
	get_tree().quit()


func _shoot(file: String) -> void :
	for i in range(6):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: = get_viewport().get_texture().get_image()
	print("VEHICLESHOT ", file, " ", img.get_width(), "x", img.get_height(), " err=", img.save_png(file))
