extends Node
## Batcher summary: godot --path . scenes/dbg17.tscn

func _ready() -> void:
	var world: Node = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	var guard: = 0
	while world.get("bike") == null and guard < 600:
		guard += 1
		await get_tree().process_frame
	var mmis: Array = []
	_find(world, mmis)
	print("TOTAL MMI batches=", mmis.size())
	for m in mmis:
		var mmi: = m as MultiMeshInstance3D
		var mp: = mmi.multimesh.mesh.resource_path if mmi.multimesh.mesh else "inline"
		var ab: = mmi.multimesh.get_aabb()
		print("  %s n=%d aabb_pos=%s size=%s" % [mp.get_file(), mmi.multimesh.instance_count, ab.position, ab.size])
	get_tree().quit()

func _find(n: Node, out: Array) -> void:
	if n is MultiMeshInstance3D:
		out.append(n)
	for ch in n.get_children():
		_find(ch, out)
