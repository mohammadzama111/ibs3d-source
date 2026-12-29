extends Node3D
## One frame of the REAL road code, for judging the kerb and the road surface.
##
## Why this scene exists: scenes/shot_wires.tscn builds its own mock road strip, so a kerb could
## never appear in a shot taken there. This scene calls the world builder's own _build_roads() -
## the same function the game runs - and puts the camera at a rider's eye on a city road, looking
## down the right-hand edge, so the kerb face, the kerb top, the footpath and the mitti ke dher are
## all in frame if they exist at all.

var _wb: RefCounted


func _ready() -> void :
	# WorldBuilder extends RefCounted: give it the root, never add it to the tree.
	_wb = load("res://scripts/world/world_builder.gd").new()
	_wb.root = self
	# ONE entry point, shared with the game (world_builder.build_all). This rig used to copy the
	# build sequence and got it wrong twice: its own lighting (sun 1.15 against the game's 0.82) and
	# no finish_lamps(), so every lamp it placed was thrown away. `parts` only narrows the subset for
	# test frames - the commit calls inside build_all always run.
	var parts: PackedStringArray = PackedStringArray(["env"])
	if OS.get_environment("IBS_TERRAIN") != "":
		parts.append("ground")
		parts.append("mountain")
	parts.append("roads")
	if OS.get_environment("IBS_PROPS") != "":
		parts.append("props")
	var t0: int = Time.get_ticks_msec()
	_wb.build_all(parts)
	print("SHOTROAD build_ms=", Time.get_ticks_msec() - t0)
	if OS.get_environment("IBS_PAINTALL") != "" and _wb.env != null:
		# exact readback: no tonemapping, no exposure scaling on the painted colours
		_wb.env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		_wb.env.tonemap_exposure = 1.0
	if OS.get_environment("IBS_NODELIST") != "":
		_nl_dump()
	# IBS_STATS=<node>: triangle count, total area, degenerate count and open (boundary) edges for
	# one mesh. A mesh that "is there but invisible" is either empty, or made of slivers, or open.
	var _stn: String = OS.get_environment("IBS_STATS")
	if _stn != "":
		_stats_dump(_stn)
	# IBS_WIRE: wireframe over everything (or just IBS_ONLY). Holes and open edges show in five
	# seconds here, where a shaded frame hides them.
	if OS.get_environment("IBS_WIRE") != "":
		var _wa: Array = []
		_gi_collect(self, _wa)
		var _sh: Shader = Shader.new()
		_sh.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled, wireframe;\nvoid fragment() { ALBEDO = vec3(1.0); }"
		var _wm: ShaderMaterial = ShaderMaterial.new()
		_wm.shader = _sh
		for _wg in _wa:
			(_wg as GeometryInstance3D).material_override = _wm
		print("WIRE on")
	# IBS_PAINT=<node>: paint one mesh a flat colour, to name what a mystery surface belongs to.
	var _pn: String = OS.get_environment("IBS_PAINT")
	if _pn != "":
		var _pa: Array = []
		_gi_collect(self, _pa)
		var _pm: StandardMaterial3D = StandardMaterial3D.new()
		_pm.albedo_color = Color(1, 0, 0)
		_pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		for _pg in _pa:
			if String((_pg as Node).name) == _pn:
				(_pg as GeometryInstance3D).material_override = _pm
				print("PAINT ", _pn)
	# IBS_TREE: walk the whole scene and print class, name and world AABB for anything with geometry.
	# The black slab on the valley side survived every PAINT2 test, so it is not one of the named
	# meshes - this finds it by position instead of by name.
	if OS.get_environment("IBS_TREE") != "":
		var _walk: Array = []
		_tree_collect(self, _walk, 0)
	# IBS_MATPROBE=<name>: a mesh can carry its material in THREE places (material_override,
	# surface_override_material, and the mesh's own surface material). Editing one while the render
	# uses another is a whole class of "my change did nothing" bugs, so print all three with paths.
	var _mp: String = OS.get_environment("IBS_MATPROBE")
	if _mp != "":
		var _lst: Array = []
		_gi_collect(self, _lst)
		for _nm in _mp.split(","):
			var _want: String = _nm.strip_edges()
			for _g in _lst:
				if String((_g as Node).name) != _want:
					continue
				var _mi2: = _g as MeshInstance3D
				var _mo: Material = _mi2.material_override
				var _so: Material = _mi2.get_surface_override_material(0)
				var _mm2: Material = _mi2.mesh.surface_get_material(0) if _mi2.mesh != null else null
				print("MATPROBE %s override=%s surf_override=%s mesh_mat=%s" % [_want,
					(_mo.resource_path if _mo != null else "null"),
					(_so.resource_path if _so != null else "null"),
					(_mm2.resource_path if _mm2 != null else "null")])
				if _mo != null and _mo is StandardMaterial3D:
					print("  override tex=", (_mo as StandardMaterial3D).albedo_texture != null, " triplanar=", (_mo as StandardMaterial3D).uv1_triplanar)
				if _mm2 != null and _mm2 is StandardMaterial3D:
					print("  mesh_mat tex=", (_mm2 as StandardMaterial3D).albedo_texture != null, " triplanar=", (_mm2 as StandardMaterial3D).uv1_triplanar, " uv_scale=", (_mm2 as StandardMaterial3D).uv1_scale)
	# IBS_PAINTMODELS: paint every batcher-placed model instance (@-named) one flat colour. A small
	# object that no named mesh explains is almost always one of these, and this says so in one frame.
	if OS.get_environment("IBS_PAINTMODELS") != "":
		var _pm2: Array = []
		_gi_collect(self, _pm2)
		var _cnt: int = 0
		for _g3 in _pm2:
			if not String((_g3 as Node).name).begins_with("@"):
				continue
			# each model gets its own ID colour, so a pixel decodes to one model - not "is it a model"
			var _mm4: StandardMaterial3D = StandardMaterial3D.new()
			_mm4.albedo_color = Color8((_cnt * 37) % 256, (_cnt * 73) % 256, (_cnt * 151) % 256)
			_mm4.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_mm4.cull_mode = BaseMaterial3D.CULL_DISABLED
			(_g3 as GeometryInstance3D).material_override = _mm4
			var _ab4: AABB = (_g3 as MeshInstance3D).global_transform * (_g3 as MeshInstance3D).mesh.get_aabb()
			print("PM %d %s pos=(%.1f,%.1f,%.1f) size=(%.1f,%.1f,%.1f) owner_scene=%s" % [
				_cnt, (_g3 as Node).name, _ab4.position.x, _ab4.position.y, _ab4.position.z,
				_ab4.size.x, _ab4.size.y, _ab4.size.z, (_g3 as Node).owner.scene_file_path if (_g3 as Node).owner != null else ""])
			_cnt += 1
		print("PAINTMODELS ", _cnt)
	# IBS_PAINTALL: paint EVERY mesh with a unique colour and print the legend. Then a pixel read from
	# the frame names the mesh at that pixel - no raycast, no physics collider, no guessing a box.
	if OS.get_environment("IBS_PAINTALL") != "":
		var _pa3: Array = []
		_gi_collect(self, _pa3)
		for _i3 in range(_pa3.size()):
			var _nm3: String = String((_pa3[_i3] as Node).name)
			# ID encoded in the colour, not a nearest-match hue: decode the pixel back to an exact
			# index. Hue stepping repeated every ~7 entries and tonemapping shifted the painted
			# colour, which is how a 1 m bush 900 m away got named as the parapet.
			var _c3: Color = Color8((_i3 * 37) % 256, (_i3 * 73) % 256, (_i3 * 151) % 256)
			var _m3: StandardMaterial3D = StandardMaterial3D.new()
			_m3.albedo_color = _c3
			_m3.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_m3.cull_mode = BaseMaterial3D.CULL_DISABLED
			(_pa3[_i3] as GeometryInstance3D).material_override = _m3
			print("PAL %d %s %d %d %d" % [_i3, _nm3, (_i3 * 37) % 256, (_i3 * 73) % 256, (_i3 * 151) % 256])
	# IBS_PAINT2=<name1,name2,...>: paint several meshes at once, each a different flat colour, and
	# print the legend. One render then names every mystery surface instead of one render per mesh.
	var _pn2: String = OS.get_environment("IBS_PAINT2")
	if _pn2 != "":
		var _pa2: Array = []
		_gi_collect(self, _pa2)
		var _pal: Array = [Color(1, 0, 0), Color(0, 1, 0), Color(0, 0.35, 1), Color(1, 1, 0), Color(1, 0, 1), Color(0, 1, 1), Color(1, 0.5, 0), Color(0.5, 0, 1)]
		var _names: PackedStringArray = _pn2.split(",")
		for _i2 in range(_names.size()):
			var _nm: String = _names[_i2].strip_edges()
			var _m2: StandardMaterial3D = StandardMaterial3D.new()
			_m2.albedo_color = _pal[_i2 % _pal.size()]
			_m2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			# No culling: a surface seen from its BACK side painted nothing at all and looked like
			# "this mesh is not on screen", which sent one whole diagnosis the wrong way.
			_m2.cull_mode = BaseMaterial3D.CULL_DISABLED
			var _hit: int = 0
			for _pg2 in _pa2:
				if String((_pg2 as Node).name) == _nm:
					(_pg2 as GeometryInstance3D).material_override = _m2
					_hit += 1
			print("PAINT2 ", _nm, " = ", _m2.albedo_color, " nodes=", _hit)
	# IBS_PAINTONE=<name,...>: paint every listed mesh the SAME magenta. PAINT2 cycles eight
	# colours, so past eight names the legend repeats and a bisection lies. This one answers
	# "is the mystery shape inside this group of meshes" without colour bookkeeping.
	var _po: String = OS.get_environment("IBS_PAINTONE")
	if _po != "":
		var _pl: Array = []
		_gi_collect(self, _pl)
		var _pm: = StandardMaterial3D.new()
		_pm.albedo_color = Color(1, 0, 1)
		_pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_pm.cull_mode = BaseMaterial3D.CULL_DISABLED
		for _nm3 in _po.split(","):
			var _w3: String = _nm3.strip_edges()
			var _h3: int = 0
			for _g3 in _pl:
				if String((_g3 as Node).name) == _w3:
					(_g3 as GeometryInstance3D).material_override = _pm
					_h3 += 1
			print("PAINTONE ", _w3, " nodes=", _h3)
	# IBS_HIDE=<name,...>: hide listed meshes and keep the rest, the inverse of IBS_ONLY. Hiding a
	# whole group and diffing the frame answers "does the mystery shape live in here" in one render.
	var _hd: String = OS.get_environment("IBS_HIDE")
	if _hd != "":
		var _hl: Array = []
		_gi_collect(self, _hl)
		for _w4 in _hd.split(","):
			var _n4: String = _w4.strip_edges()
			var _c4: int = 0
			for _g4 in _hl:
				if String((_g4 as Node).name) == _n4:
					(_g4 as GeometryInstance3D).visible = false
					_c4 += 1
			print("HIDE ", _n4, " nodes=", _c4)
	# IBS_ONLY=<node name>: hide every other GeometryInstance3D, so a mystery shape can be pinned
	# to the one mesh that owns it by bisection instead of by guessing.
	var _only: String = OS.get_environment("IBS_ONLY")
	if _only != "":
		var _al2: Array = []
		_gi_collect(self, _al2)
		for _g2 in _al2:
			var _gi2: GeometryInstance3D = _g2
			if String(_gi2.name) != _only:
				_gi2.visible = false
		print("ONLY ", _only)
	print("SHOTROAD build_roads_ms=", Time.get_ticks_msec() - t0)

	if OS.get_environment("IBS_UNSHADED") != "":
		# take the light out of the question: plain unshaded white on the terrain. If the black
		# faces stay black, the light is not the cause - geometry or normals are.
		var um: = StandardMaterial3D.new()
		um.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		um.albedo_color = Color(1.0, 1.0, 1.0)
		for ch in get_children():
			if ch is MeshInstance3D:
				var mi: MeshInstance3D = ch
				mi.material_override = um
				print("UNSHADED applied to ", String(mi.name))

	if OS.get_environment("IBS_NORMCHK") != "":
		# which mesh owns the black jagged faces, and how many of its triangles face downward? A
		# triangle whose geometric normal points down on a terrain surface is wound the wrong way:
		# with culling on it is invisible, with culling off it is lit from a flipped normal.
		for ch in get_children():
			if not (ch is MeshInstance3D):
				continue
			var mi: MeshInstance3D = ch
			var m: Mesh = mi.mesh
			if m == null:
				continue
			for si in range(m.get_surface_count()):
				var arr: = m.surface_get_arrays(si)
				var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var idx = arr[Mesh.ARRAY_INDEX]
				var down: int = 0
				var tot: int = 0
				if idx != null and idx.size() >= 3:
					var t: int = 0
					while t + 2 < idx.size():
						var a: Vector3 = v[idx[t]]
						var b: Vector3 = v[idx[t + 1]]
						var c: Vector3 = v[idx[t + 2]]
						var nrm: Vector3 = (b - a).cross(c - a)
						if nrm.length() > 1e-6:
							tot += 1
							if nrm.normalized().y < -0.2:
								down += 1
						t += 3
				print("NORMCHK %-22s surf=%d tris=%d down=%d" % [String(mi.name), si, tot, down])
		get_tree().quit()
		return

	if OS.get_environment("IBS_ROADALL") != "":
		# which road is the one that climbs into the sky? worst gap per road, named
		for r in WorldLayout.roads():
			var mp: PackedVector3Array = _wb._sample_polyline(r["points"], 7.0)
			var worst: float = -1e9
			var wp: = Vector3.ZERO
			for k in range(mp.size()):
				var g: float = WorldLayout.mountain_height(mp[k].x, mp[k].z)
				if mp[k].y - g > worst:
					worst = mp[k].y - g
					wp = mp[k]
			print("ROADALL %-14s kind=%-9s w=%.1f worst_gap=%.2f at (%.1f,%.2f,%.1f)" % [String(r["name"]), String(r["kind"]), float(r["width"]), worst, wp.x, wp.y, wp.z])
		get_tree().quit()
		return

	if OS.get_environment("IBS_FILLCHK") != "":
		# Does the fill actually reach the ground, and what ratio did it build? Walk the mountain
		# road's downhill edges: for each one, sample the slope from the edge to its far point and
		# compare the slope surface with the terrain underneath it.
		var worst_mid: float = -1e9
		var worst_ratio: float = 0.0
		var n_edges: int = 0
		for r in WorldLayout.roads():
			if String(r["kind"]) != "mountain":
				continue
			print("FILLCHK mountain width=%.1f m kind=%s" % [float(r["width"]), String(r["kind"])])
			var mp: PackedVector3Array = _wb._sample_polyline(r["points"], 7.0)
			var hw: float = float(r["width"]) * 0.5
			for k in range(mp.size() - 1):
				var p0: = mp[k]
				var p1: = mp[k + 1]
				var dd: = p1 - p0
				dd.y = 0.0
				if dd.length() < 0.01:
					continue
				dd = dd.normalized()
				var lf: = Vector3( - dd.z, 0.0, dd.x)
				for sgn in [1.0, -1.0]:
					var e0: Vector3 = p0 + lf * (hw * sgn)
					var e1: Vector3 = p1 + lf * (hw * sgn)
					var g0: float = WorldLayout.mountain_height(e0.x, e0.z)
					var g1: float = WorldLayout.mountain_height(e1.x, e1.z)
					var drop: float = maxf(p0.y - g0, p1.y - g1)
					if drop < 0.25:
						continue
					n_edges += 1
					# measure the surface the builder actually lays: march outward, at each station the
					# higher of the terrain and the 1:1.5 slope line, and report the air under it
					var edge_y: float = p0.y - 0.03
					var dstep: float = 0.0
					while dstep < 12.0:
						dstep += 1.2
						var q2: Vector3 = p0 + lf * ((hw + dstep) * sgn)
						var gt: float = WorldLayout.mountain_height(q2.x, q2.z)
						var ys: float = maxf(gt + 0.02, edge_y - dstep / 1.5)
						worst_mid = maxf(worst_mid, ys - gt)
						worst_ratio = maxf(worst_ratio, dstep / maxf(edge_y - ys, 0.001))
						if ys <= gt + 0.05:
							break
					var qe: Vector3 = p0 + lf * ((hw + dstep + 1.2) * sgn)
					worst_mid = maxf(worst_mid, 0.0)
		print("FILLCHK edges_filled=%d worst_ratio=%.2f worst_mid_gap=%.2f m" % [n_edges, worst_ratio, worst_mid])
		get_tree().quit()
		return

	if OS.get_environment("IBS_XSEC") != "":
		# cross-section at the worst point: how steep is the hill under a 14 m wide flat road?
		var c: = Vector3(159.35, 248.00, -1906.74)
		print("XSEC at ", c)
		for off in [-10.0, -7.0, -5.4, -3.0, 0.0, 3.0, 5.4, 7.0, 10.0]:
			var g: float = WorldLayout.mountain_height(c.x + off, c.z)
			print("XSEC off=%.1f terrain=%.2f road=%.2f gap=%.2f" % [off, g, c.y, c.y - g])
		get_tree().quit()
		return

	if OS.get_environment("IBS_ROADPROF") != "":
		# where exactly does the mountain road leave the ground? print the profile, not the worst case
		for r in WorldLayout.roads():
			if String(r["kind"]) != "mountain":
				continue
			var mp: PackedVector3Array = _wb._sample_polyline(r["points"], 6.0)
			print("ROADPROF mountain samples=", mp.size())
			# the last samples matter most: a ribbon that climbs into the sky is the road's own line
			for k2 in range(maxi(0, mp.size() - 8), mp.size()):
				var q: Vector3 = mp[k2]
				print("ROADEND i=%d p=(%.1f,%.2f,%.1f) terrain=%.2f diff=%.2f" % [k2, q.x, q.y, q.z, WorldLayout.mountain_height(q.x, q.z), q.y - WorldLayout.mountain_height(q.x, q.z)])
			var k2: int = 0
			while k2 < mp.size() - 1:
				var q: Vector3 = mp[k2]
				var g: float = WorldLayout.mountain_height(q.x, q.z)
				print("ROADPROF i=%d p=(%.1f,%.2f,%.1f) terrain=%.2f diff=%.2f" % [k2, q.x, q.y, q.z, g, q.y - g])
				k2 += 12
		get_tree().quit()
		return

	if OS.get_environment("IBS_ROADVS") != "":
		# Does the road follow the ground? For every mountain-road sample, compare the road surface
		# with the terrain under it and report the worst gap on each side.
		var worst_up: float = -1e9
		var worst_dn: float = 1e9
		var at_up: = Vector3.ZERO
		var at_dn: = Vector3.ZERO
		for r in WorldLayout.roads():
			if String(r["kind"]) != "mountain":
				continue
			var mp: PackedVector3Array = _wb._sample_polyline(r["points"], 6.0)
			for k in range(mp.size() - 1):
				var dd: Vector3 = mp[k + 1] - mp[k]
				dd.y = 0.0
				if dd.length() < 0.01:
					continue
				dd = dd.normalized()
				var lf: = Vector3( - dd.z, 0.0, dd.x)
				for sg in [1.0, -1.0]:
					for off in [0.0, 3.0, 5.4, 7.0]:
						var q: Vector3 = mp[k] + lf * (sg * off)
						var g: float = WorldLayout.mountain_height(q.x, q.z)
						var gap: float = mp[k].y - g
						if gap > worst_up:
							worst_up = gap
							at_up = q
						if gap < worst_dn:
							worst_dn = gap
							at_dn = q
		print("ROADVS mountain road vs terrain: worst road-above-ground=%.2f m at %s ; worst road-below-ground=%.2f m at %s" % [worst_up, str(at_up), worst_dn, str(at_dn)])
		get_tree().quit()
		return

	var want: String = OS.get_environment("IBS_KIND")
	if want == "":
		want = "city"
	var road: = {}
	for r in WorldLayout.roads():
		if String(r["kind"]) == want:
			road = r
			break
	if road.is_empty():
		print("SHOTROAD no city road")
		get_tree().quit()
		return
	var pts: PackedVector3Array = _wb._sample_polyline(road["points"], 6.0)
	var i: int = int(pts.size() * 0.35)
	# IBS_AT=x,y,z aims the shot at a named spot on this road (the worst measured gap, for one):
	# the camera stands a few samples back along the road and looks down at it.
	var at_env: String = OS.get_environment("IBS_AT")
	if at_env != "":
		var f: PackedStringArray = at_env.split(",")
		if f.size() == 3:
			var target: = Vector3(float(f[0]), float(f[1]), float(f[2]))
			var best: int = 0
			var bd: float = 1e18
			for k in range(pts.size()):
				var dd2: float = Vector2(pts[k].x - target.x, pts[k].z - target.z).length()
				if dd2 < bd:
					bd = dd2
					best = k
			i = maxi(0, best - 4)
			var p0b: Vector3 = pts[i]
			var cam0: = Camera3D.new()
			cam0.fov = 68.0
			cam0.global_position = p0b + Vector3(0.0, 1.70, 0.0)
			# IBS_OFF shifts the eye sideways (metres) so the same spot can be looked at from the
			# sun side and the shade side: if the grass is green on one and black on the other, the
			# texture is fine and the light is the problem.
			var off_env: String = OS.get_environment("IBS_OFF")
			if off_env != "":
				var fwd: Vector3 = (target - cam0.global_position)
				fwd.y = 0.0
				if fwd.length() > 0.01:
					fwd = fwd.normalized()
					var lft: = Vector3( - fwd.z, 0.0, fwd.x)
					cam0.global_position += lft * float(off_env)
			add_child(cam0)
			cam0.look_at(target + Vector3(0.0, -0.8, 0.0))
			cam0.current = true
			print("SHOTROAD AT target=", target, " nearest_i=", best, " cam=", cam0.global_position,
				" road_y=%.3f" % p0b.y, " cam_above_road=%.2f" % (cam0.global_position.y - p0b.y))
			for i3 in range(3):
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var im2: = get_viewport().get_texture().get_image()
			var tg2: String = OS.get_environment("IBS_TAG")
			if tg2 == "":
				tg2 = "roadat"
			print("SHOT ", tg2, " saved=", im2.save_png("res://build/ab_%s.png" % tg2))
			get_tree().quit()
			return
	var p0: Vector3 = pts[i]
	var d: Vector3 = pts[i + 1] - p0
	d.y = 0.0
	d = d.normalized()
	var right: = Vector3( - d.z, 0.0, d.x)
	var hw: float = float(road["width"]) * 0.5
	var cam: = Camera3D.new()
	cam.fov = 68.0
	# rider's eye, 1.70 m over the road, one metre inside the right edge, aimed down at that edge
	cam.global_position = p0 + right * (hw - 1.0) + Vector3(0.0, 1.70, 0.0)
	add_child(cam)
	cam.look_at(p0 + d * 7.0 + right * (hw + 1.4) + Vector3(0.0, -0.2, 0.0))
	cam.current = true
	print("SHOTROAD road=", String(road["name"]), " hw=%.1f" % hw, " road_y=%.3f" % p0.y,
		" cam=", cam.global_position, " cam_above_road=%.2f" % (cam.global_position.y - p0.y))

	for i2 in range(3):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: = get_viewport().get_texture().get_image()
	var tag: String = OS.get_environment("IBS_TAG")
	if tag == "":
		tag = "road"
	print("SHOT ", tag, " saved=", img.save_png("res://build/ab_%s.png" % tag))
	get_tree().quit()



