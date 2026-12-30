class_name InstanceBatcher
extends RefCounted




var _groups: Dictionary = {}
# groups that should be split into distance-culled cells even though they are not vegetation
var _cull: Dictionary = {}
# stable per-run numbering for textures that carry no resource path: an object id can be reused
# after the object is freed, so two different textures could collide and merge two props that only
# look alike by accident - which is exactly what made the batch count differ between runs.
var _tex_index: Dictionary = {}
## The Kenney nature kit ships pastel material colours: every leaf surface is a turquoise
## (0.45, 0.93, 0.87) and every rock and trunk is a salmon (0.95, 0.74, 0.62). Matching on the
## colour itself survives the kit being reloaded or re-instanced, which an instance-id map did not.
var nature_leaf_src: Array = [Color(0.4523, 0.9295, 0.8659), Color(0.4376, 0.9004, 0.8382)]
var nature_stone_src: Color = Color(0.9482, 0.7443, 0.619)
var nature_leaf_mats: Array = []
var nature_stone_mat: Material = null
var _leaf_i: int = 0


func _tex_hash(t: Texture2D) -> String:
	var key: = "t%dx%d_%d" % [t.get_width(), t.get_height(), t.get_format()]
	var img: = t.get_image()
	if img != null:
		var d: = img.get_data()
		var n: = mini(256, d.size())
		var acc: = 0
		for i in range(n):
			acc = (acc * 31 + int(d[i])) & 0x7fffffff
		key += "_%d_%d" % [d.size(), acc]
	return key


func _batch_key(mesh: Mesh, material: Material) -> String:
	# key on what the thing LOOKS like, not on object identity: mesh instance ids and material
	# instance ids are allocated per run, so the grouping - and with it the number of MultiMesh
	# nodes - changed from run to run and no two renders of the same code matched. A stable key
	# also merges copies of the same prop that arrived as separate objects.
	var mp: = mesh.resource_path
	if mp == "":
		mp = "gen|%d|%s" % [mesh.get_faces().size(), str(mesh.get_aabb().size)]
	var ms: = "none"
	if material is StandardMaterial3D:
		var sm: = material as StandardMaterial3D
		var tex: = ""
		if sm.albedo_texture != null:
			tex = sm.albedo_texture.resource_path
			if tex == "":
				# content-based, so the key does not depend on the order textures are met in:
				# encounter-order numbering changed the grouping (and the batch count) per run
				tex = _tex_hash(sm.albedo_texture)
		ms = "sig|%s|%s|%.3f|%.3f|%s" % [tex, sm.albedo_color.to_html(false), sm.metallic, sm.roughness, sm.emission_enabled]
	elif material != null:
		ms = "m" + str(material.get_instance_id())
	return mp + "||" + ms


func add(mesh: Mesh, material: Material, xform: Transform3D, cull: bool = false) -> void :
	if mesh == null:
		return
	var key: = _batch_key(mesh, material)
	if not _groups.has(key):
		_groups[key] = {"mesh": mesh, "material": material, "xforms": []}
	if cull:
		_cull[key] = true
	_groups[key]["xforms"].append(xform)


func add_scene(scene: PackedScene, xform: Transform3D, scale_mul: = 1.0, facade: Material = null, force_facade: = false, trim: Material = null) -> void :
	if scene == null:
		return
	var inst: = scene.instantiate()
	# only the biggest mesh of a building (its walls) gets the facade when forcing; plinths,
	# roof trims and ledges keep their own material instead of a stretched wall texture
	var main: MeshInstance3D = null
	if force_facade:
		main = _biggest_mesh(inst)
	_collect(inst, xform, scale_mul, facade, force_facade, main, trim)
	inst.free()


func _biggest_mesh(node: Node) -> MeshInstance3D:
	var best: MeshInstance3D = null
	var best_vol: = 0.0
	var stack: Array = [node]
	while stack.size() > 0:
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			var sz: = (n as MeshInstance3D).mesh.get_aabb().size
			var vol: = absf(sz.x * sz.y * sz.z)
			if vol > best_vol:
				best_vol = vol
				best = n as MeshInstance3D
	return best


