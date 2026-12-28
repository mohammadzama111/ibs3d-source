extends Node
## Night lighting debug: what the headlight and street lamps are actually doing, plus two renders.

func _ready() -> void:
	GameState.set_setting("quality", 1)
	var world: Node = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	var guard: = 0
	while world.get("bike") == null and guard < 900:
		guard += 1
		await get_tree().process_frame
	world.clock.hours = 20.5
	for i in range(60):
		await get_tree().process_frame
	if world.get("hud"):
		world.hud.visible = false
	var bike: Node3D = world.bike
	print("BIKE lights_manual=", bike.get("lights_manual"), " lights_on=", bike.get("lights_on"))
	var model: Node = bike.get("model")
	if model:
		var sp: SpotLight3D = model.get("headlight_spot")
		if sp:
			print("SPOT energy=", sp.light_energy, " vis=", sp.visible, " range=", sp.spot_range,
				" angle=", sp.spot_angle, " pos=", sp.global_position, " fwd=", - sp.global_transform.basis.z)
		else:
			print("SPOT null")
	print("LAMPS visible=", world._street_lights.size())
	for l in world._street_lights:
		print("  LAMP pos=", l.global_position, " e=", l.light_energy, " vis=", l.visible, " range=", l.omni_range)
	print("MAXLIGHTS ", ProjectSettings.get_setting("rendering/limits/opengl/max_lights_per_object", "unset"))
	for pool in world.builder.lamp_pools:
		print("  POOL ", pool.name, " vis=", pool.visible, " aabb=", (pool as MeshInstance3D).get_aabb())
	# is the headlight being crowded out of the road mesh by the street lamps?
	for l in world._street_lights:
		l.light_energy = 0.0
	for i in range(10):
		await get_tree().process_frame
	var cam: = Camera3D.new()
	cam.fov = 60.0
	cam.near = 0.1
	cam.far = 800.0
	add_child(cam)
	cam.global_position = Vector3(0.0, 1.0, 33.0)
	cam.look_at(Vector3(0, 0.4, 44), Vector3.UP)
	cam.make_current()
	for i in range(6):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: = get_viewport().get_texture().get_image()
	print("shot n3nofront -> ", img.save_png("res://build/q_n3nofront.png"))
	get_tree().quit()
