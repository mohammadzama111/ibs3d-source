extends Node
# read-only diagnostic: at which build step do the POSITIONS start to differ between runs?
# Order-independent: every instance contributes a value that is summed and xored, so the same set of
# instances in a different order still gives the same number.
func _hash(w: Node) -> String:
	var sum: = 0
	var xr: = 0
	var n: = 0
	var stack: Array = [w]
	while stack.size() > 0:
		var nd: Node = stack.pop_back()
		if String(nd.name) in ["Traffic", "Peds", "PlayerBike"]:
			continue
		if nd is Control or nd is CanvasLayer:
			continue
		if nd is MultiMeshInstance3D and nd.multimesh:
			var mm: MultiMesh = nd.multimesh
			for i in range(mini(mm.instance_count, 300)):
				var p: = mm.get_instance_transform(i).origin
				var h: = (int(p.x * 10.0) * 73856093) ^ (int(p.y * 10.0) * 19349663) ^ (int(p.z * 10.0) * 83492791)
				sum = (sum + h) & 0x3fffffff
				xr = xr ^ h
				n += 1
		elif nd is MeshInstance3D:
			var p2: Vector3 = nd.global_position
			var h2: = (int(p2.x * 10.0) * 73856093) ^ (int(p2.y * 10.0) * 19349663) ^ (int(p2.z * 10.0) * 83492791)
			sum = (sum + h2) & 0x3fffffff
			xr = xr ^ h2
			n += 1
		for c in nd.get_children():
			stack.append(c)
	return "n=%d sum=%d xor=%d" % [n, sum, xr]


func _ready() -> void:
	var w: Node = load("res://scenes/world.tscn").instantiate()
	add_child(w)
	for f in range(1, 13):
		await get_tree().process_frame
		print("PH f=", f, " ", _hash(w))
		if w.get("bike") != null and f > 11:
			break
	get_tree().quit()
