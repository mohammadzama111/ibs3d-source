extends Node
## Checks the helmet visor overlay's size and visibility in mode 3.
func _ready() -> void:
	GameState.set_setting("quality", 1)
	var world: Node = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	var guard: = 0
	while world.get("bike") == null and guard < 600:
		guard += 1
		await get_tree().process_frame
	world.cam.set_mode(3)
	for i in range(10):
		await get_tree().process_frame
	var cam_node: Node = world.cam
	var vis: CanvasLayer = cam_node.get("_visor")
	var rect: TextureRect = cam_node.get("_visor_rect")
	print("DBG14 visor=", vis, " visible=", (vis.visible if vis else "n/a"))
	print("DBG14 rect_size=", (rect.size if rect else "n/a"), " vp=", get_viewport().get_visible_rect().size)
	get_tree().quit()
