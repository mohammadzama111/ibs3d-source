extends Node
## Checks the street-light pool in the village at night.
func _ready() -> void:
	GameState.set_setting("quality", 1)
	var world: Node = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	var guard: = 0
	while world.get("bike") == null and guard < 600:
		guard += 1
		await get_tree().process_frame
	world.clock.hours = 21.0
	world.bike.teleport(Vector3(-780.0, 0.7, 205.0), 0.0)
	for i in range(60):
		await get_tree().process_frame
	var on: = 0
	var pos: = []
	for c in world.get_children():
		if c is OmniLight3D:
			var l: = c as OmniLight3D
			if l.visible and l.light_energy > 0.01:
				on += 1
				pos.append([round(l.global_position.x), round(l.global_position.y), round(l.global_position.z)])
	print("DBG12 lights_on=", on, " sample=", pos.slice(0, 4))
	get_tree().quit()