func _is_plain_white(mat: Material) -> bool:
	if mat is StandardMaterial3D:
		var sm: = mat as StandardMaterial3D
		if sm.albedo_texture != null:
			return false
		var c: = sm.albedo_color
		if c.a < 0.5:
			return false
		var mx: = maxf(c.r, maxf(c.g, c.b))
		var mn: = minf(c.r, minf(c.g, c.b))
		return (mx - mn) < 0.14 and mx > 0.60
	return false


func _collect(node: Node, xform: Transform3D, scale_mul: float, facade: Material = null, force_facade: = false, main: MeshInstance3D = null, trim: Material = null) -> void :
	if node is MeshInstance3D:
		var mi: = node as MeshInstance3D
		if mi.mesh:
			var local: = mi.transform
			var x: = xform * local
			if scale_mul != 1.0:
				x.basis = x.basis.scaled(Vector3.ONE * scale_mul)
			var mat: Material = mi.material_override
			if mat == null and mi.mesh.get_surface_count() > 0:
				mat = mi.mesh.surface_get_material(0)
			mat = _nature_swap(mat)
			var take: = false
			if facade != null:
				if force_facade:
					take = (main == null) or (mi == main)
				else:
					take = _is_plain_white(mat)
			if OS.has_environment("IBS_BLDBG") and String(mi.mesh.resource_path).contains("building"):
				print("BLDBG ", mi.mesh.resource_path.get_file(), " take=", take, " force=", force_facade, " main=", (main == mi), " trim=", (trim != null), " hasfacade=", (facade != null))
			if take:
				mat = facade
			elif trim != null and force_facade:
				# ledges, plinth and roof trim: plain plaster from the wall's own colour
				mat = trim
			add(mi.mesh, mat, x)
	for c in node.get_children():
		_collect(c, xform, scale_mul, facade, force_facade, main, trim)


func _nature_swap(mat: Material) -> Material:
	if not (mat is StandardMaterial3D):
		return mat
	var a: Color = (mat as StandardMaterial3D).albedo_color
	for c in nature_leaf_src:
		if absf(a.r - c.r) < 0.02 and absf(a.g - c.g) < 0.02 and absf(a.b - c.b) < 0.02:
			if nature_leaf_mats.is_empty():
				return mat
			_leaf_i += 1
			return nature_leaf_mats[_leaf_i % nature_leaf_mats.size()]
	if absf(a.r - nature_stone_src.r) < 0.02 and absf(a.g - nature_stone_src.g) < 0.02 and absf(a.b - nature_stone_src.b) < 0.02:
		if nature_stone_mat != null:
			return nature_stone_mat
	return mat


func count() -> int:
	var n: = 0
	for k in _groups:
		n += (_groups[k]["xforms"] as Array).size()
	return n