func _nl_collect(n: Node, out: Array) -> void :
	for c in n.get_children():
		if c is MeshInstance3D:
			out.append(c)
		_nl_collect(c, out)


func _nl_dump() -> void :
	var _all: Array = []
	_gi_collect(self, _all)
	print("NODELIST count=", _all.size())
	for _g in _all:
		var _gi: GeometryInstance3D = _g
		var _cls: String = _gi.get_class()
		var _ab: AABB = _gi.get_aabb()
		var _albedo: String = "n/a"
		var _matp: String = "none"
		var _mats: Array = []
		if _gi is MeshInstance3D and (_gi as MeshInstance3D).mesh != null:
			var _m: Mesh = (_gi as MeshInstance3D).mesh
			for _si in range(_m.get_surface_count()):
				_mats.append(_m.surface_get_material(_si))
		elif _gi is MultiMeshInstance3D and (_gi as MultiMeshInstance3D).multimesh != null:
			_mats.append((_gi as MultiMeshInstance3D).multimesh.mesh)
		for _mm in _mats:
			if _mm is Material:
				_matp = _mm.resource_path
				if _mm is StandardMaterial3D:
					_albedo = str((_mm as StandardMaterial3D).albedo_color)
		var _inst: String = ""
		if _gi is MultiMeshInstance3D:
			var _mmi: MultiMeshInstance3D = _gi
			if _mmi.multimesh != null:
				_inst = " instances=%d" % _mmi.multimesh.instance_count
		var _tris: int = 0
		if _gi is MeshInstance3D and (_gi as MeshInstance3D).mesh != null:
			_tris = (_gi as MeshInstance3D).mesh.get_faces().size() / 3
		print("NODE ", _cls, " ", String(_gi.get_path()), " tris=", _tris, " aabb_size=", _ab.size, " mat=", _matp, " albedo=", _albedo, _inst)


