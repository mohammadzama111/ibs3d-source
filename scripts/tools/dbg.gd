extends Node

func _ready() -> void:
	var world: Node = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	for i in range(30):
		await get_tree().process_frame
	print("QUALITY ", world.quality.get("name"), " shadows=", world.quality.get("shadows"), " traffic=", world.quality.get("traffic"), " peds=", world.quality.get("peds"))
	var tm = world.get("traffic")
	if tm:
		print("TRAFFIC vehicles=", tm.vehicles.size(), " peds=", tm.peds.size(), " circuits=", tm.circuits.size())
		for i in range(mini(5, tm.vehicles.size())):
			var v = tm.vehicles[i]
			print("  v", i, " kind=", v.kind, " pos=", v.global_position, " visible=", v.visible, " kids=", v.get_child_count())
		for i in range(mini(3, tm.peds.size())):
			print("  ped", i, " pos=", tm.peds[i].global_position, " kids=", tm.peds[i].get_child_count())
	print("BIKE ", world.bike.global_position)
	var sun = world.get("sun")
	if sun == null and world.get("builder"):
		sun = world.builder.sun
	if sun:
		print("SUN shadow=", sun.shadow_enabled, " energy=", sun.light_energy, " rot=", sun.rotation_degrees, " dist=", sun.directional_shadow_max_distance)
	else:
		print("SUN null")
	var cam = world.get("cam")
	if cam:
		print("CAM mode=", cam.get("mode"), " pos=", cam.global_position)
	get_tree().quit()
