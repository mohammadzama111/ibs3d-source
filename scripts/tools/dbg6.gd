extends Node

func _ready() -> void :
	var world: Node = load("res://scenes/world.tscn").instantiate()
	add_child(world)
	for i in range(80):
		await get_tree().process_frame
	print("height(-20,-1470)=", WorldLayout.mountain_height( - 20.0, - 1470.0))
	print("height(0,-980)=", WorldLayout.mountain_height(0.0, - 980.0))
	var mt: = world.find_child("MountainTerrain", true, false)
	if mt:
		print("MountainTerrain aabb=", mt.get_aabb(), " surfaces=", mt.mesh.get_surface_count())
		var m = mt.mesh.surface_get_material(0)
		print("mat=", m, " vcol=", m.vertex_color_use_as_albedo if m is StandardMaterial3D else "n/a", 
			" albedo=", m.albedo_color if m is StandardMaterial3D else "")
		var arr = mt.mesh.surface_get_arrays(0)
		print("has colors=", arr[Mesh.ARRAY_COLOR] != null, " verts=", arr[Mesh.ARRAY_VERTEX].size())
		if arr[Mesh.ARRAY_COLOR] != null:
			print("color sample=", arr[Mesh.ARRAY_COLOR][0], " ", arr[Mesh.ARRAY_COLOR][500])
		var nrm = arr[Mesh.ARRAY_NORMAL]
		print("normals=", nrm != null)
		if nrm != null:
			var up: = 0
			var down: = 0
			for k in range(0, nrm.size(), 97):
				if nrm[k].y > 0.0:
					up += 1
				else:
					down += 1
			print("normal y>0: ", up, " y<0: ", down, " sample=", nrm[0], " ", nrm[900])
	# what sits above the road midpoint
	var q: = PhysicsRayQueryParameters3D.create(Vector3( - 20, 400, - 1470), Vector3( - 20, 0, - 1470))
	var hit: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(q)
	print("ray hit=", hit.get("position"), " collider=", hit.get("collider"))
	get_tree().quit()