func _tree_collect(n: Node, out: Array, depth: int) -> void :
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var ab: AABB = (n as MeshInstance3D).global_transform * (n as MeshInstance3D).mesh.get_aabb()
		print("TREE %s%s [%s] tris=%d aabb pos=(%.0f,%.0f,%.0f) size=(%.1f,%.1f,%.1f) mesh=%s" % [
			" ".repeat(depth), n.name, n.get_class(),
			(n as MeshInstance3D).mesh.get_faces().size() / 3,
			ab.position.x, ab.position.y, ab.position.z, ab.size.x, ab.size.y, ab.size.z,
			(n as MeshInstance3D).mesh.resource_path])
	elif n is MultiMeshInstance3D:
		print("TREE %s%s [MultiMesh] instances=%d" % [" ".repeat(depth), n.name, (n as MultiMeshInstance3D).multimesh.instance_count if (n as MultiMeshInstance3D).multimesh != null else 0])
	for c in n.get_children():
		_tree_collect(c, out, depth + 1)


func _gi_collect(n: Node, out: Array) -> void :
	for c in n.get_children():
		if c is GeometryInstance3D:
			out.append(c)
		_gi_collect(c, out)


func _stats_dump(node_name: String) -> void :
	var _all: Array = []
	_gi_collect(self, _all)
	for _g in _all:
		var _n: Node = _g
		if String(_n.name) != node_name:
			continue
		var _mi: MeshInstance3D = _g as MeshInstance3D
		if _mi == null or _mi.mesh == null:
			print("STATS ", node_name, " not a MeshInstance3D mesh")
			return
		var tris: int = 0
		var area: float = 0.0
		var degen: int = 0
		var sliver: int = 0
		var edges: Dictionary = {}
		for s in range(_mi.mesh.get_surface_count()):
			var a: Array = _mi.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = PackedInt32Array()
			if a[Mesh.ARRAY_INDEX] != null:
				idx = a[Mesh.ARRAY_INDEX]
			var n: int = idx.size() if idx.size() > 0 else verts.size()
			var t: int = 0
			while t + 2 < n:
				var i0: int = idx[t] if idx.size() > 0 else t
				var i1: int = idx[t + 1] if idx.size() > 0 else t + 1
				var i2: int = idx[t + 2] if idx.size() > 0 else t + 2
				var v0: Vector3 = verts[i0]
				var v1: Vector3 = verts[i1]
				var v2: Vector3 = verts[i2]
				var ar: float = 0.5 * (v1 - v0).cross(v2 - v0).length()
				tris += 1
				area += ar
				if ar < 0.000001:
					degen += 1
				elif ar < 0.01:
					sliver += 1
				for pr in [[i0, i1], [i1, i2], [i2, i0]]:
					var k: int = mini(pr[0], pr[1]) * 1000000 + maxi(pr[0], pr[1])
					edges[k] = int(edges.get(k, 0)) + 1
				t += 3
		var open: int = 0
		for k2 in edges.keys():
			if int(edges[k2]) == 1:
				open += 1
		print("STATS ", node_name, " tris=", tris, " area_m2=%.2f" % area, " degenerate=", degen, " sliver_lt0.01=", sliver, " open_edges=", open)
		return
	print("STATS ", node_name, " NOT FOUND")
