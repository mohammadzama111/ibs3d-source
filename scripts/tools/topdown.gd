extends Node
## Top-down still for layout checks: godot --path . scenes/topdown.tscn -- <tag> <height> [hour]
## Builds the world with the pinned seed, freezes it and looks straight down, so a building or prop
## standing in a carriageway is visible in one frame.

func _ready() -> void :
	var a: = OS.get_cmdline_user_args()
	var tag: = String(a[0]) if a.size() > 0 else "top"
	var hgt: = float(a[1]) if a.size() > 1 else 260.0
	var hour: = float(a[2]) if a.size() > 2 else 11.0
	Engine.time_scale = 0.0
	GameState.set_setting("quality", 2)
	var world: Node = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	var guard: = 0
	while world.get("bike") == null and guard < 2000:
		guard += 1
		await get_tree().process_frame
	if world.get("hud"):
		world.hud.visible = false
	if world.get("clock"):
		world.clock.hours = hour
	var bike: Node3D = world.get("bike")
	print("TOPDOWN bike=", bike.global_position if bike else "none")
	var cam: = Camera3D.new()
	cam.fov = 55.0
	cam.far = 1200.0
	add_child(cam)
	cam.global_position = Vector3(0.0, hgt, 0.0)
	cam.look_at(Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.0, - 1.0))
	cam.current = true
	for i in range(12):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: = get_viewport().get_texture().get_image()
	print("TOPDOWN saved=", img.save_png("res://build/top_%s.png" % tag), " size=", img.get_size())
	get_tree().quit()
