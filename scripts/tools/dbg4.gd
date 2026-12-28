extends Node3D

func _ready() -> void:
	var ps = load("res://assets/bikes/gully_100.glb")
	var inst = ps.instantiate()
	add_child(inst)
	for c in inst.get_children():
		if c is MeshInstance3D:
			var mi: = c as MeshInstance3D
			print("MESH ", mi.name, " surfaces=", mi.mesh.get_surface_count(), " aabb=", mi.get_aabb())
			for i in range(mi.mesh.get_surface_count()):
				var m = mi.mesh.surface_get_material(i)
				print("   surf", i, " mat=", (m.resource_name if m else "<null>"), " aabb=", mi.mesh.surface_get_array_len(i))
		else:
			print("NODE ", c.name, " ", c.get_class())
			for cc in c.get_children():
				if cc is MeshInstance3D:
					var mi2: = cc as MeshInstance3D
					print("  MESH ", mi2.name, " surfaces=", mi2.mesh.get_surface_count())
					for i in range(mi2.mesh.get_surface_count()):
						var m2 = mi2.mesh.surface_get_material(i)
						print("     surf", i, " mat=", (m2.resource_name if m2 else "<null>"), " verts=", mi2.mesh.surface_get_array_len(i))
	get_tree().quit()