func flush(parent: Node3D, shadows: = true) -> int:
	var made: = 0
	# Dictionary order is insertion order, which follows load order: two runs could differ. Sorting the
	# keys makes the whole flush - and the node count it produces - identical every run.
	var keys: Array = _groups.keys()
	keys.sort()
	# IBS_KEYDBG: how many of the batches exist only because two instances of the SAME mesh carry a
	# different albedo colour? That is the question the merge depends on, so it gets a number instead
	# of a reading of _batch_key().
	if OS.has_environment("IBS_KEYDBG"):
		var by_mesh: Dictionary = {}
		for k2 in keys:
			var g2: Dictionary = _groups[k2]
			var mp2: = String((g2["mesh"] as Mesh).resource_path).get_file()
			if not by_mesh.has(mp2):
				by_mesh[mp2] = []
			by_mesh[mp2].append(k2)
		var rows: Array = []
		for mp3 in by_mesh:
			var ks: Array = by_mesh[mp3]
			var cols: Dictionary = {}
			for k3 in ks:
				var m3 = (_groups[k3]["material"])
				if m3 is StandardMaterial3D:
					cols[((m3 as StandardMaterial3D).albedo_color).to_html(false)] = true
			rows.append([mp3, ks.size(), cols.size()])
		rows.sort_custom(func(a, b): return int(a[1]) > int(b[1]))
		var tot: = 0
		var col_only: = 0
		for r in rows:
			tot += int(r[1])
			col_only += int(r[1]) - 1
		print("KEYDBG meshes=%d batches=%d max_batches_one_mesh=%d" % [rows.size(), tot, (int(rows[0][1]) if rows.size() > 0 else 0)])
		for i2 in range(mini(10, rows.size())):
			print("KEYDBG %-40s batches=%3d colours=%3d" % [rows[i2][0], int(rows[i2][1]), int(rows[i2][2])])
	for key in keys:
		var g: Dictionary = _groups[key]
		var xforms: Array = g["xforms"]
		if xforms.is_empty():
			continue
		var mm: = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = g["mesh"]
		mm.instance_count = xforms.size()
		for i in range(xforms.size()):
			mm.set_instance_transform(i, xforms[i])
		var mmi: = MultiMeshInstance3D.new()
		mmi.multimesh = mm
		var mat: Material = g["material"]
		if OS.has_environment("IBS_BLDBG") and String(g["mesh"].resource_path).contains("building"):
			var sm2: = mat as StandardMaterial3D
			var ts: = "notex"
			if sm2 and sm2.albedo_texture:
				ts = "%dx%d" % [sm2.albedo_texture.get_width(), sm2.albedo_texture.get_height()]
			print("FLUSHDBG ", g["mesh"].resource_path.get_file(), " n=", xforms.size(), " col=", (sm2.albedo_color.to_html(false) if sm2 else "?"), " tex=", ts)
		if OS.has_environment("IBS_MODELLOG"):
			var x0: Transform3D = xforms[0]
			print("BATCH %s n=%d at=(%.0f,%.0f,%.0f)" % [g["mesh"].resource_path, xforms.size(), x0.origin.x, x0.origin.y, x0.origin.z])
		# Far vegetation: a tree past the view distance is drawn and never seen. A visibility range on
		# the batch costs no extra draw call (unlike splitting it into cells) and drops the instances
		# the camera cannot reach. IBS_TREERANGE=0 turns it off for an A/B.
		var _mpl: = String(g["mesh"].resource_path).to_lower()
		var _is_rock: bool = _mpl.contains("rock")
		if _mpl.contains("tree") or _mpl.contains("grass") or _mpl.contains("plant") or _mpl.contains("bush") or _is_rock:
			# Per quality tier, because the view distance is per tier too. Measured 30 Dec at LOW:
			# 170 m saved 1.8% (under the 3% bar), 140 m 3.4%, 120 m 13.6% of the drawn primitives.
			var _tier: int = clampi(int(GameState.get_setting("quality")), 0, 3)
			# A rock is smaller than a tree, so it stops being resolvable sooner: measured at LOW the
			# rock group costs 96k drawn primitives and a 1 m rock is about one pixel past 90 m.
			var _tr: float = [120.0, 220.0, 340.0, 420.0][_tier]
			if _is_rock:
				_tr *= 0.75
			if OS.get_environment("IBS_TREERANGE") != "":
				_tr = float(OS.get_environment("IBS_TREERANGE"))
			if _tr > 0.0:
				mmi.visibility_range_end = _tr
				mmi.visibility_range_end_margin = 25.0
				mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if mat:
			mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mmi)
		if OS.has_environment("IBS_MODELLOG"):
			print("BATCH1 %s n=%d node=%s" % [g["mesh"].resource_path, xforms.size(), mmi.name])
		made += 1
		# Vegetation is 41% of the world's triangles and a grass clump is a couple of pixels past
		# 60 m. Split those batches into 60 m cells with a distance cutoff, so far cells stop being
		# drawn at all. The geometry is untouched - only what is off screen is skipped.
		# Vegetation cell splitting is DISABLED: it made the node count vary between runs (1621 vs
		# 1664) because the instance order inside a batch follows load order, so the whole build
		# stopped being reproducible and no two frames matched. The culling itself works (draw calls
		# 783 -> 667, primitives -42%) but it has to be redone on a deterministic grid before it can
		# ship; a reproducible world is worth more than the saving.
		var mp: = String(g["mesh"].resource_path).to_lower()
		# Split only the groups that asked for it (add(..., cull=true)) - the window trims, which are
		# 1.28M triangles and must be distance-culled. Vegetation is NOT split by name any more: that
		# is what turned 26 batches into 1329 draw calls. IBS_SPLIT=1 splits everything (old
		# behaviour), IBS_NOSPLIT=1 splits nothing, for A/Bs.
		var _split: bool = bool(_cull.get(key, false))
		if OS.get_environment("IBS_SPLIT") != "":
			_split = true
		if OS.get_environment("IBS_NOSPLIT") != "":
			_split = false
		if _split and xforms.size() > 16:
			made += _split_cull(parent, mmi, g["mesh"], xforms, mat, shadows)
	_groups.clear()
	_cull.clear()
	return made


