extends Node

func _ready() -> void :
	var world: Node = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	for i in range(80):
		await get_tree().process_frame
	var ghat: = PackedVector3Array()
	for r in WorldLayout.roads():
		if String(r["kind"]) == "mountain":
			ghat = r["points"]
	var mid: Vector3 = ghat[ghat.size() / 2]
	print("ghat mid=", mid, " height=", WorldLayout.mountain_height(mid.x, mid.z))
	world.bike.teleport(mid + Vector3(0, 0.6, 0), 2.4)
	for i in range(30):
		await get_tree().process_frame
	print("bike pos=", world.bike.global_position)
	print("cam pos=", world.cam.global_position)
	var q: = PhysicsRayQueryParameters3D.create(world.bike.global_position + Vector3(0, 50, 0), world.bike.global_position - Vector3(0, 80, 0))
	var hit: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(q)
	print("ground under bike=", hit.get("position"), " ", hit.get("collider"))
	var rc: = world.find_child("GhatRockCut", true, false)
	print("rockcut=", rc != null, " aabb=", rc.get_aabb() if rc else "n/a")
	get_tree().quit()
