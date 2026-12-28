extends Node
# read-only diagnostic: dump positions at a given frame so two runs can be diffed
func _dump(w: Node) -> void:
	var lines: Array = []
	var stack: Array = [w]
	while stack.size() > 0:
		var nd: Node = stack.pop_back()
		if String(nd.name) in ["Traffic", "Peds", "PlayerBike"]:
			continue
		if nd is Control or nd is CanvasLayer:
			continue
		if nd is MultiMeshInstance3D and nd.multimesh:
			var mm: MultiMesh = nd.multimesh
			lines.append("MM %s n=%d p0=%.2f,%.2f,%.2f" % [nd.name, mm.instance_count, 
				mm.get_instance_transform(0).origin.x, mm.get_instance_transform(0).origin.y, mm.get_instance_transform(0).origin.z])
		elif nd is MeshInstance3D:
			var p: Vector3 = nd.global_position
			var par: = nd.get_parent()
			lines.append("MI %s %.2f,%.2f,%.2f parent=%s" % [nd.name, p.x, p.y, p.z, par.name if par else "-"])
		for c in nd.get_children():
			stack.append(c)
	lines.sort()
	for l in lines:
		print("D ", l)


func _ready() -> void:
	var w: Node = load("res://scenes/world.tscn").instantiate()
	add_child(w)
	for f in range(1, 13):
		await get_tree().process_frame
		if f == 4:
			_dump(w)
			break
	get_tree().quit()