func _split_cull(parent: Node3D, first_node: MultiMeshInstance3D, mesh: Mesh, xforms: Array, mat: Material, shadows: bool) -> int:
	# One MultiMesh per 60 m cell, the node placed at the cell centre and the instances relative to
	# it, so each cell can carry its own visibility range. Returns how many extra nodes were made.
	var cell: = 60.0
	if OS.get_environment("IBS_CELL") != "":
		cell = maxf(20.0, float(OS.get_environment("IBS_CELL")))
	# sort by position first: the order instances arrive in depends on load order, and bucketing in
	# arrival order made the cell count - and so the node count - differ between runs
	var order: Array = []
	for i in range(xforms.size()):
		order.append(i)
	order.sort_custom(func(a, b):
		var pa: Vector3 = xforms[a].origin
		var pb: Vector3 = xforms[b].origin
		if pa.x != pb.x:
			return pa.x < pb.x
		if pa.z != pb.z:
			return pa.z < pb.z
		return pa.y < pb.y)
	var buckets: Dictionary = {}
	for oi in range(order.size()):
		var i: int = order[oi]
		var xf: Transform3D = xforms[i]
		var c: = Vector2i(floori(xf.origin.x / cell), floori(xf.origin.z / cell))
		if not buckets.has(c):
			buckets[c] = []
		buckets[c].append(i)
	if buckets.size() < 2:
		return 0
	var made: = 0
	var first: = true
	var cells: Array = buckets.keys()
	cells.sort_custom(func(a, b):
		if a.x != b.x:
			return a.x < b.x
		return a.y < b.y)
	for c in cells:
		var idxs: Array = buckets[c]
		var centre: = Vector3((float(c.x) + 0.5) * cell, 0.0, (float(c.y) + 0.5) * cell)
		var mm: = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = idxs.size()
		for k in range(idxs.size()):
			var xf: Transform3D = xforms[idxs[k]]
			xf.origin -= centre
			mm.set_instance_transform(k, xf)
		if OS.has_environment("IBS_MODELLOG"):
			print("BATCH2 %s n=%d cell=(%.0f,%.0f)" % [mesh.resource_path, idxs.size(), centre.x, centre.z])
		var node: MultiMeshInstance3D
		if first:
			node = first_node
			first = false
		else:
			node = MultiMeshInstance3D.new()
			if mat:
				node.material_override = mat
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(node)
			made += 1
		node.multimesh = mm
		node.position = centre
		node.visibility_range_end = 70.0
		node.visibility_range_end_margin = 15.0
		node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	return made
