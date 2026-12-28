extends Node
## Prints material info for every kenney nature asset.

func _ready() -> void:
	var dir: = DirAccess.open("res://assets/kenney/nature")
	for f in dir.get_files():
		if not f.ends_with(".glb"):
			continue
		var s: PackedScene = load("res://assets/kenney/nature/" + f)
		var inst: = s.instantiate()
		var stack: Array = [inst]
		print("== ", f)
		while stack.size() > 0:
			var n: Node = stack.pop_back()
			for c in n.get_children():
				stack.append(c)
			if n is MeshInstance3D:
				var mi: = n as MeshInstance3D
				if mi.mesh == null:
					continue
				print("   node=%s aabb=%s" % [mi.name, mi.mesh.get_aabb()])
				for si in range(mi.mesh.get_surface_count()):
					var m = mi.mesh.surface_get_material(si)
					if m is StandardMaterial3D:
						var sm: = m as StandardMaterial3D
						print("     mat alb=%s vtx=%s tex=%s rough=%.2f shade=%d" % [
							str(sm.albedo_color), str(sm.vertex_color_use_as_albedo),
							str(sm.albedo_texture.resource_path if sm.albedo_texture else "none"),
							sm.roughness, sm.shading_mode])
					else:
						print("     mat ", m)
		inst.free()
	get_tree().quit()
