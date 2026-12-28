extends Node
## Renders camera mode 2 and 3 from the same spot for comparison.
const OUT: = "res://build/"

func _ready() -> void:
	GameState.set_setting("quality", 1)
	print("DBG13 load")
	var world: Node = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	var guard: = 0
	while world.get("bike") == null and guard < 600:
		guard += 1
		await get_tree().process_frame
	print("DBG13 bike ready after ", guard)
	world.bike.teleport(Vector3(0.0, 0.6, 520.0), 0.0)
	for i in range(8):
		await get_tree().process_frame
	for m in [2, 3]:
		world.cam.set_mode(m)
		for i in range(10):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img: = get_viewport().get_texture().get_image()
		print("shot mode", m, " -> ", img.save_png(OUT + "q_helm%d.png" % m))
	get_tree().quit()
