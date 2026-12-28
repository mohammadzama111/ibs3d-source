extends Node
# read-only diagnostic: which part of the world changes count between two builds
func _counts(w: Node) -> Dictionary:
	var d: Dictionary = {}
	var stack: Array = [w]
	while stack.size() > 0:
		var nd: Node = stack.pop_back()
		if String(nd.name) in ["Traffic", "Peds", "PlayerBike"]:
			continue
		var k: = String(nd.name)
		if nd is MultiMeshInstance3D:
			k = "MM:" + k.substr(0, 9)
		elif nd is MeshInstance3D:
			k = "MI:" + k.substr(0, 9)
		d[k] = int(d.get(k, 0)) + 1
		for c in nd.get_children():
			stack.append(c)
	return d


func _ready() -> void:
	var a: Dictionary = {}
	for i in range(2):
		var w: Node = load("res://scenes/world.tscn").instantiate()
		add_child(w)
		var guard: = 0
		while w.get("bike") == null and guard < 900:
			guard += 1
			await get_tree().process_frame
		await get_tree().process_frame
		if i == 0:
			a = _counts(w)
		else:
			var b: = _counts(w)
			var keys: Dictionary = {}
			for k in a.keys():
				keys[k] = true
			for k in b.keys():
				keys[k] = true
			var diffs: = 0
			for k in keys.keys():
				var x: = int(a.get(k, 0))
				var y: = int(b.get(k, 0))
				if x != y:
					diffs += 1
					print("DIFF ", k, " first=", x, " second=", y)
			print("WORLDCOUNT diffs=", diffs)
		remove_child(w)
		w.free()
		await get_tree().process_frame
	get_tree().quit()
