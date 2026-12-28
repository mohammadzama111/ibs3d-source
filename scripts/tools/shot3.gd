extends Node
## Close-up shots of the bike from a few camera modes.

const OUT: = "res://build/"

func _ready() -> void:
	GameState.set_setting("quality", 3)
	var world: Node = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	await _wait(70)
	world.bike.teleport(Vector3(0, 0.6, 60), 0.0)
	await _wait(20)
	var modes: = [0, 6, 5]
	var args: = OS.get_cmdline_user_args()
	if args.size() > 0:
		modes = []
		for a in args:
			modes.append(int(a))
	for m in modes:
		world.cam.set_mode(m)
		await _wait(22)
		await _shot("bike_cam%d" % m)
	get_tree().quit()

func _wait(frames: int) -> void:
	for i in range(frames):
		await get_tree().process_frame

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: = get_viewport().get_texture().get_image()
	print("shot ", name, " -> ", img.save_png(OUT + name + ".png"))
