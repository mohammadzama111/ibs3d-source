extends SceneTree
# read-only diagnostic: a vehicle must keep its paint and its mesh count across recycles, and must
# rebuild cleanly (no leftover meshes) when its kind changes.
func _meshes(v: Node) -> int:
	var n: = 0
	for ch in v.get_children():
		if ch is MeshInstance3D:
			n += 1
	return n


func _init() -> void :
	var path: = PackedVector3Array([Vector3(0, 0, 0), Vector3(0, 0, 100), Vector3(0, 0, 200), Vector3(0, 0, 300)])
	var v = load("res://scripts/traffic/traffic_vehicle.gd").new()
	for kind in ["car", "truck", "bus", "auto", "bike"]:
		v.setup(kind, path, 0.0, 10.0)
		var first: Color = v.paint
		var seen: = {}
		var m0: = _meshes(v)
		for i in range(20):
			v.setup(kind, path, float(i), 10.0)
			seen[first] = int(seen.get(first, 0)) + 1
		print(kind.to_upper(), " paint=", first.to_html(false), " distinct_over_20=", seen.size(), 
			" meshes_start=", m0, " meshes_after_20=", _meshes(v))
	# kind change must rebuild and must not leave the old meshes behind
	var car_paint: Color = v.paint
	v.setup("truck", path, 0.0, 7.0)
	print("KIND_CHANGE car->truck meshes=", _meshes(v), " paint=", v.paint.to_html(false), 
		" paint_changed=", v.paint != car_paint)
	v.setup("car", path, 0.0, 10.0)
	print("KIND_CHANGE truck->car meshes=", _meshes(v), " paint=", v.paint.to_html(false))
	# no paint handed in: the vehicle picks one itself and keeps it
	var w = load("res://scripts/traffic/traffic_vehicle.gd").new()
	w.setup("car", path, 0.0, 10.0)
	var p1: Color = w.paint
	w.setup("car", path, 5.0, 10.0)
	print("SELF_PAINT first=", p1.to_html(false), " after_recycle=", w.paint.to_html(false), 
		" same=", p1 == w.paint)
	quit()
