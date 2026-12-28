extends SceneTree
# read-only diagnostic: how many materials and how much memory 16 traffic vehicles actually cost,
# and how much of that is material objects rather than geometry.
func _mem() -> float:
	return Performance.get_monitor(Performance.MEMORY_STATIC) / 1024.0


func _init() -> void :
	var path: = PackedVector3Array([Vector3(0, 0, 0), Vector3(0, 0, 100), Vector3(0, 0, 200), Vector3(0, 0, 300)])
	# cost of one material object: make 1000 of them and read the static-memory delta
	var keep_mats: Array = []
	var m0: = _mem()
	for i in range(1000):
		var sm: = StandardMaterial3D.new()
		sm.albedo_color = Color(0.5, 0.5, 0.5)
		sm.metallic = 0.35
		sm.roughness = 0.35
		keep_mats.append(sm)
	var per_mat: = (_mem() - m0) / 1000.0
	print("MAT cost_per_material_kb=%.3f" % per_mat)
	keep_mats.clear()

	var kinds: = ["car", "car", "car", "auto", "bike", "truck", "bus"]
	var vs: Array = []
	var b0: = _mem()
	var used: Dictionary = {}
	for i in range(16):
		var k: String = kinds[i % kinds.size()]
		var pal: Array = load("res://scripts/traffic/traffic_vehicle.gd").palette_for(k)
		var free_cols: Array = []
		for pc in pal:
			if not used.get(k, []).has(pc):
				free_cols.append(pc)
		var pick: Color = pal[randi() % pal.size()]
		if not free_cols.is_empty():
			pick = free_cols[randi() % free_cols.size()]
		if not used.has(k):
			used[k] = []
		used[k].append(pick)
		var v = load("res://scripts/traffic/traffic_vehicle.gd").new()
		v.setup(k, path, 0.0, 10.0, pick)
		vs.append(v)
	var total_kb: = _mem() - b0
	var mats: = {}
	var verts: = 0
	var tris: = 0
	var mesh_objs: = 0
	var per_vehicle_verts: Array = []
	for v in vs:
		var vv: = 0
		for ch in v.get_children():
			if ch is MeshInstance3D and ch.mesh:
				mesh_objs += 1
				var mm: Mesh = ch.mesh
				for s in range(mm.get_surface_count()):
					var m: Material = mm.surface_get_material(s)
					if m:
						mats[m.get_instance_id()] = true
					var arr: Array = mm.surface_get_arrays(s)
					var varr = arr[Mesh.ARRAY_VERTEX]
					var iarr = arr[Mesh.ARRAY_INDEX]
					if varr != null:
						vv += varr.size()
						verts += varr.size()
					if iarr != null:
						tris += iarr.size() / 3
		per_vehicle_verts.append(vv)
	print("TRAFFIC16 vehicles=16 materials=%d mesh_objects=%d verts=%d tris=%d mem_kb=%.0f" % [mats.size(), mesh_objs, verts, tris, total_kb])
	print("TRAFFIC16 material_kb_estimate=%.1f geometry_share=%.1f%%" % [mats.size() * per_mat, 100.0 * (1.0 - (mats.size() * per_mat) / maxf(total_kb, 0.001))])
	print("TRAFFIC16 verts_per_vehicle=", per_vehicle_verts)
	print("TRAFFIC16 total_mem_after_1000_mats_gc_kb=%.0f" % _mem())
	quit()
