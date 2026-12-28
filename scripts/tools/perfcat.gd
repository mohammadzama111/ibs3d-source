extends Node
# read-only diagnostic: triangles and draw-call estimates grouped by world category
func _tris(m: Mesh) -> int:
	var n: = 0
	for s in range(m.get_surface_count()):
		var arr: Array = m.surface_get_arrays(s)
		var idx = arr[Mesh.ARRAY_INDEX]
		var vtx = arr[Mesh.ARRAY_VERTEX]
		if idx != null:
			n += idx.size() / 3
		elif vtx != null:
			n += vtx.size() / 3
	return n


func _cat(path: String, rp: String, alb: String, mn: String) -> String:
	var p: = path.to_lower()
	var r: = rp.to_lower()
	var m: = mn.to_lower()
	if p.begins_with("playerbike") or p.contains("/rider"):
		return "player"
	if p.begins_with("traffic") or p.contains("/traffic"):
		return "traffic"
	if r.contains("grass") or r.contains("plant_bush") or r.contains("tree_") or m == "grass" or m == "leafsgreen" or m == "woodbark" or p.contains("treeline") or p.contains("palm"):
		return "vegetation"
	if r.contains("building") or p.contains("shopfront") or p.contains("buildingdetail") or p.contains("cityblock") or p.contains("facade"):
		return "buildings"
	if p.contains("lamp") or p.contains("propbatch") or p.contains("sign") or p.contains("pump") or p.contains("signal"):
		return "props/lights/signs"
	if p.contains("road") or p.contains("pavement") or p.contains("kerb") or p.contains("footpath") or p.contains("ground") or p.contains("junction") or p.contains("crossing"):
		return "road/ground"
	if p.contains("cloud") or p.contains("sky"):
		return "sky"
	if p.contains("hud") or p.contains("minimap") or p.contains("button") or p.contains("speedo"):
		return "hud"
	if p.contains("coin") or p.contains("boundary"):
		return "coins/boundary"
	return "other"


func _ready() -> void:
	GameState.set_setting("quality", 1)
	var world: Node = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	var guard: = 0
	while world.get("bike") == null and guard < 900:
		guard += 1
		await get_tree().process_frame
	for i in range(5):
		await get_tree().process_frame
	var cats: Dictionary = {}
	var total: = 0
	var rows: Array = []
	_walk(world, world, rows)
	for r in rows:
		var k: String = r["cat"]
		if not cats.has(k):
			cats[k] = {"tris": 0, "dc": 0, "objs": 0, "items": []}
		cats[k]["tris"] += int(r["tris"])
		cats[k]["dc"] += int(r["dc"])
		cats[k]["objs"] += int(r["objs"])
		cats[k]["items"].append(r)
		total += int(r["tris"])
	var keys: Array = cats.keys()
	keys.sort_custom(func(a, b): return int(cats[a]["tris"]) > int(cats[b]["tris"]))
	print("CAT total_tris=%d" % total)
	for k in keys:
		var c: Dictionary = cats[k]
		var items: Array = c["items"]
		items.sort_custom(func(a, b): return int(a["tris"]) > int(b["tris"]))
		var top: = ""
		var lim: = 3
		if k == "props/lights/signs":
			lim = 25
		for i in range(min(lim, items.size())):
			top += "\n    PROP %s tris=%d objs=%d dc=%d" % [items[i]["label"], int(items[i]["tris"]), int(items[i]["objs"]), int(items[i]["dc"])] if k == "props/lights/signs" else " | %s %d tris (%d objs)" % [items[i]["label"], int(items[i]["tris"]), int(items[i]["objs"])]
		print("CAT %-18s tris=%8d %5.1f%% dc=%4d objs=%6d groups=%3d%s" % [k, int(c["tris"]), 100.0 * float(c["tris"]) / float(total), int(c["dc"]), int(c["objs"]), items.size(), top])
	get_tree().quit()


func _walk(root: Node, n: Node, rows: Array) -> void:
	var tri: = 0
	var dc: = 0
	var objs: = 0
	var mm2: Mesh = null
	if n is MultiMeshInstance3D and n.multimesh and n.multimesh.mesh:
		mm2 = n.multimesh.mesh
		tri = _tris(mm2) * n.multimesh.instance_count
		dc = mm2.get_surface_count()
		objs = n.multimesh.instance_count
	elif n is MeshInstance3D and n.mesh:
		mm2 = n.mesh
		tri = _tris(mm2)
		dc = mm2.get_surface_count()
		objs = 1
	if tri > 0:
		var path: = String(root.get_path_to(n))
		var rp: = mm2.resource_path
		var alb: = ""
		var mn: = ""
		if mm2.get_surface_count() > 0:
			var mt: Material = mm2.surface_get_material(0)
			if mt is StandardMaterial3D:
				alb = (mt as StandardMaterial3D).albedo_color.to_html(false)
			if mt:
				mn = mt.resource_name
		var label: = path.get_file() if not path.begins_with("PlayerBike") else path
		if rp != "":
			label += "(" + rp.get_file() + ")"
		rows.append({"label": label, "tris": tri, "dc": dc, "objs": objs, "cat": _cat(path, rp, alb, mn)})
	for c in n.get_children():
		_walk(root, c, rows)
