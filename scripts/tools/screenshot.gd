extends Node



const OUT: = "res://build/"


func _ready() -> void :
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var world: Node = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	await _wait(70)
	await _shot("shot_01_city")

	if world.get("clock"):
		world.clock.hours = 21.0
		world.clock._apply()
		await _wait(20)
		await _shot("shot_02_night")
		world.clock.hours = 10.0
		world.clock._apply()

	if world.get("weather"):
		world.weather.force_state("rain")
		await _wait(25)
		await _shot("shot_03_rain")
		world.weather.force_state("clear")

	if world.get("cam"):
		for m in [1, 2, 5]:
			world.cam.set_mode(m)
			await _wait(18)
			await _shot("shot_04_camera_%d" % m)
		world.cam.set_mode(0)

	if world.get("bike"):
		world.bike.teleport(Vector3(-700, 0.6, 300), 1.2)
		await _wait(20)
		await _shot("shot_05_village")


		var ghat: = PackedVector3Array()
		for r in WorldLayout.roads():
			if String(r["kind"]) == "mountain":
				ghat = r["points"]
		var best: = Vector3(200, 0, -1900)
		var best_d: = 1e+20
		var best_i: = 0
		for i in range(ghat.size()):
			var d: = ghat[i].distance_to(Vector3(200, ghat[i].y, -1900))
			if d < best_d:
				best_d = d
				best = ghat[i]
				best_i = i
		var ahead: Vector3 = ghat[mini(best_i + 1, ghat.size() - 1)]
		var yaw: = atan2(ahead.x - best.x, ahead.z - best.z) + PI
		world.bike.teleport(best + Vector3(0, 0.5, 0), yaw)
		await _wait(25)
		await _shot("shot_06_ghat")
		world.bike.teleport(Vector3(800, 0.6, 240), 0.5)
		await _wait(20)
		await _shot("shot_07_industrial")
		world.bike.teleport(Vector3(0, 0.6, 40), 0.0)
		await _wait(20)

	var garage: Node = load("res://scenes/garage.tscn").instantiate()
	get_tree().root.add_child(garage)
	world.queue_free()
	await _wait(35)
	await _shot("shot_08_garage")
	garage.queue_free()

	var menu: Node = load("res://scenes/main_menu.tscn").instantiate()
	get_tree().root.add_child(menu)
	await _wait(35)
	await _shot("shot_09_menu")
	menu.queue_free()
	await _wait(6)
	get_tree().quit()


func _wait(frames: int) -> void :
	for i in range(frames):
		await get_tree().process_frame


func _shot(name: String) -> void :
	await RenderingServer.frame_post_draw
	var img: = get_viewport().get_texture().get_image()
	var path: = OUT + name + ".png"
	var err: = img.save_png(path)
	print("shot ", name, " -> ", err, " ", img.get_width(), "x", img.get_height())
