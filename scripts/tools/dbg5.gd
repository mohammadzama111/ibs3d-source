extends Node
## Prints every 3D node within R metres of a point, to identify a stray prop.
## godot --headless --path . scenes/dbg5.tscn -- <x> <z> <radius>

func _ready() -> void:
	var args: = OS.get_cmdline_user_args()
	var cx: = float(args[0]) if args.size() > 0 else -700.0
	var cz: = float(args[1]) if args.size() > 1 else 300.0
	var r: = float(args[2]) if args.size() > 2 else 40.0
	var world: Node = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	var guard: = 0
	while world.get("bike") == null and guard < 400:
		guard += 1
		await get_tree().process_frame
	await get_tree().process_frame
	print("GUARD ", guard)
	var centre: = Vector3(cx, 0, cz)
	var found: = 0
	var stack: Array = [world]
	while stack.size() > 0:
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is Node3D and not (n is Camera3D):
			var p: Vector3 = (n as Node3D).global_position
			if Vector2(p.x - centre.x, p.z - centre.z).length() < r and absf(p.y) < 12.0:
				if n is MeshInstance3D:
					var m: = (n as MeshInstance3D).mesh
					print("OBJ ", n.get_path(), " pos=", p, " mesh=", (m.resource_path if m else "?"), " aabb=", (m.get_aabb().size if m else Vector3.ZERO))
					found += 1
					if found > 60:
						break
	print("COUNT ", found)
	get_tree().quit()
