extends Node
## Window guard: every building that got a facade must carry at least one window quad.
## godot --path . --headless scenes/wincheck.tscn
## Prints WINDOWCHECK total=<buildings> zero=<buildings with 0 quads> and exits 1 when zero > 0,
## so a build with bare walls fails instead of shipping quietly.
func _ready() -> void:
	GameState.set_setting("quality", 2)
	var world: Node = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	var guard: = 0
	while world.get("bike") == null and guard < 1200:
		guard += 1
		await get_tree().process_frame
	var b = world.get("builder")
	var total: = 0
	var bad: Array = []
	if b != null and b.get("window_report") != null:
		total = (b.get("window_report") as Array).size()
		bad = b.window_failures()
	print("WINDOWCHECK total=", total, " zero=", bad.size())
	for i in range(mini(8, bad.size())):
		var e: Dictionary = bad[i]
		print("WINDOWCHECK   bare pos=", e["pos"], " size=", e["size"])
	# the buildings the spawn camera actually looks at: nearest to (0, 40)
	var all: Array = b.get("window_report")
	var near: Array = []
	for e in all:
		var p: Vector3 = e["pos"]
		near.append([Vector2(p.x, p.z).distance_to(Vector2(0, 40)), p, int(e["quads"]), e["size"]])
	near.sort_custom(func(a, c): return a[0] < c[0])
	print("WINDOWCHECK bare list:")
	for e in bad:
		print("WINDOWCHECK   bare2 pos=", e["pos"], " size=", e["size"], " quads=", e["quads"])
	print("WINDOWCHECK within 40m of the spawn camera (0, 43.15):")
	for e in all:
		var p2: Vector3 = e["pos"]
		if Vector2(p2.x, p2.z).distance_to(Vector2(0, 43.15)) < 40.0:
			print("WINDOWCHECK   near pos=", p2, " size=", e["size"], " quads=", e["quads"], " faces[+z,-z,+x,-x]=", e["faces"])
	print("WINDOWCHECK nearest to spawn:")
	for i in range(mini(10, near.size())):
		print("WINDOWCHECK   d=", snappedf(near[i][0], 0.1), " pos=", near[i][1], " quads=", near[i][2], " size=", near[i][3])
	# what happened to the window batch itself
	var wm = b.get("_win_mat")
	var found: = 0
	var inst: = 0
	for n in world.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi: = n as MultiMeshInstance3D
		if mmi.material_override == wm:
			found += 1
			inst += mmi.multimesh.instance_count
			print("WINDOWCHECK winbatch node=", mmi.name, " instances=", mmi.multimesh.instance_count, " visible=", mmi.visible)
	var wb = b.get("win_batch")
	print("WINDOWCHECK winbatches=", found, " instances=", inst, " win_batch=", wb, " win_batch_visible=", (wb.visible if wb else "null"))
	get_tree().quit(1 if bad.size() > 0 else 0)
