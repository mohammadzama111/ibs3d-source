extends Node3D
## One frame of the REAL road code, for judging the kerb and the road surface.
##
## Why this scene exists: scenes/shot_wires.tscn builds its own mock road strip, so a kerb could
## never appear in a shot taken there. This scene calls the world builder's own _build_roads() -
## the same function the game runs - and puts the camera at a rider's eye on a city road, looking
## down the right-hand edge, so the kerb face, the kerb top, the footpath and the mitti ke dher are
## all in frame if they exist at all.

var _lampcam_from: Vector3 = Vector3.ZERO
var _lampcam_at: Vector3 = Vector3.ZERO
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
	# IBS_WEATHER=rain|storm|fog|haze|cloudy|clear: build the real WeatherSystem in the shot rig and
	# hold it at one state, so a particle claim can be judged in a frame instead of read out of code.
	# Before this the rig never built weather at all, which is why nothing particle-shaped could be
	# checked in a still.
	if OS.get_environment("IBS_WEATHER") != "":
		var wst: String = OS.get_environment("IBS_WEATHER")
		var foll: Node3D = Node3D.new()
		foll.position = Vector3(159.35, 248.0, -1906.74)
		add_child(foll)
		var ws: Node3D = load("res://scripts/world/weather.gd").new()
		add_child(ws)
		ws.setup(_wb.env, foll, {"rain": 400, "fog_density": 0.0034})
		ws.force_state(wst)
		ws._apply_state(wst)
		ws.set_process(false)
		ws._rain_amount = 1.0 if (wst == "rain" or wst == "storm") else 0.0
		if ws.rain_particles != null:
			ws.rain_particles.position = foll.position + Vector3(0, 14, 0)
			ws.rain_particles.emitting = ws._rain_amount > 0.15
		if _wb.env != null:
			_wb.env.fog_density = ws._target_fog
			if _wb.env.fog_mode == Environment.FOG_MODE_DEPTH:
				_wb.env.fog_depth_end = clampf(1.05 / maxf(_wb.env.fog_density, 0.0002), 120.0, 900.0)
		print("WEATHERDBG state=", wst, " rain_amount=", ws._rain_amount, " rain_count=", (ws.rain_particles.amount if ws.rain_particles else 0), " fog_density=", _wb.env.fog_density, " fog_end=", _wb.env.fog_depth_end)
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
	# IBS_NORMALS=<mesh name>: is the mesh shaded flat or smooth? Counts positions that carry more
	# than one normal (the flat-shading signature) and the angle between each vertex normal and its
	# triangle's face normal. A hunch about "flat normals make the bands" is worth nothing unmeasured.
	var _nrm: String = OS.get_environment("IBS_NORMALS")
	if _nrm != "":
		var _nl: Array = []
		_gi_collect(self, _nl)
		for _g5 in _nl:
			var _mi5: = _g5 as MeshInstance3D
			if String(_mi5.name) != _nrm or _mi5.mesh == null:
				continue
			var _a5: Array = _mi5.mesh.surface_get_arrays(0)
			var _ca: PackedColorArray = _a5[Mesh.ARRAY_COLOR]
			if _ca.size() > 0:
				var _mn: float = 9.0
				var _mx: float = 0.0
				var _sum: float = 0.0
				for _c7 in _ca:
					var _v7: float = maxf(_c7.r, maxf(_c7.g, _c7.b))
					_mn = minf(_mn, _v7)
					_mx = maxf(_mx, _v7)
					_sum += _v7
				print("MESHCOL %s n=%d min=%.4f mean=%.4f max=%.4f" % [_nrm, _ca.size(), _mn, _sum / float(_ca.size()), _mx])
			var _vp: PackedVector3Array = _a5[Mesh.ARRAY_VERTEX]
			var _vn: PackedVector3Array = _a5[Mesh.ARRAY_NORMAL]
			var _idx: PackedInt32Array = _a5[Mesh.ARRAY_INDEX]
			var _byp: Dictionary = {}
			for _i5 in range(_vp.size()):
				var _k5: String = "%.3f_%.3f_%.3f" % [_vp[_i5].x, _vp[_i5].y, _vp[_i5].z]
				byp_append(_byp, _k5, _vn[_i5])
			var _dup: int = 0
			for _k6 in _byp:
				if (_byp[_k6] as Array).size() > 1:
					_dup += 1
			var _ang: float = 0.0
			var _tri: int = 0
			var _i6: int = 0
			while _i6 + 2 < _idx.size():
				var _p0: Vector3 = _vp[_idx[_i6]]
				var _p1: Vector3 = _vp[_idx[_i6 + 1]]
				var _p2: Vector3 = _vp[_idx[_i6 + 2]]
				var _fn: Vector3 = (_p1 - _p0).cross(_p2 - _p0)
				if _fn.length() > 0.000001:
					_fn = _fn.normalized()
					for _j6 in range(3):
						_ang += rad_to_deg(_fn.angle_to(_vn[_idx[_i6 + _j6]]))
					_tri += 1
				_i6 += 3
			print("NORMALS %s verts=%d tris=%d dup_positions=%d mean_vert_vs_face_deg=%.2f" % [
				_nrm, _vp.size(), _tri, _dup, (_ang / maxf(1.0, float(_tri * 3)))])
	# IBS_GREENH: the check the last report owed. For every sampled vertex colour: is the green on
	# crests or in hollows? curvature = height minus the 4-neighbour average at 3 m (positive = crest),
	# and relh = height minus the 30 m neighbourhood average (large-scale: is the patch up or down).
	var _gh: String = OS.get_environment("IBS_GREENH")
	if _gh != "":
		var _x0: float = -420.0
		var _x1: float = 420.0
		var _z0: float = -2450.0
		var _z1: float = -1450.0
		var _st5: float = 6.0
		var _gn: Array = []
		var _tn: Array = []
		var _gy: float = 0.0
		var _ty: float = 0.0
		var _gc: float = 0.0
		var _tc: float = 0.0
		var _gh2: float = 0.0
		var _th: float = 0.0
		var _crest_g: int = 0
		var _crest_t: int = 0
		var _holl_g: int = 0
		var _holl_t: int = 0
		var _gv: Array = []
		var _x: float = _x0
		while _x <= _x1:
			var _z: float = _z0
			while _z <= _z1:
				var _h: float = WorldLayout.mountain_height(_x, _z)
				var _c: Color = _wb._mountain_tone(Vector3(_x, _h, _z))
				var _green: bool = _c.g > _c.r + 0.015
				var _hn: float = (WorldLayout.mountain_height(_x + 3.0, _z) + WorldLayout.mountain_height(_x - 3.0, _z)
					+ WorldLayout.mountain_height(_x, _z + 3.0) + WorldLayout.mountain_height(_x, _z - 3.0)) * 0.25
				var _curv: float = _h - _hn
				var _h30: float = (WorldLayout.mountain_height(_x + 30.0, _z) + WorldLayout.mountain_height(_x - 30.0, _z)
					+ WorldLayout.mountain_height(_x, _z + 30.0) + WorldLayout.mountain_height(_x, _z - 30.0)) * 0.25
				var _relh: float = _h - _h30
				if _green:
					_gn.append(_curv)
					_gy += _h
					_gc += _curv
					_gh2 += _relh
					if _curv > 0.6: _crest_g += 1
					if _curv < -0.6: _holl_g += 1
					_gv.append(_c.g - _c.r)
				else:
					_tn.append(_curv)
					_ty += _h
					_tc += _curv
					_th += _relh
					if _curv > 0.6: _crest_t += 1
					if _curv < -0.6: _holl_t += 1
				_z += _st5
			_x += _st5
		var _ng: int = _gn.size()
		var _nt: int = _tn.size()
		print("GREENH samples green=%d tan=%d green_share=%.3f" % [_ng, _nt, float(_ng) / maxf(1.0, float(_ng + _nt))])
		print("GREENH green: mean_y=%.1f mean_curv=%.3f mean_relh30=%.2f crest%%=%.1f hollow%%=%.1f" % [
			_gy / maxf(1.0, float(_ng)), _gc / maxf(1.0, float(_ng)), _gh2 / maxf(1.0, float(_ng)),
			100.0 * float(_crest_g) / maxf(1.0, float(_ng)), 100.0 * float(_holl_g) / maxf(1.0, float(_ng))])
		print("GREENH tan:   mean_y=%.1f mean_curv=%.3f mean_relh30=%.2f crest%%=%.1f hollow%%=%.1f" % [
			_ty / maxf(1.0, float(_nt)), _tc / maxf(1.0, float(_nt)), _th / maxf(1.0, float(_nt)),
			100.0 * float(_crest_t) / maxf(1.0, float(_nt)), 100.0 * float(_holl_t) / maxf(1.0, float(_nt))])
		# curvature at 12 m and 24 m: the 3 m term came out at +-0.01 m, so conc=clamp((hn-hc)/2.5) is
		# ~0 everywhere and the hollow darkening never fired. Measure the scale the bowls really are.
		for _sc in [12.0, 24.0]:
			var _cs: Array = []
			var _xs: float = _x0
			while _xs <= _x1:
				var _zs: float = _z0
				while _zs <= _z1:
					var _hs: float = WorldLayout.mountain_height(_xs, _zs)
					var _hn2: float = (WorldLayout.mountain_height(_xs + _sc, _zs) + WorldLayout.mountain_height(_xs - _sc, _zs)
						+ WorldLayout.mountain_height(_xs, _zs + _sc) + WorldLayout.mountain_height(_xs, _zs - _sc)) * 0.25
					_cs.append(_hs - _hn2)
					_zs += 12.0
				_xs += 12.0
			_cs.sort()
			var _ncs: int = _cs.size()
			print("GREENH curv@%.0fm p05=%.2f p25=%.2f p50=%.2f p75=%.2f p95=%.2f" % [_sc,
				_cs[int(0.05 * (_ncs - 1))], _cs[int(0.25 * (_ncs - 1))], _cs[int(0.5 * (_ncs - 1))],
				_cs[int(0.75 * (_ncs - 1))], _cs[int(0.95 * (_ncs - 1))]])
		# the tone the mesh actually carries, sampled on the same grid: this is what the frame can show
		var _tv: Array = []
		var _xs3: float = _x0
		while _xs3 <= _x1:
			var _zs3: float = _z0
			while _zs3 <= _z1:
				_tv.append(_wb._mountain_tone(Vector3(_xs3, WorldLayout.mountain_height(_xs3, _zs3), _zs3)).v)
				_zs3 += 12.0
			_xs3 += 12.0
		_tv.sort()
		var _ntv: int = _tv.size()
		print("GREENH tone p05=%.4f p25=%.4f p50=%.4f p75=%.4f p95=%.4f" % [_tv[int(0.05*(_ntv-1))], _tv[int(0.25*(_ntv-1))], _tv[int(0.5*(_ntv-1))], _tv[int(0.75*(_ntv-1))], _tv[int(0.95*(_ntv-1))]])
		# the noise fields' real range: FastNoiseLite does not span 0..1, and a smoothstep written for
		# 0.30..0.70 against a field that actually lives in 0.42..0.58 flattens every patch into one tone.
		var _f4: Array = []
		var _f5: Array = []
		var _xs2: float = _x0
		while _xs2 <= _x1:
			var _zs2: float = _z0
			while _zs2 <= _z1:
				_f4.append(_wb._mtn_n4.get_noise_2d(_xs2, _zs2) * 0.5 + 0.5)
				_f5.append(_wb._mtn_n5.get_noise_2d(_xs2, _zs2) * 0.5 + 0.5)
				_zs2 += 20.0
			_xs2 += 20.0
		_f4.sort()
		_f5.sort()
		var _n4s: int = _f4.size()
		print("GREENH n4 p05=%.3f p25=%.3f p50=%.3f p75=%.3f p95=%.3f" % [_f4[int(0.05*(_n4s-1))], _f4[int(0.25*(_n4s-1))], _f4[int(0.5*(_n4s-1))], _f4[int(0.75*(_n4s-1))], _f4[int(0.95*(_n4s-1))]])
		print("GREENH n5 p05=%.3f p25=%.3f p50=%.3f p75=%.3f p95=%.3f" % [_f5[int(0.05*(_n4s-1))], _f5[int(0.25*(_n4s-1))], _f5[int(0.5*(_n4s-1))], _f5[int(0.75*(_n4s-1))], _f5[int(0.95*(_n4s-1))]])
		# band period: walk one column up the hill and count how often the tone crosses its own 30 m
		# average. Rows of a 6 m grid give a period near 12 m; a noise field gives its own wavelength.
		var _col: Array = []
		var _zc: float = _z0
		while _zc <= _z1:
			_col.append(_wb._mountain_tone(Vector3(200.0, WorldLayout.mountain_height(200.0, _zc), _zc)).v)
			_zc += 3.0
		var _cross_n: int = 0
		for _i9 in range(10, _col.size() - 10):
			var _avg: float = 0.0
			for _j9 in range(_i9 - 10, _i9 + 10):
				_avg += _col[_j9]
			_avg /= 20.0
			var _d0: float = _col[_i9 - 1] - _avg
			var _d1: float = _col[_i9] - _avg
			if (_d0 < 0.0 and _d1 >= 0.0) or (_d0 > 0.0 and _d1 <= 0.0):
				_cross_n += 1
		var _span_m: float = (_col.size() - 20) * 3.0
		print("GREENH band crossings=%d over %.0f m -> period=%.1f m" % [_cross_n, _span_m, (2.0 * _span_m) / maxf(1.0, float(_cross_n))])
		if _ng > 0:
			_gv.sort()
			print("GREENH green g-r: p05=%.3f p50=%.3f p95=%.3f" % [_gv[int(0.05 * (_ng - 1))], _gv[int(0.5 * (_ng - 1))], _gv[int(0.95 * (_ng - 1))]])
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
	# IBS_BOXTEST: a plain box with a StandardMaterial3D hung over the road. Nothing else in this
	# scene is a standard material any more (terrain and road are both custom shaders), so if this box
	# casts no shadow the shadow map itself is not running; if it does, the custom shaders are the
	# reason nothing else casts or receives one.
	if OS.get_environment("IBS_BOXTEST") != "":
		var bm: = MeshInstance3D.new()
		bm.name = "ShadowTestBox"
		var bmesh: = BoxMesh.new()
		bmesh.size = Vector3(3.0, 0.5, 3.0)
		bm.mesh = bmesh
		var bmat: = StandardMaterial3D.new()
		bmat.albedo_color = Color(0.85, 0.85, 0.85)
		bmat.roughness = 0.8
		bm.material_override = bmat
		bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(bm)
		# in FRONT of the camera, along its own forward vector: the first attempt put it 9 m along -Z,
		# which is beside the camera (it looks along +X here), so the box was off the edge of the frame
		# and the test proved nothing.
		bm.global_position = Vector3(142.6471, 250.0406, -1904.412) + Vector3(0.99, 0.0, -0.138) * 10.0 + Vector3.UP * 3.2
		print("BOXTEST placed at ", bm.global_position)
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
	# IBS_EMISSIVE=1: every material in the scene that emits, with its value. Emission clips at 1.0,
	# so any material whose brightest channel times its energy is over 1.0 renders a pure-white patch
	# with no colour left - which is what the lamp lens did at 3.2. One sweep, so the whole game can be
	# checked instead of finding them one white blob at a time.
	if OS.get_environment("IBS_EMISSIVE") == "1":
		if OS.get_environment("IBS_NIGHT") == "1":
			_wb.set_night_facades(true)
		var stack2: Array = [_wb.root]
		var seen2: Dictionary = {}
		while stack2.size() > 0:
			var nd: Node = stack2.pop_back()
			if nd == null:
				continue
			for ch in nd.get_children():
				stack2.append(ch)
			if nd is GeometryInstance3D:
				var gi: = nd as GeometryInstance3D
				var mats: Array = []
				if gi.material_override != null:
					mats.append(gi.material_override)
				# get_surface_override_material / get_active_material are MeshInstance3D only: a
				# MultiMeshInstance3D (the window and board batches) throws and kills the frame.
				if gi is MeshInstance3D:
					var mi2: = gi as MeshInstance3D
					var so: Material = mi2.get_surface_override_material(0)
					if so != null:
						mats.append(so)
					var am: Material = mi2.get_active_material(0)
					if am != null:
						mats.append(am)
				for m in mats:
					if not (m is StandardMaterial3D):
						continue
					var sm: = m as StandardMaterial3D
					var id: int = sm.get_instance_id()
					if seen2.has(id):
						continue
					seen2[id] = true
					var e: Color = sm.emission
					var k: float = sm.emission_energy_multiplier
					var peak: float = maxf(maxf(e.r, e.g), e.b) * k
					# report even at energy 0: a material that can emit at night is exactly what
					# this sweep is for, and skipping it hid the lamp head and lens.
					if maxf(maxf(e.r, e.g), e.b) <= 0.001:
						continue
					var nclip: int = 0
					if e.r * k > 1.0:
						nclip += 1
					if e.g * k > 1.0:
						nclip += 1
					if e.b * k > 1.0:
						nclip += 1
					print("EMISSIVE node=%s energy=%.2f col=(%.2f,%.2f,%.2f) peak=%.2f chan_clipped=%d/%d white=%s" % [
						gi.name, k, e.r, e.g, e.b, peak, nclip, 3,
						"YES" if nclip >= 3 else "no"])
				# unshaded surfaces (windows, hoardings, light pools) do not use emission at all: they
				# draw their albedo straight out, so any albedo above 1.0 clips the same way and the
				# same white-patch bug hides there.
				for m in mats:
					if not (m is StandardMaterial3D):
						continue
					var su: = m as StandardMaterial3D
					if su.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED:
						continue
					var ac: Color = su.albedo_color
					if maxf(maxf(ac.r, ac.g), ac.b) > 1.0:
						print("UNSHADED_OVER1 node=%s albedo=(%.2f,%.2f,%.2f)" % [gi.name, ac.r, ac.g, ac.b])

	# IBS_CUTCAM: stand in front of / beside / above the rock cut face at the point nearest the
	# standard camera. The face is a single mesh, so its own nearest vertex and normal give the
	# angles exactly instead of guessing a spot from a picture.
	if OS.get_environment("IBS_CUTCAM") != "":
		var cmi: MeshInstance3D = _wb.root.find_child("GhatRockCut", true, false) as MeshInstance3D
		if cmi == null or cmi.mesh == null:
			print("CUTCAM no GhatRockCut node")
		else:
			var arr2: Array = cmi.mesh.surface_get_arrays(0)
			var vs2: PackedVector3Array = arr2[Mesh.ARRAY_VERTEX]
			var ns2: PackedVector3Array = arr2[Mesh.ARRAY_NORMAL]
			var here3: Vector3 = Vector3(142.6471, 250.0406, -1904.412)
			var bi2: int = 0
			var bd2: float = 1e18
			for i in vs2.size():
				var wv: Vector3 = cmi.global_transform * vs2[i]
				var dd: float = wv.distance_to(here3)
				if dd < bd2:
					bd2 = dd
					bi2 = i
			var vv2: Vector3 = cmi.global_transform * vs2[bi2]
			var nn2: Vector3 = (cmi.global_transform.basis * ns2[bi2]).normalized()
			var tg2: Vector3 = nn2.cross(Vector3.UP).normalized()
			var mode2: String = OS.get_environment("IBS_CUTCAM")
			if mode2 == "2":
				_lampcam_from = vv2 + tg2 * 9.0 + nn2 * 1.6 + Vector3(0.0, 1.1, 0.0)
				_lampcam_at = vv2 - tg2 * 4.0
			elif mode2 == "4":
				# rider's eye: far enough back and high enough to see the crest against the sky,
				# which is the view the skyline question is about
				_lampcam_from = vv2 + nn2 * 13.0 + Vector3(0.0, 1.7, 0.0)
				_lampcam_at = vv2 + Vector3(0.0, 2.4, 0.0)
			elif mode2 == "3":
				_lampcam_from = vv2 + nn2 * 2.6 + Vector3(0.0, 8.0, 0.0)
				_lampcam_at = vv2
			else:
				_lampcam_from = vv2 + nn2 * 7.0 + Vector3(0.0, 1.2, 0.0)
				_lampcam_at = vv2
			print("CUTCAM mode=%s v=%s n=%s nearest=%.1f from=%s" % [mode2, vv2, nn2, bd2, _lampcam_from])

	# IBS_NIGHT=1: switch the world's night pass on before the shot. The lens glow is driven by the
	# same set_night_facades() the game calls, so this frame says whether the lens is the part that
	# lights up at night - without it the claim would be code-only.
	if OS.get_environment("IBS_NIGHT") == "1":
		_wb.set_night_facades(true)

	# IBS_LAMPCAM: stand 4.5 m from the nearest lamp and look up at its head. A lamp head is 2-3 px
	# at 30 m, so the only way to say whether it reads as a lamp is to stand next to one.
	if OS.get_environment("IBS_LAMPCAM") != "":
		# NOTE: this block runs BEFORE the shot camera exists (it is built further down), so it only
		# computes the transform; the camera is moved to it once it exists. Setting a throwaway
		# Camera3D here changed nothing and produced a frame identical to the default one - that is
		# how the first "lamp close frame" came out looking like the normal shot.
		pass
		# MEASURED: ghat lamps ARE placed (17 of them, max turn 34.8 deg) and they DO register through
		# _place_lamp - the earlier "nearest spot 1057 m" was this probe reading the camera position
		# BEFORE IBS_AT moved it, not a missing registration. So: take the spot nearest the standard
		# camera, stand 4 m from its pole and look up at the head.
		var here2: Vector3 = Vector3(142.6471, 250.0406, -1904.412)
		var bd: float = 1e18
		var bp: Vector3 = Vector3.ZERO
		for sp in _wb.lamp_spots:
			var d1: float = (sp as Vector3).distance_to(here2)
			if d1 < bd:
				bd = d1
				bp = sp
		var ground: Vector3 = bp - Vector3(0.0, 6.9, 0.0)
		var away: Vector3 = (here2 - ground)
		away.y = 0.0
		away = away.normalized()
		if OS.get_environment("IBS_LAMPCAM") == "2":
			# side-on: the arm direction is the horizontal offset from the pole to the head, so the
			# eye goes perpendicular to it at head height. Looking up from below made the head look
			# detached even though the boxes overlap in 3D - this angle says whether that is real.
			# BUG FIXED: armd was bp - ground, and ground was itself bp - (0,6.9,0), so the
			# subtraction cancelled to a zero horizontal vector and perp came out (0,0,0) - the
			# camera then landed right on top of the head and the "side frame" was the inside of
			# the lamp. The arm points at the road, so the direction from the lamp toward the
			# standard camera IS the arm direction; go perpendicular to that, further out.
			var armd: Vector3 = away
			var perp: Vector3 = Vector3(-armd.z, 0.0, armd.x)
			_lampcam_from = ground + perp * 5.5 + Vector3(0.0, 6.2, 0.0)
			_lampcam_at = bp + Vector3(0.0, 0.2, 0.0)
		else:
			_lampcam_from = ground + away * 4.0 + Vector3(0.0, 1.65, 0.0)
			_lampcam_at = bp + Vector3(0.0, 0.3, 0.0)
		print("LAMPCAM spot_dist=%.1f head=%s cam=%s" % [bd, bp, _lampcam_from])
	# IBS_LAMPINFO: how many lamps exist at all, and where the nearest registered spot is. The ghat
	# lamp loop registers through _place_lamp, so a count of 0 means the loop never placed one - a
	# missing feature, not a broken probe.
	if OS.get_environment("IBS_LAMPINFO") != "":
		print("LAMPINFO ghat_placed=%d max_turn=%.1f bends_over_9=%d spots=%d" % [
			_wb.ghat_lamp_count, _wb.ghat_max_turn, _wb.ghat_bends_over_9, _wb.lamp_spots.size()])
		var here0: Vector3 = Vector3(142.6471, 250.0406, -1904.412)
		var nd: float = 1e18
		var np: Vector3 = Vector3.ZERO
		for sp in _wb.lamp_spots:
			var d0: float = (sp as Vector3).distance_to(here0)
			if d0 < nd:
				nd = d0
				np = sp
		print("LAMPINFO nearest_spot_dist=%.1f at=%s" % [nd, np])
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
			if _lampcam_from != Vector3.ZERO:
				cam0.global_position = _lampcam_from
				cam0.look_at(_lampcam_at, Vector3.UP)
				print("LAMPCAM applied cam=%s at=%s" % [cam0.global_position, _lampcam_at])
			print("SHOTROAD AT target=", target, " nearest_i=", best, " cam=", cam0.global_position,
				" road_y=%.3f" % p0b.y, " cam_above_road=%.2f" % (cam0.global_position.y - p0b.y))
			var seq_n2: int = int(OS.get_environment("IBS_SEQ"))
			if seq_n2 > 0:
				# Follow the ROAD, not a straight line: the first attempt moved the eye along a fixed
				# direction and after 48 m it had left the curving road entirely, so frames 30-59 were
				# looking at a hillside from the air. 0.25 of a sample per frame is 2 m, which at 6 fps
				# is about 43 km/h.
				for fi2 in range(seq_n2):
					var fi_f: float = float(i) + float(fi2) * 0.25
					var i0: int = int(fi_f)
					var tt: float = fi_f - float(i0)
					var cp: Vector3 = pts[i0].lerp(pts[mini(pts.size() - 1, i0 + 1)], tt) + Vector3(0.0, 1.70, 0.0)
					cam0.global_position = cp
					var ahead: Vector3 = pts[mini(pts.size() - 1, i0 + 3)] + Vector3(0.0, 1.10, 0.0)
					cam0.look_at(ahead)
					await get_tree().process_frame
					await RenderingServer.frame_post_draw
					var im3: Image = get_viewport().get_texture().get_image()
					im3.save_png("res://build/seq_%03d.png" % fi2)
				print("SEQ done frames=", seq_n2)
				get_tree().quit()
				return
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

	# IBS_SEQ=N: ride forward along the road for N frames instead of one still. A mist that only
	# exists in a still cannot be judged - "am I inside it" is a question about motion, so the answer
	# has to be a sequence. The camera moves 1.6 m per frame along the road direction, which at 6 fps
	# is about 34 km/h, near enough to the bike for this purpose.
	var seq_n: int = int(OS.get_environment("IBS_SEQ"))
	if seq_n > 0:
		var start: Vector3 = cam.global_position
		for fi in range(seq_n):
			cam.global_position = start + d * (float(fi) * 1.6)
			cam.look_at(cam.global_position + d * 7.0 + right * (hw + 1.4) + Vector3(0.0, -0.2, 0.0))
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var im: Image = get_viewport().get_texture().get_image()
			im.save_png("res://build/seq_%03d.png" % fi)
		print("SEQ done frames=", seq_n)
		get_tree().quit()
		return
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


func byp_append(d: Dictionary, k: String, n: Vector3) -> void :
	if not d.has(k):
		d[k] = []
	(d[k] as Array).append(n)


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
