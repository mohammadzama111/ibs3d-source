extends Node
## Counts batched instances and window quads so the cost of the night windows is known.
func _ready() -> void:
	GameState.set_setting("quality", 1)
	var world: Node = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	var guard: = 0
	while world.get("bike") == null and guard < 600:
		guard += 1
		await get_tree().process_frame
	var b = world.get("builder")
	print("DBG11 batched_instances=", b._batcher.count())
	var wins: = 0
	for c in world.get_children():
		pass
	print("DBG11 windows_added=", b.get("_win_count") if b.get("_win_count") != null else "n/a")
	get_tree().quit()
